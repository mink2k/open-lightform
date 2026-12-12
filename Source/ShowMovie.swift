import AppKit
import AVFoundation

@MainActor
enum ShowMovie {
    static func write(to destination: URL, seconds: Int, render: () -> NSImage?, progress: (Int) -> Void) async throws {
        let manager = FileManager.default
        let temporary = destination.deletingLastPathComponent().appendingPathComponent(UUID().uuidString+".mp4")
        defer { try? manager.removeItem(at: temporary) }
        let writer = try AVAssetWriter(outputURL:temporary,fileType:.mp4)
        let width = 1920, height = 1080
        let input = AVAssetWriterInput(mediaType:.video,outputSettings:[
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey:width, AVVideoHeightKey:height,
            AVVideoCompressionPropertiesKey:[AVVideoAverageBitRateKey:12_000_000]
        ])
        input.expectsMediaDataInRealTime = true
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput:input,sourcePixelBufferAttributes:[
            kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String:width,kCVPixelBufferHeightKey as String:height,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String:true
        ])
        func failure(_ message: String) -> Error {
            writer.error ?? NSError(domain:"OpenLight.Video",code:1,userInfo:[NSLocalizedDescriptionKey:message])
        }
        guard writer.canAdd(input) else { throw failure(L10n.text("H.264-Encoder fehlt.")) }
        writer.add(input)
        guard writer.startWriting() else { throw failure(L10n.text("Encoderstart fehlgeschlagen.")) }
        defer { if writer.status == .writing { writer.cancelWriting() } }
        writer.startSession(atSourceTime:.zero)
        guard let pool = adaptor.pixelBufferPool else { throw failure(L10n.text("Kein Videopuffer.")) }
        let start = ProcessInfo.processInfo.systemUptime
        var frames = 0
        while true {
            try Task.checkCancellation()
            let elapsed = ProcessInfo.processInfo.systemUptime-start
            if elapsed >= Double(seconds) { break }
            guard writer.status == .writing else { throw failure(L10n.text("Videoaufnahme unterbrochen.")) }
            if input.isReadyForMoreMediaData {
                var storage: CVPixelBuffer?
                guard CVPixelBufferPoolCreatePixelBuffer(nil,pool,&storage)==kCVReturnSuccess, let buffer = storage else {
                    throw failure(L10n.text("Videopuffer erschöpft."))
                }
                CVPixelBufferLockBaseAddress(buffer,[])
                let drawn: Bool = autoreleasepool {
                    guard let ctx = CGContext(data:CVPixelBufferGetBaseAddress(buffer),width:width,height:height,
                        bitsPerComponent:8,bytesPerRow:CVPixelBufferGetBytesPerRow(buffer),space:CGColorSpaceCreateDeviceRGB(),
                        bitmapInfo:CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue)
                    else { return false }
                    let rect = CGRect(x:0,y:0,width:width,height:height)
                    ctx.setFillColor(CGColor(gray:0,alpha:1)); ctx.fill(rect)
                    if let image = render(), let cg = image.cgImage(forProposedRect:nil,context:nil,hints:nil) { ctx.draw(cg,in:rect) }
                    return true
                }
                CVPixelBufferUnlockBaseAddress(buffer,[])
                guard drawn, adaptor.append(buffer,withPresentationTime:frames == 0 ? .zero : CMTime(seconds:elapsed,preferredTimescale:60000))
                else { throw failure(L10n.text("Videobild konnte nicht geschrieben werden.")) }
                frames += 1
                progress(Int(elapsed))
            }
            try await Task.sleep(for:.milliseconds(33))
        }
        guard frames>0 else { throw failure(L10n.text("Keine Videobilder empfangen.")) }
        writer.endSession(atSourceTime:CMTime(seconds:Double(seconds),preferredTimescale:60000))
        input.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else { throw failure(L10n.text("MP4 konnte nicht abgeschlossen werden.")) }
        if manager.fileExists(atPath:destination.path) {
            _ = try manager.replaceItemAt(destination,withItemAt:temporary)
        } else { try manager.moveItem(at:temporary,to:destination) }
    }
}
