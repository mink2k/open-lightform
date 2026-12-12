import AppKit
import AVFoundation
import CoreImage
import SwiftUI

private enum ScanError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self { case .message(let text): return text }
    }
}

// Each frame is copied before returning the camera buffer to AVFoundation.
private final class ScanCamera: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    struct Frame {
        let serial: Int
        let width: Int
        let height: Int
        let bgra: [UInt8]
    }
    let session = AVCaptureSession()
    let queue = DispatchQueue(label: "OpenLight.Scan.Camera")
    private var latest: Frame?
    func start(_ device: AVCaptureDevice) throws {
        let input = try AVCaptureDeviceInput(device: device)
        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        guard session.canAddInput(input) else { throw ScanError.message(L10n.text("Kamera nicht verfügbar.")) }
        session.addInput(input)
        if session.canSetSessionPreset(.hd1280x720) { session.sessionPreset = .hd1280x720 }
        guard session.canAddOutput(output) else { throw ScanError.message(L10n.text("Kamera liefert kein Videobild.")) }
        session.addOutput(output)
        output.setSampleBufferDelegate(self, queue: queue)
        session.startRunning()
    }
    func captureOutput(_ output: AVCaptureOutput, didOutput sample: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let pixel = CMSampleBufferGetImageBuffer(sample) else { return }
        CVPixelBufferLockBaseAddress(pixel, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixel, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(pixel) else { return }
        let width = CVPixelBufferGetWidth(pixel), height = CVPixelBufferGetHeight(pixel)
        let stride = CVPixelBufferGetBytesPerRow(pixel)
        var data = [UInt8](repeating: 0, count: width * height * 4)
        data.withUnsafeMutableBytes { bytes in
            guard let destination = bytes.baseAddress else { return }
            for y in 0..<height { memcpy(destination + y * width * 4, base + y * stride, width * 4) }
        }
        latest = Frame(serial: (latest?.serial ?? 0) + 1, width: width, height: height, bgra: data)
    }
    func frame() -> Frame? { queue.sync { latest } }
}

@MainActor
enum StructuredScan {
    private static let cols = 320, rows = 180

