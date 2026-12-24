import AppKit
import Foundation

struct DeviceScan: Codable {
    let images: [String: Data]
    static let names = ["projector.jpg","projector1.jpg","camera.jpg","mask.png",
                        "disparity.png","invDisparity.png","invMaskDistance.png"]

    init(folder: URL) throws {
        var files: [String:Data] = [:]
        for name in Self.names {
            let data = try Data(contentsOf:folder.appendingPathComponent(name))
            guard NSBitmapImageRep(data:data) != nil else {
                throw LF1Tools.error(L10n.format("Scanbild unlesbar: %@", name))
            }
            files[name] = data
        }
        images = files
    }
    func image(_ name: String) -> NSImage? { images[name].flatMap(NSImage.init(data:)) }
}

enum LF1Tools {
    static func error(_ text: String) -> NSError {
        NSError(domain:"OpenLight.LF1",code:1,userInfo:[NSLocalizedDescriptionKey:text])
    }
    // Homebrew liegt auf Apple Silicon und Intel an verschiedenen Orten.
    static var pythonURL: URL {
        let paths = ["/opt/homebrew/bin/python3", "/usr/local/bin/python3"]
        let found = paths.first { FileManager.default.isExecutableFile(atPath: $0) }
        return URL(fileURLWithPath: found ?? "/usr/bin/python3")
    }
    static func run(_ tool: String,_ arguments: [String]) async throws {
        guard let script = Bundle.main.url(forResource:tool,withExtension:"py",subdirectory:"LF1Tools") else {
            throw error(L10n.deviceFormat("LF1-Hilfsprogramm fehlt im App-Bundle: %@", tool))
        }
        try await Task.detached(priority:.userInitiated) {
            let process = Process()
            let home = FileManager.default.homeDirectoryForCurrentUser
            let venv = home.appendingPathComponent("Library/Application Support/OpenLight/Scan-venv/bin/python").path
            var env = ProcessInfo.processInfo.environment
            env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:" + (env["PATH"] ?? "/usr/bin:/bin")
            process.environment = env
            process.executableURL = URL(fileURLWithPath:"/usr/bin/env")
            let interpreter = tool == "scan" && FileManager.default.isExecutableFile(atPath:venv) ? venv : "python3"
            process.arguments = [interpreter,"-u",script.path] + arguments
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else {
                let output = String(decoding:data.suffix(2500),as:UTF8.self)
                throw error(output.isEmpty ? L10n.deviceFormat("LF1-Hilfsprogramm beendet: %@", String(process.terminationStatus)) : L10n.helperDiagnostic(output))
            }
        }.value
    }
}
