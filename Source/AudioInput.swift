import AVFoundation
import AppKit
import SwiftUI

// The capture delegate retains only the smoothed level and its timestamp.
final class AudioInput: NSObject, AVCaptureAudioDataOutputSampleBufferDelegate {
    private let queue = DispatchQueue(label: "OpenLight.AudioInput")
    private var session: AVCaptureSession?
    private var envelope: Double = 0
    private var updated: TimeInterval = 0

    func level() -> Double {
        queue.sync {
            let age = ProcessInfo.processInfo.systemUptime - updated
            return envelope * exp(-max(0, age - 0.1) / 0.18)
        }
    }

    func start(device: AVCaptureDevice) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            queue.async {
                do {
                    let session = AVCaptureSession()
                    let input = try AVCaptureDeviceInput(device: device)
                    let output = AVCaptureAudioDataOutput()
                    guard session.canAddInput(input) else { throw Self.failure(L10n.text("Mikrofoneingang nicht verfügbar.")) }
                    session.addInput(input)
                    guard session.canAddOutput(output) else { throw Self.failure(L10n.text("Kein Audioausgang verfügbar.")) }
                    session.addOutput(output)
                    output.setSampleBufferDelegate(self, queue: self.queue)
                    session.startRunning()
                    guard session.isRunning else { throw Self.failure(L10n.text("Mikrofon konnte nicht gestartet werden.")) }
                    self.session = session
                    self.updated = ProcessInfo.processInfo.systemUptime
                    continuation.resume()
                } catch { continuation.resume(throwing: error) }
            }
        }
    }

    func stop() {
        queue.async {
            self.session?.stopRunning()
            self.session = nil
            self.envelope = 0
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        guard session?.isRunning == true else { return }
        let db = connection.audioChannels.map { Double($0.averagePowerLevel) }.max() ?? -80
        let target = min(1, max(0, (db + 54) / 48))
        let now = ProcessInfo.processInfo.systemUptime
        let dt = max(0, now - updated)
        let smoothing = target > envelope ? 0.035 : 0.20
        envelope += (target - envelope) * (1 - exp(-dt / smoothing))
        updated = now
    }

    private static func failure(_ description: String) -> NSError {
        NSError(domain: "OpenLight.Audio", code: 1, userInfo: [NSLocalizedDescriptionKey: description])
    }
}

@MainActor
final class AudioControl: ObservableObject {
    let input = AudioInput()
    @Published private(set) var deviceName: String?
    @Published private(set) var pending = false
    private var generation = 0

    func stop() {
        generation += 1
        input.stop()
        deviceName = nil
        pending = false
    }

    func choose() async -> String? {
        guard !pending else { return nil }
        pending = true
        let request = generation
        defer { if generation == request { pending = false } }
        guard await AVCaptureDevice.requestAccess(for: .audio) else {
            return L10n.text("Mikrofonzugriff in den macOS-Datenschutzeinstellungen erlauben.")
        }
        guard generation == request else { return nil }
        let devices = AVCaptureDevice.devices(for: .audio)
        guard !devices.isEmpty else { return L10n.text("Kein Audioeingang gefunden.") }
        let menu = NSPopUpButton(frame: NSRect(x:0,y:0,width:300,height:28), pullsDown:false)
        devices.forEach { menu.addItem(withTitle: $0.localizedName) }
        let alert = NSAlert()
        alert.messageText = L10n.text("Audioeingang für Effekte")
        alert.informativeText = L10n.text("Der Pegel dieses Eingangs steuert die Effekte aller Flächen mit aktivierter Audio-Stärke.")
        alert.accessoryView = menu
        alert.addButton(withTitle: L10n.text("Aktivieren"))
        alert.addButton(withTitle: L10n.text("Abbrechen"))
        guard alert.runModal() == .alertFirstButtonReturn else { return nil }
        let selected = devices[menu.indexOfSelectedItem]
        do {
            try await input.start(device: selected)
            guard generation == request else { return nil }
            deviceName = selected.localizedName
            return nil
        } catch { return error.localizedDescription }
    }
}

struct AudioControls: View {
    @ObservedObject var audio: AudioControl
    let report: (String) -> Void
    var body: some View {
        HStack {
            Button(audio.deviceName == nil ? L10n.text("Audio aktivieren") : L10n.text("Audio stoppen")) {
                if audio.deviceName != nil { audio.stop() }
                else { Task { if let message = await audio.choose() { report(message) } } }
            }.disabled(audio.pending)
            if let name = audio.deviceName {
                TimelineView(.periodic(from: .now, by: 0.1)) { _ in
                    ProgressView(value: audio.input.level()).frame(width: 72)
                        .accessibilityLabel(Text(L10n.text("Mikrofonpegel")))
                }
                Text(name).font(.caption)
            }
        }
    }
}