    static func acquire(rig: RigCalibration?, progress: (String) -> Void) async throws -> (NSImage, GeometryMaps?) {
        guard NSScreen.screens.count > 1 else {
            throw ScanError.message(L10n.text("Projektor als erweitertes Display anschließen."))
        }
        guard await AVCaptureDevice.requestAccess(for: .video) else {
            throw ScanError.message(L10n.text("Kamerazugriff in den Systemeinstellungen freigeben."))
        }
        let cameras = AVCaptureDevice.devices(for: .video)
        let screens = Array(NSScreen.screens.dropFirst())
        guard !cameras.isEmpty else { throw ScanError.message(L10n.text("Keine macOS-Kamera gefunden.")) }
        let screenMenu = NSPopUpButton(), cameraMenu = NSPopUpButton()
        screens.forEach { screenMenu.addItem(withTitle: $0.localizedName) }
        cameras.forEach { cameraMenu.addItem(withTitle: $0.localizedName) }
        let alert = NSAlert()
        alert.messageText = L10n.text("Szene mit strukturiertem Licht scannen")
        alert.informativeText = L10n.text("Projektorausgang und Kamera auswählen. Die Kamera muss die beleuchtete Szene sehen. Während der wechselnden Hell-Dunkel-Muster Kamera, Projektor und Objekte stillhalten.")
        let stack = NSStackView(views: [screenMenu, cameraMenu])
        stack.orientation = .vertical
        stack.frame = NSRect(x: 0, y: 0, width: 320, height: 68)
        alert.accessoryView = stack
        alert.addButton(withTitle: L10n.text("Scan starten"))
        alert.addButton(withTitle: L10n.text("Abbrechen"))
        guard alert.runModal() == .alertFirstButtonReturn else { throw CancellationError() }
        let screen = screens[screenMenu.indexOfSelectedItem]
        let camera = ScanCamera()
        try camera.start(cameras[cameraMenu.indexOfSelectedItem])
        let window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.level = .screenSaver
        let view = NSImageView(frame: NSRect(origin: .zero, size: screen.frame.size))
        view.imageScaling = .scaleAxesIndependently
        window.contentView = view
        window.setFrame(screen.frame, display: true)
        window.orderFrontRegardless()
        defer { window.orderOut(nil); camera.session.stopRunning() }

        func expose(_ bytes: [UInt8]) async throws -> ScanCamera.Frame {
            let provider = CGDataProvider(data: Data(bytes) as CFData)!
            let cg = CGImage(width: cols, height: rows, bitsPerComponent: 8, bitsPerPixel: 8,
                bytesPerRow: cols, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: [],
                provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
            view.image = NSImage(cgImage: cg, size: NSSize(width: cols, height: rows))
            window.displayIfNeeded()
            try await Task.sleep(for: .milliseconds(450))
            let serial = camera.frame()?.serial ?? 0
            for _ in 0..<30 {
                try await Task.sleep(for: .milliseconds(40))
                if let frame = camera.frame(), frame.serial > serial { return frame }
            }
            throw ScanError.message(L10n.text("Kein frisches Kamerabild empfangen."))
        }
        let pixels = cols * rows
        let white = try await expose(Array(repeating: 255, count: pixels))
        let black = try await expose(Array(repeating: 0, count: pixels))
        guard white.width == black.width, white.height == black.height else { throw ScanError.message(L10n.text("Kameraformat wechselte.")) }
        let count = white.width * white.height
        func luminance(_ bytes: [UInt8], _ i: Int) -> Int {
            let j = i * 4
            return (Int(bytes[j]) + 2 * Int(bytes[j+1]) + Int(bytes[j+2])) / 4
        }
        var valid = (0..<count).map { luminance(white.bgra,$0) - luminance(black.bgra,$0) >= 20 }
        var coordinates = Array(repeating: [Int](repeating: 0, count: count), count: 2)
        var step = 0
        for axis in 0..<2 {
            let bits = axis == 0 ? 9 : 8
            for bit in (0..<bits).reversed() {
                step += 1
                progress(L10n.format("Scan: Musterpaar %@ von 17", String(step)))
                let pattern: [UInt8] = (0..<pixels).map { i in
                    let v = axis == 0 ? i % cols : i / cols
                    return ((v ^ (v >> 1)) >> bit) & 1 == 1 ? 255 : 0
                }
                let pos = try await expose(pattern)
                let neg = try await expose(pattern.map { 255 - $0 })
                guard [pos,neg].allSatisfy({ $0.width == white.width && $0.height == white.height })
                else { throw ScanError.message(L10n.text("Kameraformat wechselte.")) }
                for i in 0..<count where valid[i] {
                    let d = luminance(pos.bgra,i) - luminance(neg.bgra,i)
                    if abs(d) < 9 { valid[i] = false; continue }
                    let previous = coordinates[axis][i]
                    coordinates[axis][i] = previous * 2 + ((previous & 1) ^ (d > 0 ? 1 : 0))
                }
            }
        }
        var sums = [Int](repeating: 0, count: pixels * 4)
        for i in 0..<count where valid[i] {
            let x = coordinates[0][i], y = coordinates[1][i]
            guard x < cols, y < rows else { continue }
            let j = (y * cols + x) * 4
            for c in 0..<3 { sums[j+c] += Int(white.bgra[4*i+2-c]) }
            sums[j+3] += 1
        }
        var rgb = [UInt8](repeating: 0, count: pixels * 4)
        var hits = 0
        for i in 0..<pixels where sums[4*i+3] > 0 {
            hits += 1
            for c in 0..<3 { rgb[4*i+c] = UInt8(sums[4*i+c]/sums[4*i+3]) }
            rgb[4*i+3] = 255
        }
        guard hits > 100 else { throw ScanError.message(L10n.text("Zu wenig gültige Zuordnungen. Kamerabild, Fokus und Umgebungslicht prüfen.")) }
        let cg = CGImage(width: cols, height: rows, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: cols*4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
            provider: CGDataProvider(data: Data(rgb) as CFData)!, decode: nil,
            shouldInterpolate: true, intent: .defaultIntent)!
        progress(L10n.format("Scan abgeschlossen: %@ %% der Projektionsfläche erfasst.", String(hits * 100 / pixels)))
        let maps = rig.flatMap { calibration in
            GeometryMaps.reconstruct(calibration,xs:coordinates[0],ys:coordinates[1],valid:valid,
                cameraWidth:white.width,cameraHeight:white.height,width:cols,height:rows)
        }
        if rig != nil && maps == nil { progress(L10n.text("Farbscan fertig. Keine gültige Geometrie für diese Kalibrierung.")) }
        return (NSImage(cgImage: cg, size: NSSize(width: cols, height: rows)),maps)
    }
}
