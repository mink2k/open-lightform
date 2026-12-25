import SwiftUI
import Network
import AppKit
import UniformTypeIdentifiers
import AVKit
import MetalKit
import Vision


@MainActor
final class DeviceModel: ObservableObject {
    @Published var address = ""
    @Published var status = L10n.text("Nicht verbunden")
    @Published var firmware = "–"
    @Published var projectName = L10n.text("Noch nicht erkannt")
    @Published var slideName = L10n.text("Noch nicht erkannt")
    @Published var messages: [String] = []
    @Published var running = false
    private var connection: NWConnection?
    private var process: Process?
    private var streamTask: Task<Void, Never>?

    func testTCP() {
        connection?.cancel()
        status = L10n.text("TCP-Verbindung wird geprüft …")
        let c = NWConnection(host: NWEndpoint.Host(address), port: 50051, using: .tcp)
        connection = c
        c.stateUpdateHandler = { [weak self] state in
            Task { @MainActor in
                guard let self else { return }
                switch state {
                case .ready:
                    self.status = L10n.device("TCP: LF1 erreichbar")
                    self.messages.insert(L10n.format("TCP-Verbindung zu %@:50051 erfolgreich", self.address), at: 0)
                case .failed(let error): self.status = L10n.format("TCP-Fehler: %@", String(describing: error))
                case .waiting(let error): self.status = L10n.format("TCP wartet: %@", String(describing: error))
                default: break
                }
            }
        }
        c.start(queue: DispatchQueue(label: "openlight.tcp"))
    }

    func startReadOnly() {
        stopStream()
        guard let helper = Bundle.main.url(forResource: "lf1_reader", withExtension: "py") else {
            messages.insert(L10n.text("Fehler: lf1_reader.py fehlt im App-Bundle"), at: 0)
            return
        }
        let p = Process()
        p.executableURL = LF1Tools.pythonURL
        p.arguments = ["-u", helper.path, address]
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        running = true
        firmware = "–"
        projectName = L10n.text("Noch nicht erkannt")
        slideName = L10n.text("Noch nicht erkannt")
        status = L10n.text("gRPC-Lesestream wird geöffnet …")
        process = p
        do { try p.run() }
        catch {
            status = L10n.text("Python konnte nicht gestartet werden")
            messages.insert(error.localizedDescription, at: 0)
            running = false
            return
        }
        streamTask = Task { [weak self] in
            let handle = pipe.fileHandleForReading
            do {
            for try await line in handle.bytes.lines {
                guard !Task.isCancelled else { break }
                guard let self else { break }
                let text = String(line)
                let displayLine = L10n.helperDiagnostic(text)
                self.messages.insert(displayLine, at: 0)
                if self.messages.count > 300 { self.messages.removeLast() }
                if text.contains("gRPC verbunden") { self.status = L10n.text("gRPC: Datenempfang aktiv") }
                // Firmware nur aus der ausdrücklich markierten Release-Meldung übernehmen.
                if text.hasPrefix("Nachricht "), text.contains(" | release | "),
                   let range = text.range(of: #"(?<=\| release \| )\d+\.\d+\.\d+\.\d+"#, options: .regularExpression) {
                    self.firmware = String(text[range])
                }
                // Vorläufige Anzeige: sichtbare Texte aus dem empfangenen Stream,
                // noch keine vollständige Protobuf-Projektstruktur.
                if text.hasPrefix("Nachricht ") {
                    let parts = text.components(separatedBy: " | ")
                    if let slideIndex = parts.firstIndex(where: { $0.range(of: #"^Slide \d+$"#, options: .regularExpression) != nil }) {
                        self.slideName = parts[slideIndex]
                        if slideIndex > 1 { self.projectName = parts[slideIndex - 1] }
                    }
                }
                if text.hasPrefix("FEHLER:") { self.status = displayLine }
            }
            } catch {
                self?.messages.insert(L10n.format("Lesefehler: %@", error.localizedDescription), at: 0)
            }
            self?.running = false
        }
    }

    func stopStream() {
        streamTask?.cancel()
        streamTask = nil
        if let process, process.isRunning { process.terminate() }
        process = nil
        running = false
    }

    func shutdown() {
        stopStream()
        connection?.cancel()
    }
}


// Alle Mapping-Funktionen arbeiten lokal. Es werden keine Befehle an den LF1 gesendet.
import CoreImage
import CoreImage.CIFilterBuiltins

struct MappingPoint: Codable, Equatable {
    var x: Double
    var y: Double
    func clamped() -> MappingPoint { .init(x: min(1,max(0,x)), y: min(1,max(0,y))) }
}

struct MappingSurface: Identifiable, Codable {
    var id = UUID()
    var name: String
    // Reihenfolge: oben links, oben rechts, unten rechts, unten links
    var corners: [MappingPoint]
    var red: Double = 0.1
    var green: Double = 0.8
    var blue: Double = 1.0
    var isVisible: Bool = true
    var opacity: Double = 1.0
    var blend: String?
    var maskPNG: Data?
    var audioStrength: Double?
    var speed: Double?
    var scale: Double?
    var originalSettings: [String:[Double]]?
    var effect: Int?
    var usesScanImage: Bool?
    var mediaID: UUID?
    static func make(_ index: Int) -> MappingSurface {
        MappingSurface(name: L10n.format("Fläche %@", String(index)), corners: [
            .init(x: 0.2,y: 0.2), .init(x: 0.7,y: 0.2),
            .init(x: 0.7,y: 0.7), .init(x: 0.2,y: 0.7)])
    }
}

struct MediaAsset: Identifiable, Codable {
    enum Kind: String, Codable { case image, video }
    var id = UUID()
    var name: String
    var kind: Kind
    var imageData: Data?
    // Videos bleiben aus Platz- und Sicherheitsgründen externe Dateien.
    var videoPath: String?
}

struct ShowScene: Identifiable, Codable {
    var id = UUID()
    var name: String
    var surfaces: [MappingSurface]
    var seconds: Int
    var repetitions: Int = 1
}

struct MappingDocument: Codable {
    var scenes: [ShowScene]? = nil
    var activeScene: UUID? = nil
    var loopShow: Bool? = nil
    var title: String
    var surfaces: [MappingSurface]
    var deviceScan: DeviceScan? = nil
    var geometry: GeometryMaps? = nil
    var imagePNG: Data?
    var media: [MediaAsset]? = nil
}

@MainActor
final class MappingModel: ObservableObject {
    // Für Menüleiste und Beenden-Abfrage; die App hat genau ein Hauptfenster.
    static weak var current: MappingModel?
    init() {
        Self.current = self
        markAsSaved()
    }

    @Published var scenes = [ShowScene(name:L10n.format("Szene %@", "1"),surfaces:[],seconds:30)]
    @Published var activeIndex = 0
    @Published var loopShow = false

    func sceneSnapshot() -> [ShowScene] {
        var all = scenes
        all[activeIndex].surfaces = surfaces
        all[activeIndex].seconds = movieSeconds
        return all
    }
    func selectScene(_ index:Int) {
        guard scenes.indices.contains(index),index != activeIndex else { return }
        scenes = sceneSnapshot()
        activate(index)
    }
    private func activate(_ index:Int) {
        activeIndex = index
        surfaces = scenes[index].surfaces
        movieSeconds = scenes[index].seconds
        selectedID = nil
    }
    func addScene(copy:Bool) {
        checkpointScenes()
        scenes = sceneSnapshot()
        let new = ShowScene(name:copy ? L10n.format("%@ Kopie", scenes[activeIndex].name) : L10n.format("Szene %@", String(scenes.count+1)),
                            surfaces:copy ? surfaces : [],seconds:movieSeconds,
                            repetitions:copy ? scenes[activeIndex].repetitions : 1)
        scenes.insert(new,at:activeIndex+1)
        activate(activeIndex+1)
    }
    func shiftScene(_ by:Int) {
        let next = activeIndex+by
        guard scenes.indices.contains(next) else { return }
        checkpointScenes()
        scenes = sceneSnapshot()
        scenes.swapAt(activeIndex,next)
        activate(next)
    }
    func removeScene() {
        guard scenes.count>1 else { return }
        checkpointScenes()
        scenes = sceneSnapshot()
        scenes.remove(at:activeIndex)
        activate(min(activeIndex,scenes.count-1))
    }
    @Published var title = L10n.text("Mein Mapping")
    @Published var surfaces: [MappingSurface] = []
    @Published var selectedID: UUID?
    @Published var image: NSImage?
    @Published var notice = L10n.device("Lokaler Editor – keine Übertragung zum LF1")
    @Published var showGrid = false
    // Hilfslinien zum Nachzeichnen realer Kanten. Sie werden nicht im Projekt gespeichert.
    @Published var guideMode = false { didSet { if !guideMode { guideCursor = nil } } }
    @Published var guideLines: [[MappingPoint]] = []
    @Published var guideCursor: MappingPoint?
    @Published var showWarp = true
    @Published var media: [MediaAsset] = []
    @Published var selectedMediaID: UUID?
    @Published var showBackground = true
    @Published var exportSize = CGSize(width: 1280, height: 720)
    @Published var calibrationStyle: CalibrationStyle = .grid
    @Published var calibrationVisible = false
    @Published var isUploading = false
    @Published var isLiveStreaming = false
    @Published var liveFrameCount = 0
    private var liveTask: Task<Void, Never>?
    private var liveSession: URLSession?
    private var liveControlProcess: Process?
    @Published var experimentalControl = true
    @Published var uploadStatus = L10n.device("Noch keine LF1-Übertragung")
    @Published var lf1Address = ""
    @Published var deviceModel = LightformDevice.current {
        didSet {
            UserDefaults.standard.set(deviceModel.rawValue, forKey: LightformDevice.defaultsKey)
            uploadStatus = L10n.device("Noch keine LF1-Übertragung")
            notice = L10n.device("Lokaler Editor – keine Übertragung zum LF1")
        }
    }

    enum CalibrationStyle: String, CaseIterable, Identifiable {
        case grid = "Raster + Fadenkreuz"
        case white = "Vollweiß"
        case black = "Schwarz"
        case checkerboard = "Schachbrett"
        var id: String { rawValue }
    }

    func exportCalibrationPNG() {
        guard let png = CalibrationRenderer.render(style: calibrationStyle, size: exportSize) else {
            notice = L10n.text("Testbild konnte nicht erzeugt werden")
            return
        }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = L10n.text("Open Lightform-Kalibrierung.png")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try png.write(to: url, options: .atomic)
            notice = L10n.format("Kalibrierbild exportiert: %@", url.lastPathComponent)
        } catch { notice = L10n.format("Export fehlgeschlagen: %@", error.localizedDescription) }
    }

    func nudgeSelectedCorner(_ corner: Int, dx: Double, dy: Double) {
        guard let selectedID, let index = surfaces.firstIndex(where: { $0.id == selectedID }),
              surfaces[index].corners.indices.contains(corner) else { return }
        checkpoint()
        let old = surfaces[index].corners[corner]
        surfaces[index].corners[corner] = MappingPoint(x: old.x + dx, y: old.y + dy).clamped()
    }

    @Published var deviceBusy = false
    @Published var deviceScan: DeviceScan? {
        didSet {
            disparityImage = deviceScan?.image("invDisparity.png")
            distanceImage = deviceScan?.image("invMaskDistance.png")
        }
    }
    private(set) var disparityImage: NSImage?
    private(set) var distanceImage: NSImage?
    var deviceUnavailable: Bool { deviceBusy || scanning || recording || isUploading || isLiveStreaming }

    enum DeviceAction { case scan, fetch, publish }

    func performDeviceAction(_ action: DeviceAction) {
        guard !deviceUnavailable else { return }
        let host = lf1Address.trimmingCharacters(in:.whitespacesAndNewlines)
        guard IPv4Address(host) != nil else { notice = L10n.device("Bitte eine gültige LF1-IPv4-Adresse eingeben."); return }
        let timeline = sceneSnapshot()
        let seconds = timeline.reduce(0) { $0+$1.seconds*$1.repetitions }
        if action == .publish && !timeline.contains(where: { $0.surfaces.contains(where:{ $0.isVisible && $0.opacity > 0 }) }) {
            notice = L10n.text("Zum Veröffentlichen mindestens eine sichtbare Fläche anlegen.")
            return
        }
        if action != .fetch {
            let alert = NSAlert()
            alert.messageText = action == .scan ? L10n.device("Szene mit der LF1-Kamera scannen?") : L10n.device("Show auf dem LF1 ersetzen und starten?")
            alert.informativeText = action == .scan ? L10n.text("Der Projektor zeigt wechselnde Muster. Kamera und Szene bis zum Abschluss stillhalten.")
                : L10n.format("Die aktuelle Projektion wird für %@ Sekunden aufgenommen und auf %@ veröffentlicht.", String(seconds), host)
            alert.informativeText += deviceModel.warning
            alert.addButton(withTitle:action == .scan ? L10n.text("Scannen") : L10n.text("Veröffentlichen"))
            alert.addButton(withTitle:L10n.text("Abbrechen"))
            guard alert.runModal() == .alertFirstButtonReturn else { return }
        }
        stopPlayer()
        deviceBusy = true
        Task { @MainActor in
            let fm = FileManager.default
            let dir = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString,isDirectory:true)
            defer { try? fm.removeItem(at:dir); deviceBusy = false }
            do {
                try fm.createDirectory(at:dir,withIntermediateDirectories:true)
                if action == .publish {
                    let package = dir.appendingPathComponent("show.zip")
                    let previousLength = movieSeconds
                    defer { movieSeconds = previousLength }
                    try JSONEncoder().encode(timeline.map { $0.name }).write(to:dir.appendingPathComponent("names.json"))
                    var repeatCounts: [Int] = []
                    for (i,scene) in timeline.enumerated() {
                        movieSeconds = scene.seconds
                        let movie = dir.appendingPathComponent("scene-\(i).mp4")
                        try await ShowMovie.write(to:movie,seconds:scene.seconds,render:{
                            self.compositeImage(size:CGSize(width:1920,height:1080),layers:scene.surfaces)
                        },progress:{ elapsed in self.notice = scene.name + " · " + String(elapsed) + " / " + String(scene.seconds) + " s" })
                        repeatCounts.append(scene.repetitions)
                    }
                    notice = L10n.text("Szenenfolge wird verpackt …")
                    try await LF1Tools.run("publisher",["sequence",dir.path,package.path,title,loopShow ? "loop" : "scenes"] + repeatCounts.map { String($0) })
                    notice = L10n.format("Übertrage Show an %@ …", host)
                    try await LF1Tools.run("publisher",["send",package.path,host])
                    notice = L10n.device("LF1 bestätigt den Upload. Play wurde gesendet.")
                } else {
                    notice = action == .scan ? L10n.device("LF1 scannt und verarbeitet die Szene …") : L10n.device("Lade letzten LF1-Scan …")
                    try await LF1Tools.run("scan",[action == .scan ? "scannen" : "abrufen",host,dir.path])
                    let folders = try fm.contentsOfDirectory(at:dir,includingPropertiesForKeys:nil)
                    guard let folder = folders.first(where: { $0.lastPathComponent.hasPrefix("LF1-Scan-") }) else {
                        throw LF1Tools.error(L10n.text("Kein Scanordner empfangen."))
                    }
                    try applyDeviceScan(folder)
                }
            } catch { notice = error.localizedDescription }
        }
    }

    func importDeviceScan() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        do { try applyDeviceScan(folder) } catch { notice = error.localizedDescription }
    }

    private func applyDeviceScan(_ folder: URL) throws {
        let scan = try DeviceScan(folder:folder)
        guard let projector = scan.image("projector.jpg") else { throw LF1Tools.error(L10n.text("Projektorbild fehlt.")) }
        deviceScan = scan
        geometry = nil
        image = projector
        showBackground = true
        calibrationVisible = false
        notice = L10n.device("LF1-Scan geladen. Auswahlwerkzeuge für eine neue Fläche öffnen.")
    }

    private var normalImage: NSImage?
    @Published var geometry: GeometryMaps? {
        didSet { normalImage = geometry.flatMap { NSImage(data: $0.normalPNG) } }
    }
    @Published var calibration: RigCalibration?
    @Published var recording = false
    @Published var movieSeconds = 30
    private var movieTask: Task<Void,Never>?

    func recordMovie() {
        if recording { movieTask?.cancel(); return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.mpeg4Movie]
        panel.nameFieldStringValue = title + ".mp4"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let seconds = movieSeconds
        recording = true
        movieTask = Task { @MainActor in
            defer { recording = false; movieTask = nil }
            do {
                try await ShowMovie.write(to:url,seconds:seconds,render:{
                    self.compositeImage(size:CGSize(width:1920,height:1080))
                },progress:{ elapsed in self.notice = L10n.format("Show-Aufnahme: %@ / %@ s", String(elapsed), String(seconds)) })
                notice = L10n.format("Show als MP4 gespeichert: %@", url.lastPathComponent)
            } catch is CancellationError { notice = L10n.text("Aufnahme abgebrochen") }
            catch { notice = error.localizedDescription }
        }
    }

    func loadCalibration() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let rig = try JSONDecoder().decode(RigCalibration.self,from:Data(contentsOf:url))
            guard rig.valid else { notice = L10n.text("Ungültige geometrische Kalibrierung"); return }
            calibration = rig
            notice = L10n.text("Kalibrierung für den nächsten Mac-Kamerascan geladen")
        } catch { notice = error.localizedDescription }
    }

    func exportMap(normal: Bool) {
        guard let geometry else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = normal ? L10n.text("Normalen.png") : L10n.text("Tiefe-mm.png")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try (normal ? geometry.normalPNG : geometry.depthPNG).write(to:url,options:.atomic)
            notice = L10n.format("Karte gespeichert: %@", url.lastPathComponent)
        } catch { notice = error.localizedDescription }
    }

    let audio = AudioControl()
    @Published var scanning = false
    private var scanTask: Task<Void, Never>?

    func toggleScan() {
        if scanning { scanTask?.cancel(); return }
        scanning = true
        scanTask = Task { @MainActor in
            defer { scanning = false; scanTask = nil }
            do {
                let result = try await StructuredScan.acquire(rig: calibration) { notice = $0 }
                image = result.0
                showBackground = true
                calibrationVisible = false
                deviceScan = nil
                geometry = result.1
            } catch is CancellationError { notice = L10n.text("Scan abgebrochen") }
            catch { notice = error.localizedDescription }
        }
    }

    // Show-Player: spielt alle Szenen so ab, wie sie veröffentlicht werden, ohne den Editor umzuschalten.
    @Published var playerActive = false
    @Published var playing = false
    @Published var playerTime: Double = 0
    private var playerTask: Task<Void, Never>?
    private var renderDuration: Int?

    var playerDuration: Double {
        Double(sceneSnapshot().reduce(0) { $0 + $1.seconds * $1.repetitions })
    }
    private var playerPosition: (index: Int, scene: ShowScene, start: Double) {
        let all = sceneSnapshot()
        var start = 0.0
        for (i, scene) in all.enumerated() {
            let length = Double(scene.seconds * scene.repetitions)
            if playerTime < start + length || i == all.count - 1 { return (i, scene, start) }
            start += length
        }
        return (0, all[0], 0)
    }
    var playerSceneName: String { playerPosition.scene.name }

    func playerFrame() -> NSImage? {
        let scene = playerPosition.scene
        renderDuration = scene.seconds
        defer { renderDuration = nil }
        return compositeImage(layers: scene.surfaces)
    }
    func seekPlayer(_ time: Double) {
        playerActive = true
        playerTime = min(max(0, time), playerDuration)
    }
    func skipScene(_ direction: Int) {
        let all = sceneSnapshot()
        let target = min(max(0, playerPosition.index + direction), all.count - 1)
        seekPlayer(Double(all.prefix(target).reduce(0) { $0 + $1.seconds * $1.repetitions }))
    }
    func togglePlayer() {
        if playing { pausePlayer(); return }
        if playerTime >= playerDuration { playerTime = 0 }
        guideMode = false
        playerActive = true
        playing = true
        playerTask = Task { @MainActor in
            var last = Date()
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 50_000_000)
                if Task.isCancelled { return }
                let now = Date()
                var time = playerTime + now.timeIntervalSince(last)
                last = now
                if time >= playerDuration {
                    if loopShow { time = time.truncatingRemainder(dividingBy: playerDuration) }
                    else { playerTime = playerDuration; playing = false; return }
                }
                playerTime = time
            }
        }
    }
    func pausePlayer() {
        playerTask?.cancel()
        playerTask = nil
        playing = false
    }
    func stopPlayer() {
        pausePlayer()
        playerActive = false
        playerTime = 0
    }

    // Wie Lightform Creator über gRPC (Port 50051), siehe LF1Tools/control.py.
    func sendPlaybackCommand(_ command: String, scene: Int = 0) {
        let host = lf1Address.trimmingCharacters(in:.whitespacesAndNewlines)
        guard IPv4Address(host) != nil else {
            notice = L10n.device("Bitte eine gültige LF1-IPv4-Adresse eingeben.")
            return
        }
        notice = L10n.text("Sende Befehl …")
        Task {
            do {
                try await LF1Tools.run("control", [command, host, String(scene)])
                notice = L10n.device("LF1 hat den Befehl bestätigt.")
            } catch {
                notice = error.localizedDescription
            }
        }
    }

    func addGuidePoint(_ point: MappingPoint) {
        if guideLines.isEmpty { guideLines = [[]] }
        guideLines[guideLines.count - 1].append(point)
    }
    func newGuideLine() {
        if guideLines.last?.isEmpty == false { guideLines.append([]) }
    }
    func removeGuidePoint() {
        while guideLines.last?.isEmpty == true { guideLines.removeLast() }
        guard !guideLines.isEmpty else { return }
        guideLines[guideLines.count - 1].removeLast()
        if guideLines.last?.isEmpty == true { guideLines.removeLast() }
    }
    var guideShape: [MappingPoint]? {
        guideLines.last(where: { !$0.isEmpty }).flatMap { $0.count >= 3 ? $0 : nil }
    }
    // Schliesst den letzten Linienzug und legt ihn als maskierte Fläche an.
    func addSurfaceFromGuide() {
        guard let points = guideShape,
              let context = CGContext(data: nil, width: 1920, height: 1080, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
        context.setFillColor(gray: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 1920, height: 1080))
        context.setFillColor(gray: 1, alpha: 1)
        context.addLines(between: points.map { CGPoint(x: $0.x * 1920, y: (1 - $0.y) * 1080) })
        context.closePath()
        context.fillPath()
        guard let image = context.makeImage(),
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { return }
        addMask(png)
        guideMode = false
        guideLines = []
    }

    // Nur für das Livebild: Aufnahmen, Exporte und veröffentlichte Shows bleiben ohne Hilfslinien.
    private func addingGuides(to frame: NSImage) -> NSImage {
        guard guideMode, let base = frame.cgImage(forProposedRect: nil, context: nil, hints: nil),
              let context = CGContext(data: nil, width: 1920, height: 1080, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return frame }
        context.draw(base, in: CGRect(x: 0, y: 0, width: 1920, height: 1080))
        func pixel(_ p: MappingPoint) -> CGPoint { CGPoint(x: p.x * 1920, y: (1 - p.y) * 1080) }
        context.setStrokeColor(red: 1, green: 1, blue: 1, alpha: 1)
        context.setLineWidth(3)
        for line in guideLines where !line.isEmpty { context.addLines(between: line.map(pixel)) }
        context.strokePath()
        if let cursor = guideCursor {
            let c = pixel(cursor)
            context.setStrokeColor(red: 1, green: 0.9, blue: 0, alpha: 1)
            context.setLineWidth(2)
            context.strokeLineSegments(between: [CGPoint(x: 0, y: c.y), CGPoint(x: 1920, y: c.y),
                                                 CGPoint(x: c.x, y: 0), CGPoint(x: c.x, y: 1080)])
            if let last = guideLines.last?.last { context.strokeLineSegments(between: [pixel(last), c]) }
        }
        guard let result = context.makeImage() else { return frame }
        return NSImage(cgImage: result, size: NSSize(width: 1920, height: 1080))
    }

    func addMask(_ png: Data) {
        checkpoint()
        var surface = MappingSurface.make(surfaces.count + 1)
        surface.corners = [.init(x:0,y:0), .init(x:1,y:0), .init(x:1,y:1), .init(x:0,y:1)]
        surface.maskPNG = png
        surface.effect = 0
        surfaces.append(surface)
        selectedID = surface.id
    }

    private lazy var originals = OriginalRenderer()
    private var lastOriginalError: String?
    private lazy var effects = SurfaceEffects()
    private var clips: [UUID: MovieTexture] = [:]
    private var stills: [UUID: NSImage] = [:]

    func imageFor(_ surface: MappingSurface) -> NSImage? {
        if let effect = surface.effect {
            if let definition = OriginalDefinition.all.first(where: { $0.id == effect }) {
                do {
                    return try originals?.frame(definition, settings: surface.originalSettings ?? [:],
                        speed: surface.speed ?? 1, duration: Double(renderDuration ?? movieSeconds),
                        level: (surface.audioStrength ?? 0) > 0 ? audio.input.level() * (surface.audioStrength ?? 0) : 0,
                        rgb: image, disp: disparityImage, normals: normalImage)
                } catch {
                    let msg = error.localizedDescription
                    if lastOriginalError != msg {
                        lastOriginalError = msg
                        DispatchQueue.main.async { [weak self] in self?.notice = msg }
                    }
                    return nil
                }
            }
            guard (0..<116).contains(effect) else { return nil }
            let reference: NSImage?
            switch effect {
            case 13: reference = normalImage
            case 14,32,33: reference = disparityImage
            case 15,34,35: reference = distanceImage
            default: reference = image
            }
            if ((13...15).contains(effect) || (28...35).contains(effect)) && reference == nil { return nil }
            return effects?.frame(effect, speed: surface.speed ?? 1, scale: surface.scale ?? 1, modulation: (surface.audioStrength ?? 0) > 0 ? audio.input.level() * (surface.audioStrength ?? 0) : 0, reference: reference)
        }
        guard let id = surface.mediaID else { return surface.usesScanImage == true ? image : nil }
        guard let asset = media.first(where: { $0.id == id }) else { return nil }
        if asset.kind == .video {
            if clips[id] == nil, let path = asset.videoPath {
                clips[id] = MovieTexture(url: URL(fileURLWithPath: path))
            }
            return clips[id]?.frame()
        }
        if stills[id] == nil, let data = asset.imageData { stills[id] = NSImage(data: data) }
        return stills[id]
    }

    func detectSurfaces() {
        guard let image, let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
        else { notice = L10n.text("Zuerst ein Referenzbild importieren"); return }
        let request = VNDetectRectanglesRequest()
        request.maximumObservations = 24
        request.minimumConfidence = 0.65
        request.minimumSize = 0.06
        do {
            try VNImageRequestHandler(cgImage: cg).perform([request])
            let observations = request.results ?? []
            guard !observations.isEmpty else { notice = L10n.text("Keine Vierecke im Bild erkannt"); return }
            checkpoint()
            let ratio = CGFloat(cg.width) / CGFloat(cg.height)
            let width = min(1, ratio / (16.0 / 9))
            let height = min(1, (16.0 / 9) / ratio)
            for observation in observations {
                var surface = MappingSurface.make(surfaces.count + 1)
                surface.corners = [observation.topLeft, observation.topRight,
                                   observation.bottomRight, observation.bottomLeft].map {
                    MappingPoint(x: (1-width)/2 + $0.x * width,
                                 y: (1-height)/2 + (1-$0.y) * height)
                }
                surfaces.append(surface)
            }
            selectedID = surfaces.last?.id
            notice = L10n.format("%@ Flächen erkannt. Ecken im Editor prüfen.", String(observations.count))
        } catch { notice = error.localizedDescription }
    }
    func addMedia() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .tiff, .heic, .movie, .mpeg4Movie]
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            let isVideo = ["mov", "mp4", "m4v"].contains(url.pathExtension.lowercased())
            if isVideo {
                media.append(MediaAsset(name: url.lastPathComponent, kind: .video, videoPath: url.path))
            } else if let data = try? Data(contentsOf: url), NSImage(data: data) != nil {
                media.append(MediaAsset(name: url.lastPathComponent, kind: .image, imageData: data))
            }
        }
        notice = L10n.text("Medien importiert. Videos sind als externe Dateien verknüpft.")
    }
    func assignMedia(_ source: String) {
        guard let selectedID, let index = surfaces.firstIndex(where: { $0.id == selectedID }) else { return }
        checkpoint()
        surfaces[index].mediaID = UUID(uuidString: source)
        surfaces[index].usesScanImage = source == "scan"
    }
    func moveSelected(_ delta: Int) {
        guard let selectedID, let index = surfaces.firstIndex(where: { $0.id == selectedID }) else { return }
        let destination = index + delta
        guard surfaces.indices.contains(destination) else { return }
        checkpoint()
        surfaces.swapAt(index, destination)
    }
    func toggleSelectedVisibility() {
        guard let selectedID, let index = surfaces.firstIndex(where: { $0.id == selectedID }) else { return }
        checkpoint()
        surfaces[index].isVisible.toggle()
    }
    // Ein Schritt betrifft entweder die Flächen einer Szene oder die Szenenliste.
    private enum UndoStep {
        case surfaces(scene: UUID, [MappingSurface])
        case scenes([ShowScene], active: UUID)
    }
    private var undoStack: [UndoStep] = []
    private var redoStack: [UndoStep] = []

    private func record(_ step: UndoStep) {
        undoStack.append(step)
        if undoStack.count > 60 { undoStack.removeFirst() }
        redoStack.removeAll()
    }
    func checkpoint() { record(.surfaces(scene:scenes[activeIndex].id,surfaces)) }
    private func checkpointScenes() { record(.scenes(sceneSnapshot(),active:scenes[activeIndex].id)) }
    func undo() {
        guard let step = undoStack.popLast(), let inverse = apply(step) else { return }
        redoStack.append(inverse)
    }
    func redo() {
        guard let step = redoStack.popLast(), let inverse = apply(step) else { return }
        undoStack.append(inverse)
    }
    // Stellt einen Schritt her und liefert den Gegenschritt.
    private func apply(_ step: UndoStep) -> UndoStep? {
        switch step {
        case let .surfaces(id, previous):
            guard let index = scenes.firstIndex(where: { $0.id == id }) else { return nil }
            selectScene(index)
            let inverse = UndoStep.surfaces(scene:id,surfaces)
            surfaces = previous
            return inverse
        case let .scenes(previous, active):
            let current = sceneSnapshot()
            let inverse = UndoStep.scenes(current,active:scenes[activeIndex].id)
            // Noch vorhandene Szenen behalten ihren heutigen Inhalt (Name, Dauer, Flächen).
            scenes = previous.map { old in current.first(where: { $0.id == old.id }) ?? old }
            activate(scenes.firstIndex(where: { $0.id == active }) ?? 0)
            return inverse
        }
    }
    func addSurface() {
        checkpoint()
        let item = MappingSurface.make(surfaces.count + 1)
        surfaces.append(item)
        selectedID = item.id
    }
    func duplicateSelected() {
        guard let selectedID,
              let original = surfaces.first(where: { $0.id == selectedID }) else { return }
        checkpoint()
        var duplicate = original
        duplicate.id = UUID()
        duplicate.name = L10n.format("%@ Kopie", original.name)
        duplicate.corners = original.corners.map {
            MappingPoint(x: min(1, $0.x + 0.035), y: min(1, $0.y + 0.035))
        }
        surfaces.append(duplicate)
        self.selectedID = duplicate.id
        notice = L10n.text("Fläche dupliziert")
    }
    func removeSelected() {
        guard let selectedID else { return }
        checkpoint()
        surfaces.removeAll { $0.id == selectedID }
        self.selectedID = nil
    }
    func resetSelected() {
        guard let id = selectedID, let index = surfaces.firstIndex(where: {$0.id == id}) else { return }
        checkpoint()
        surfaces[index].corners = MappingSurface.make(1).corners
    }
    func importImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .tiff, .heic]
        if panel.runModal() == .OK, let url = panel.url, let loaded = NSImage(contentsOf: url) {
            deviceScan = nil
            image = loaded
            showBackground = true
            calibrationVisible = false
            geometry = nil
            notice = L10n.format("Bild geladen: %@", url.lastPathComponent)
        }
    }
    func imageData() -> Data? {
        guard let image, let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else { return nil }
        return rep.representation(using: .png, properties: [:])
    }
    // Stand beim letzten Speichern oder Öffnen, um ungespeicherte Änderungen zu erkennen.
    private lazy var savedState: Data? = nil
    private func currentState() -> Data? {
        struct State: Encodable {
            let scenes: [ShowScene]
            let title: String
            let loopShow: Bool
            let media: [MediaAsset]
            let image: Int?
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try? encoder.encode(State(scenes:sceneSnapshot(),title:title,loopShow:loopShow,media:media,
                                         image:image.map { ObjectIdentifier($0).hashValue }))
    }
    var hasUnsavedChanges: Bool { currentState() != savedState }
    func markAsSaved() { savedState = currentState() }

    // Fragt bei Änderungen nach. false bedeutet: abbrechen, nichts verwerfen.
    func confirmDiscard() -> Bool {
        guard hasUnsavedChanges else { return true }
        let alert = NSAlert()
        alert.messageText = L10n.text("Änderungen am Projekt speichern?")
        alert.informativeText = L10n.text("Nicht gespeicherte Änderungen gehen sonst verloren.")
        alert.addButton(withTitle:L10n.text("Speichern"))
        alert.addButton(withTitle:L10n.text("Abbrechen"))
        alert.addButton(withTitle:L10n.text("Nicht speichern"))
        switch alert.runModal() {
        case .alertFirstButtonReturn: return saveProject()
        case .alertThirdButtonReturn: return true
        default: return false
        }
    }

    @discardableResult
    func saveProject() -> Bool {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = L10n.text("Open Lightform-Mapping.json")
        guard panel.runModal() == .OK, let url = panel.url else { return false }
        do {
            let data = try JSONEncoder().encode(MappingDocument(scenes:sceneSnapshot(),activeScene:scenes[activeIndex].id,loopShow:loopShow,title: title, surfaces: surfaces, deviceScan: deviceScan, geometry: geometry, imagePNG: imageData(), media: media))
            try data.write(to: url, options: .atomic)
            notice = L10n.format("Projekt mit Flächen und Bild gespeichert: %@", url.lastPathComponent)
            markAsSaved()
            return true
        } catch {
            notice = L10n.format("Speichern fehlgeschlagen: %@", error.localizedDescription)
            return false
        }
    }
    func loadProject() {
        guard confirmDiscard() else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let data = try Data(contentsOf: url)
            let project = try JSONDecoder().decode(MappingDocument.self, from: data)
            clips.removeAll()
            stills.removeAll()
            title = project.title
            scenes = (project.scenes ?? []).map { stored in
                var scene = stored
                scene.seconds = min(300,max(1,scene.seconds))
                scene.repetitions = min(32,max(1,scene.repetitions))
                scene.surfaces = scene.surfaces.filter { $0.corners.count == 4 }
                return scene
            }
            if scenes.isEmpty { scenes = [ShowScene(name:L10n.format("Szene %@", "1"),surfaces:project.surfaces.filter { $0.corners.count == 4 },seconds:30)] }
            activate(scenes.firstIndex(where: { $0.id == project.activeScene }) ?? 0)
            loopShow = project.loopShow ?? false
            deviceScan = project.deviceScan
            geometry = project.geometry
            image = project.imagePNG.flatMap(NSImage.init(data:))
            showBackground = true
            calibrationVisible = false
            guideLines = []
            guideMode = false
            stopPlayer()
            media = project.media ?? []
            selectedID = nil
            undoStack = []
            redoStack = []
            savedState = currentState()
            notice = L10n.format("Projekt geladen: %@", url.lastPathComponent)
        } catch { notice = L10n.format("Öffnen fehlgeschlagen: %@", error.localizedDescription) }
    }
    // Separates lokales Ausgabefenster. Keine Kommunikation mit dem LF1.
    private var projectionWindow: NSWindow?

    func compositeImage(size: CGSize? = nil,layers sceneSurfaces: [MappingSurface]? = nil) -> NSImage? {
        let size = size ?? exportSize
        let layers = (sceneSurfaces ?? surfaces).filter { $0.isVisible && $0.opacity > 0 }.compactMap { surface in
            imageFor(surface).map { ($0, surface) }
        }
        guard let cg = PerspectiveRenderer.composite(layers: layers, size: size)
        else { return nil }
        return NSImage(cgImage: cg, size: size)
    }

    // Aus dem Lightform-Creator-PCAP bestätigt: POST /livelight/frame,
    // Content-Type image/jpeg, Port 7344. Ausschließlich auf ausdrücklichen Klick.
    func uploadToLF1() {
        guard !isUploading, !isLiveStreaming else { return }
        let octets = lf1Address.split(separator: ".", omittingEmptySubsequences: false)
        guard octets.count == 4,
              octets.allSatisfy({ part in
                  guard let value = UInt8(part), !part.isEmpty else { return false }
                  return String(value) == part
              }),
              let url = URL(string: "http://\(lf1Address):7344/livelight/frame") else {
            uploadStatus = L10n.text("Ungültige IPv4-Adresse")
            return
        }
        guard let image = compositeImageAtFullHD(),
              let jpeg = LF1JPEGEncoder.encode(image: image, width: 1920, height: 1080) else {
            uploadStatus = L10n.text("Kein Mapping-Bild vorhanden oder JPEG konnte nicht erzeugt werden")
            return
        }
        let confirmation = NSAlert()
        confirmation.messageText = L10n.device("Bild an LF1 senden?")
        confirmation.informativeText = L10n.format("Ein einzelnes JPEG (1920 × 1080, %@ Bytes) wird an %@:7344 gesendet. Dies kann die aktuelle Projektion verändern.", String(jpeg.count), lf1Address)
        confirmation.informativeText += deviceModel.warning
        confirmation.alertStyle = .warning
        confirmation.addButton(withTitle: L10n.text("Jetzt projizieren"))
        confirmation.addButton(withTitle: L10n.text("Abbrechen"))
        guard confirmation.runModal() == .alertFirstButtonReturn else { return }
        isUploading = true
        uploadStatus = L10n.device("Übertrage JPEG an LF1 …")
        Task { @MainActor in
            defer { isUploading = false }
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("image/jpeg", forHTTPHeaderField: "Content-Type")
            request.setValue("Lightform HTTP Client", forHTTPHeaderField: "User-Agent")
            request.setValue("*/*", forHTTPHeaderField: "Accept")
            request.timeoutInterval = 20
            do {
                let (data, response) = try await URLSession.shared.upload(for: request, from: jpeg)
                guard let http = response as? HTTPURLResponse else {
                    uploadStatus = L10n.text("Keine gültige HTTP-Antwort")
                    return
                }
                let responseText = String(data: data, encoding: .utf8) ?? ""
                if (200..<300).contains(http.statusCode) {
                    uploadStatus = L10n.deviceFormat("LF1 hat das Bild angenommen (HTTP %@)", String(http.statusCode))
                    if !responseText.isEmpty { uploadStatus += ": " + String(responseText.prefix(120)) }
                } else {
                    uploadStatus = L10n.deviceFormat("LF1 meldet HTTP %@: %@", String(http.statusCode), String(responseText.prefix(160)))
                }
            } catch {
                uploadStatus = L10n.format("Übertragung fehlgeschlagen: %@", error.localizedDescription)
            }
        }
    }

    private func startExperimentalLF1Control() {
        guard experimentalControl else { return }
        guard let helper = Bundle.main.url(forResource: "lf1_live_control", withExtension: "py") else {
            uploadStatus = L10n.device("LF1-Steuerung fehlt im App-Bundle")
            return
        }
        let process = Process()
        process.executableURL = LF1Tools.pythonURL
        process.arguments = ["-u", helper.path, lf1Address]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        process.terminationHandler = { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if self.isLiveStreaming {
                    self.uploadStatus = L10n.text("Experimentelle gRPC-Steuerung beendet – Livebild läuft ggf. ohne Aktivierung")
                }
            }
        }
        do {
            try process.run()
            liveControlProcess = process
        } catch {
            uploadStatus = L10n.deviceFormat("LF1-gRPC-Steuerung: %@", error.localizedDescription)
        }
    }

    private func stopExperimentalLF1Control() {
        if let process = liveControlProcess, process.isRunning { process.terminate() }
        liveControlProcess = nil
    }

    // Wiederholt das aktuelle zusammengesetzte Standbild mit höchstens ca. 8 fps.
    // Die Live-Modus-Aktivierung des LF1 ist weiterhin nicht bekannt.
    func startLiveStreaming() {
        guard liveTask == nil, !isLiveStreaming, !isUploading else { return }
        let octets = lf1Address.split(separator: ".", omittingEmptySubsequences: false)
        guard octets.count == 4,
              octets.allSatisfy({ part in
                  guard let value = UInt8(part), !part.isEmpty else { return false }
                  return String(value) == part
              }),
              let url = URL(string: "http://\(lf1Address):7344/livelight/frame")
        else {
            uploadStatus = L10n.text("Live-Start fehlgeschlagen: IP oder Mapping-Bild ungültig")
            return
        }

        let confirmation = NSAlert()
        confirmation.messageText = L10n.device("LF1-Livebild starten?")
        confirmation.informativeText = L10n.text("Bis zu 8 JPEG-Bilder/Sekunde. Optional bleibt eine experimentelle gRPC-Sitzung offen. Die fehleranfälligen 150-ms-Testbefehle aus Version 1.2 wurden entfernt; die Live-Aktivierung ist weiterhin nicht verifiziert. Creator vorher vollständig beenden.")
        confirmation.informativeText += deviceModel.warning
        confirmation.alertStyle = .warning
        confirmation.addButton(withTitle: L10n.text("Live starten"))
        confirmation.addButton(withTitle: L10n.text("Abbrechen"))
        guard confirmation.runModal() == .alertFirstButtonReturn else { return }

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 3
        config.timeoutIntervalForResource = 5
        let session = URLSession(configuration: config)
        liveSession = session
        liveFrameCount = 0
        startExperimentalLF1Control()
        isLiveStreaming = true
        uploadStatus = L10n.text("Livebild läuft – Mapping wird laufend gerendert …")
        liveTask = Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                self.isLiveStreaming = false
                self.liveTask = nil
                session.invalidateAndCancel()
                self.liveSession = nil
                self.stopExperimentalLF1Control()
            }
            while !Task.isCancelled {
                let started = ContinuousClock.now
                let size = CGSize(width: 1920, height: 1080)
                let frame = self.addingGuides(to: self.compositeImageAtFullHD() ?? NSImage(size: size))
                guard let jpeg = LF1JPEGEncoder.encode(image: frame, width: 1920, height: 1080) else {
                    self.uploadStatus = L10n.text("Live gestoppt: JPEG konnte nicht erzeugt werden")
                    break
                }
                var request = URLRequest(url: url)
                request.httpMethod = "POST"
                request.setValue("image/jpeg", forHTTPHeaderField: "Content-Type")
                request.setValue("Lightform HTTP Client", forHTTPHeaderField: "User-Agent")
                request.setValue("*/*", forHTTPHeaderField: "Accept")
                request.timeoutInterval = 3
                do {
                    let (_, response) = try await session.upload(for: request, from: jpeg)
                    guard !Task.isCancelled else { break }
                    guard let http = response as? HTTPURLResponse,
                          (200..<300).contains(http.statusCode) else {
                        self.uploadStatus = L10n.device("Live gestoppt: LF1 antwortet nicht mit HTTP 2xx")
                        break
                    }
                    self.liveFrameCount += 1
                    if self.liveFrameCount % 8 == 0 || self.liveFrameCount == 1 {
                        self.uploadStatus = L10n.format("Livebild: %@ Bilder bestätigt (HTTP %@)", String(self.liveFrameCount), String(http.statusCode))
                    }
                } catch {
                    if !Task.isCancelled { self.uploadStatus = L10n.format("Live gestoppt: %@", error.localizedDescription) }
                    break
                }
                let elapsed = started.duration(to: .now)
                let remaining = Duration.milliseconds(125) - elapsed
                if remaining > .zero {
                    try? await Task.sleep(for: remaining)
                }
            }
        }
    }

    func stopLiveStreaming() {
        guard isLiveStreaming else { return }
        liveTask?.cancel()
        liveSession?.invalidateAndCancel()
        stopExperimentalLF1Control()
        isLiveStreaming = false
        uploadStatus = L10n.format("Livebild gestoppt (%@ Bilder übertragen)", String(liveFrameCount))
    }

    private func compositeImageAtFullHD() -> NSImage? {
        compositeImage(size: CGSize(width: 1920, height: 1080))
    }

    func showProjectionWindow() {
        let content = ProjectionView(mapping: self)
        if let window = projectionWindow {
            window.contentView = NSHostingView(rootView: content)
            window.makeKeyAndOrderFront(nil)
        } else {
            let window = NSWindow(
                contentRect: NSRect(x: 120, y: 120, width: 960, height: 540),
                styleMask: [.titled, .closable, .resizable, .miniaturizable],
                backing: .buffered, defer: false)
            window.title = L10n.text("Open Lightform – Projektionsvorschau (lokal)")
            window.contentView = NSHostingView(rootView: content)
            window.isReleasedWhenClosed = false
            window.makeKeyAndOrderFront(nil)
            projectionWindow = window
        }
        notice = L10n.device("Projektionsvorschau aktualisiert. Fenster auf zweiten Bildschirm ziehen; keine LF1-Übertragung.")
    }

    // Zusammengesetzte Projektionsausgabe: sichtbare Bildflächen in Ebenenreihenfolge.
    // Transparenz wird berücksichtigt, Hintergrund/Raster/Griffe werden nicht exportiert.
    func exportCompositePNG() {
        let size = exportSize
        let visible = surfaces.filter { $0.isVisible && $0.opacity > 0 }
        let layers: [(NSImage, MappingSurface)] = visible.compactMap { surface in
            guard let image = imageFor(surface) else { return nil }
            return (image, surface)
        }
        guard !layers.isEmpty else {
            notice = L10n.text("Keine sichtbaren Bildflächen für den Gesamtexport vorhanden")
            return
        }
        guard let png = PerspectiveRenderer.renderComposite(layers: layers, size: size) else {
            notice = L10n.text("Gesamtexport konnte nicht gerendert werden")
            return
        }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = L10n.text("Open Lightform-Gesamtprojektion.png")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try png.write(to: url, options: .atomic)
            notice = L10n.format("Gesamte Projektion exportiert: %@", url.lastPathComponent)
        } catch { notice = L10n.format("Export fehlgeschlagen: %@", error.localizedDescription) }
    }
    // Export rendert eine einzelne ausgewählte Fläche auf transparenter Leinwand.
    func exportPNG() {
        guard let id = selectedID,
              let surface = surfaces.first(where: {$0.id == id}),
              let image = imageFor(surface),
              let png = PerspectiveRenderer.render(image: image, surface: surface, size: exportSize) else {
            notice = L10n.text("Für den PNG-Export ein Bild laden und eine Fläche auswählen")
            return
        }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = L10n.text("Open Lightform-Mapping.png")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try png.write(to: url, options: .atomic); notice = L10n.format("PNG exportiert: %@", url.lastPathComponent) }
        catch { notice = L10n.format("Export fehlgeschlagen: %@", error.localizedDescription) }
    }
}

// JPEG hat keine Transparenz: Alpha-Flächen werden auf schwarzem Hintergrund ausgegeben.
enum LF1JPEGEncoder {
    static func encode(image: NSImage, width: Int, height: Int) -> Data? {
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
            isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0),
              let context = NSGraphicsContext(bitmapImageRep: bitmap) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        NSColor.black.setFill()
        NSRect(x: 0, y: 0, width: width, height: height).fill()
        image.draw(in: NSRect(x: 0, y: 0, width: width, height: height),
                   from: .zero, operation: .sourceOver, fraction: 1)
        context.flushGraphics()
        NSGraphicsContext.restoreGraphicsState()
        return bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.88])
    }
}

// Core Image erzeugt die tatsächliche perspektivische Bildverzerrung (nicht nur einen Rahmen).
enum PerspectiveRenderer {
    static let context: CIContext = {
        if let device = MTLCreateSystemDefaultDevice() {
            return CIContext(mtlDevice: device, options: [.cacheIntermediates: false])
        }
        return CIContext(options: [.useSoftwareRenderer: true])
    }()

    static func composite(layers: [(NSImage, MappingSurface)], size: CGSize) -> CGImage? {
        let canvas = CGRect(origin: .zero, size: size)
        let context = Self.context
        var composition = CIImage(color: .clear).cropped(to: canvas)
        for (image, surface) in layers {
            guard let warped = warp(image: image, surface: surface, size: size) else { continue }
            let alpha = CGFloat(min(1, max(0, surface.opacity)))
            let matrix = CIFilter.colorMatrix()
            matrix.inputImage = warped
            matrix.aVector = CIVector(x: 0, y: 0, z: 0, w: alpha)
            guard let adjusted = matrix.outputImage else { continue }
            switch surface.blend {
            case "Addieren": composition = adjusted.applyingFilter("CIAdditionCompositing", parameters: [kCIInputBackgroundImageKey: composition])
            case "Multiplizieren": composition = adjusted.applyingFilter("CIMultiplyBlendMode", parameters: [kCIInputBackgroundImageKey: composition])
            case "Negativ multiplizieren": composition = adjusted.applyingFilter("CIScreenBlendMode", parameters: [kCIInputBackgroundImageKey: composition])
            default: composition = adjusted.composited(over: composition)
            }
            composition = composition.cropped(to: canvas)
        }
        let black = CIImage(color: CIColor(red:0,green:0,blue:0,alpha:1)).cropped(to:canvas)
        return context.createCGImage(composition.composited(over:black), from: canvas)
    }

    static func renderComposite(layers: [(NSImage, MappingSurface)], size: CGSize) -> Data? {
        guard let cg = composite(layers: layers, size: size) else { return nil }
        return NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])
    }
    static func warp(image: NSImage, surface: MappingSurface, size: CGSize) -> CIImage? {
        guard surface.corners.count == 4,
              let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let input = CIImage(cgImage: cg)
        let w = size.width, h = size.height
        var scaled = input.transformed(by: CGAffineTransform(scaleX: w / input.extent.width, y: h / input.extent.height))
        if let data = surface.maskPNG {
            guard let mask = CIImage(data:data), !mask.extent.isEmpty else { return nil }
            let scaledMask = mask.transformed(by: CGAffineTransform(scaleX: w/mask.extent.width, y: h/mask.extent.height))
            scaled = scaled.applyingFilter("CIBlendWithMask", parameters: [
                kCIInputBackgroundImageKey: CIImage(color: .clear).cropped(to: scaled.extent),
                kCIInputMaskImageKey: scaledMask
            ])
        }
        let filter = CIFilter.perspectiveTransform()
        filter.inputImage = scaled
        // CI-Koordinaten haben ihren Ursprung unten links.
        let c = surface.corners
        func point(_ i: Int) -> CGPoint { CGPoint(x: c[i].x * w, y: (1 - c[i].y) * h) }
        filter.topLeft = point(0)
        filter.topRight = point(1)
        filter.bottomRight = point(2)
        filter.bottomLeft = point(3)
        let canvas = CGRect(origin:.zero,size:size)
        let corners = (0..<4).map { point($0) }
        guard let output = filter.outputImage, let matte = footprint(corners,size:size) else { return nil }
        return output.cropped(to:canvas).applyingFilter("CIBlendWithMask",parameters:[
            kCIInputMaskImageKey:matte,
            kCIInputBackgroundImageKey:CIImage(color:.clear).cropped(to:canvas)
        ])
    }

    // Cache by exact projector-space geometry so moving a corner invalidates its matte.
    private static let footprints = NSCache<NSString,CIImage>()
    private static func footprint(_ points:[CGPoint],size:CGSize) -> CIImage? {
        let w=Int(size.width), h=Int(size.height)
        guard w>0,h>0,points.allSatisfy({ $0.x.isFinite && $0.y.isFinite }) else { return nil }
        let key = ("\(w)x\(h):"+points.map { "\($0.x),\($0.y)" }.joined(separator:"/")) as NSString
        if let cached=footprints.object(forKey:key) { return cached }
        guard let ctx=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:0,
            space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGImageAlphaInfo.none.rawValue) else { return nil }
        ctx.setFillColor(gray:0,alpha:1)
        ctx.fill(CGRect(origin:.zero,size:size))
        ctx.setFillColor(gray:1,alpha:1)
        ctx.addLines(between:points)
        ctx.closePath()
        ctx.fillPath()
        guard let cg=ctx.makeImage() else { return nil }
        let matte=CIImage(cgImage:cg)
        footprints.totalCostLimit=32*1024*1024
        footprints.setObject(matte,forKey:key,cost:w*h)
        return matte
    }

    static func render(image: NSImage, surface: MappingSurface, size: CGSize) -> Data? {
        guard let output = warp(image: image, surface: surface, size: size) else { return nil }
        let canvas = CGRect(origin: .zero, size: size)
        let context = Self.context
        guard let rendered = context.createCGImage(output, from: canvas) else { return nil }
        let rep = NSBitmapImageRep(cgImage: rendered)
        return rep.representation(using: .png, properties: [:])
    }
}

// Reine lokale Kalibriermuster. Sie werden niemals automatisch zum LF1 gesendet.
enum CalibrationRenderer {
    static func render(style: MappingModel.CalibrationStyle, size: CGSize) -> Data? {
        let width = Int(size.width), height = Int(size.height)
        guard width > 0, height > 0 else { return nil }
        let image = NSImage(size: size)
        image.lockFocus()
        defer { image.unlockFocus() }
        let bounds = NSRect(origin: .zero, size: size)
        (style == .white ? NSColor.white : NSColor.black).setFill()
        bounds.fill()
        if style == .grid {
            NSColor.white.withAlphaComponent(0.75).setStroke()
            let lines = NSBezierPath()
            lines.lineWidth = 1
            for x in stride(from: 0, through: width, by: max(1, width / 16)) {
                lines.move(to: NSPoint(x: x, y: 0))
                lines.line(to: NSPoint(x: x, y: height))
            }
            for y in stride(from: 0, through: height, by: max(1, height / 9)) {
                lines.move(to: NSPoint(x: 0, y: y))
                lines.line(to: NSPoint(x: width, y: y))
            }
            lines.stroke()
            NSColor.systemRed.setStroke()
            let cross = NSBezierPath()
            cross.lineWidth = 3
            cross.move(to: NSPoint(x: width / 2, y: 0))
            cross.line(to: NSPoint(x: width / 2, y: height))
            cross.move(to: NSPoint(x: 0, y: height / 2))
            cross.line(to: NSPoint(x: width, y: height / 2))
            cross.stroke()
        } else if style == .checkerboard {
            let columns = 16, rows = 9
            for row in 0..<rows {
                for col in 0..<columns where (row + col) % 2 == 0 {
                    NSColor.white.setFill()
                    NSRect(x: CGFloat(col) * size.width / CGFloat(columns),
                           y: CGFloat(row) * size.height / CGFloat(rows),
                           width: size.width / CGFloat(columns),
                           height: size.height / CGFloat(rows)).fill()
                }
            }
        }
        guard let tiff = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff) else { return nil }
        return bitmap.representation(using: .png, properties: [:])
    }
}

private enum WorkStep: Int, CaseIterable {
    case scan, surfaces, effects, publish
    var title: String {
        ["Scannen", "Flächen", "Effekte", "Veröffentlichen"][rawValue]
    }
}

struct MappingEditorView: View {
    @StateObject private var mapping = MappingModel()
    @State private var selecting = false
    @State private var editingMask = false
    @State private var dragOrigin: MappingPoint?

    private func preview(for surface: MappingSurface, size: CGSize) -> NSImage? {
        guard mapping.showWarp, let image = mapping.imageFor(surface),
              let warped = PerspectiveRenderer.warp(image: image, surface: surface, size: size),
              let cg = PerspectiveRenderer.context.createCGImage(warped, from: CGRect(origin: .zero, size: size)) else { return nil }
        return NSImage(cgImage: cg, size: size)
    }


    @State private var devicePanel = false
    @State private var step = WorkStep.scan
    @StateObject private var device = DeviceModel()

    private let panelColor = Color(white: 0.105)
    private let stageColor = Color(white: 0.14)

    var body: some View {
        VStack(spacing: 0) {
            toolBar
            Divider()
            HStack(spacing: 0) {
                layers.frame(width: 185)
                Divider()
                VStack(spacing: 0) {
                    HStack {
                        Image(systemName: "square.dashed")
                        Text(mapping.scenes[mapping.activeIndex].name).fontWeight(.medium)
                        Spacer()
                        if mapping.guideMode { guideControls }
                    }.padding(.horizontal, 14).frame(height: 34)
                    canvas.padding(8).background(stageColor)
                    Divider()
                    SceneStrip(mapping: mapping)
                }
                Divider()
                inspector.frame(width: 265)
            }
            Divider()
            HStack {
                if mapping.deviceBusy { ProgressView().controlSize(.small) }
                Text(mapping.notice).lineLimit(2).textSelection(.enabled)
                Spacer()
                Text(mapping.uploadStatus).lineLimit(2)
            }.font(.caption).foregroundStyle(.secondary).padding(.horizontal, 12).frame(minHeight: 30)
        }
        .background(panelColor).preferredColorScheme(.dark).disabled(mapping.deviceBusy)
        .sheet(isPresented: $selecting) {
            SelectionEditor(reference: mapping.image, disparity: mapping.disparityImage, distance: mapping.distanceImage, commit: mapping.addMask)
        }
        .sheet(isPresented: $devicePanel) {
            VStack {
                TabView {
                    DeviceStatusView(device: device).tabItem { Text(L10n.device("LF1-Gerät")) }
                    LF1ProtocolAnalysisView().tabItem { Text(L10n.text("Protokollanalyse")) }
                }
                Button(L10n.text("Schließen")) { devicePanel = false }.keyboardShortcut(.cancelAction)
            }.padding().frame(width: 800, height: 560).onDisappear { device.shutdown() }
        }
    }

    private var toolBar: some View {
        HStack(spacing: 8) {
            Menu {
                Button(L10n.text("Projekt öffnen …")) { mapping.loadProject() }
                Button(L10n.text("Projekt speichern …")) { mapping.saveProject() }
                Divider()
                Button(L10n.text("Fläche als PNG …")) { mapping.exportPNG() }
                Button(L10n.text("Gesamt-PNG …")) { mapping.exportCompositePNG() }
            } label: { Label(L10n.text("Datei"), systemImage: "folder") }.fixedSize()
            Spacer()
            ForEach(WorkStep.allCases, id: \.self) { item in
                Button { step = item } label: {
                    Text("\(item.rawValue + 1)  " + L10n.text(item.title)).frame(minWidth: 100)
                }
                .buttonStyle(.borderedProminent)
                .tint(step == item ? Color(red: 0, green: 0.52, blue: 0.42) : Color.gray.opacity(0.35))
            }
            Spacer()
            Button { mapping.showProjectionWindow() } label: { Label(L10n.text("Vorschau"), systemImage: "display") }
            Button { devicePanel = true } label: { Image(systemName: "slider.horizontal.3") }
                .help(Text(L10n.text("Gerätesteuerung und Diagnose"))).accessibilityLabel(Text(L10n.text("Gerätesteuerung und Diagnose")))
        }.padding(.horizontal, 12).frame(height: 48)
        .onChange(of: step) { _, _ in mapping.guideMode = false }
    }

    private func layerSource(_ surface: MappingSurface) -> String? {
        if let id = surface.effect {
            if let original = OriginalDefinition.all.first(where: { $0.id == id }) { return original.title }
            if SurfaceEffects.names.indices.contains(id) { return SurfaceEffects.names[id] }
            if (36..<116).contains(id) {
                return SurfaceEffects.motifs[(id-36)/4] + " · " + SurfaceEffects.spaces[(id-36)%4]
            }
        }
        if let id = surface.mediaID { return mapping.media.first(where: { $0.id == id })?.name }
        return surface.usesScanImage == true ? L10n.text("Scanbild") : nil
    }

    private var guideControls: some View {
        HStack(spacing: 6) {
            Button(L10n.text("Neue Linie")) { mapping.newGuideLine() }.keyboardShortcut(.return, modifiers: [])
            Button(L10n.text("Punkt zurück")) { mapping.removeGuidePoint() }.keyboardShortcut(.delete, modifiers: [])
            Button(L10n.text("Alle löschen")) { mapping.guideLines = [] }
            Button(L10n.text("Als Fläche")) { mapping.addSurfaceFromGuide() }.disabled(mapping.guideShape == nil)
            Button(L10n.text("Fertig")) { mapping.guideMode = false }.keyboardShortcut(.cancelAction)
        }.controlSize(.small)
    }

    private var layers: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(L10n.text("EBENEN")).font(.caption.bold()).tracking(1.4)
                Spacer()
                Button { mapping.addSurface() } label: { Image(systemName: "plus") }
                    .buttonStyle(.plain).help(Text(L10n.text("Fläche hinzufügen"))).accessibilityLabel(Text(L10n.text("Fläche hinzufügen")))
            }.padding(12)
            Divider()
            List(selection: $mapping.selectedID) {
                ForEach(mapping.surfaces.reversed()) { surface in
                    VStack(alignment: .leading, spacing: 5) {
                        Label(surface.name, systemImage: surface.isVisible ? "square.3.layers.3d" : "eye.slash")
                            .lineLimit(1)
                        if let source = layerSource(surface) {
                            Label(source, systemImage: "sparkles").font(.caption).foregroundStyle(.secondary)
                                .lineLimit(1).padding(.leading, 13)
                        }
                    }.padding(.vertical, 4).tag(surface.id)
                }
            }.listStyle(.sidebar).scrollContentBackground(.hidden)
        }
    }

    private var canvas: some View {
        GeometryReader { geo in
            let w = min(geo.size.width, geo.size.height * 16 / 9)
            let h = w * 9 / 16
            ZStack {
                Color.black
                if mapping.showBackground, let image = mapping.image {
                    Image(nsImage: image).resizable().scaledToFit()
                        .frame(width: w, height: h).opacity(mapping.surfaces.contains(where: { $0.isVisible }) ? 0.45 : 1.0)
                } else if mapping.image == nil && mapping.surfaces.isEmpty {
                    Text(L10n.text("Bild importieren und Fläche hinzufügen"))
                        .foregroundStyle(.gray)
                }
                if mapping.showGrid {
                    Path { path in
                        for i in 1..<10 {
                            let x = w * CGFloat(i) / 10
                            let y = h * CGFloat(i) / 10
                            path.move(to: CGPoint(x: x,y: 0)); path.addLine(to: CGPoint(x: x,y: h))
                            path.move(to: CGPoint(x: 0,y: y)); path.addLine(to: CGPoint(x: w,y: y))
                        }
                    }.stroke(.white.opacity(0.16), lineWidth: 0.6)
                }
                ForEach(mapping.surfaces.filter(\.isVisible)) { surface in
                    if surface.corners.count == 4 {
                        let selected = mapping.selectedID == surface.id
                        let points = surface.corners.map { CGPoint(x: $0.x * w, y: $0.y * h) }
                        let quad = Path { path in
                            path.move(to: points[0])
                            for p in points.dropFirst() { path.addLine(to: p) }
                            path.closeSubpath()
                        }
                        TimelineView(.animation(minimumInterval: 1.0 / 15,
                            paused: surface.effect == nil && !mapping.media.contains(where: { $0.id == surface.mediaID && $0.kind == .video }))) { _ in
                        if let warped = preview(for: surface, size: CGSize(width: 1280, height: 720)) {
                            Image(nsImage: warped).resizable().interpolation(.high)
                                .frame(width: w, height: h).opacity(surface.opacity).allowsHitTesting(false)
                        } else {
                            Color.clear
                        }
                        }
                        quad.stroke(selected ? .yellow : .cyan, lineWidth: selected ? 2.5 : 1.5)
                            .contentShape(quad)
                            .onTapGesture { mapping.selectedID = surface.id }
                        if selected {
                            ForEach(0..<4, id: \.self) { corner in
                                Circle().fill(.yellow).overlay(Circle().stroke(.black, lineWidth: 1))
                                    .frame(width: 16, height: 16)
                                    .position(points[corner])
                                    .gesture(DragGesture(minimumDistance: 1)
                                        .onChanged { value in
                                            guard let idx = mapping.surfaces.firstIndex(where: {$0.id == surface.id}) else { return }
                                            if dragOrigin == nil {
                                                mapping.checkpoint()
                                                dragOrigin = mapping.surfaces[idx].corners[corner]
                                            }
                                            guard let start = dragOrigin else { return }
                                            mapping.surfaces[idx].corners[corner] = MappingPoint(
                                                x: start.x + value.translation.width / max(1,w),
                                                y: start.y + value.translation.height / max(1,h)).clamped()
                                        }
                                        .onEnded { _ in dragOrigin = nil })
                            }
                        }
                        Text(surface.name).font(.caption2.bold())
                            .padding(4).background(.black.opacity(0.65))
                            .position(x: points[0].x + 38, y: points[0].y - 12)
                            .allowsHitTesting(false)
                    }
                }
                if mapping.playerActive {
                    PlayerFrameView(mapping: mapping)
                }
                if mapping.guideMode {
                    GuideOverlay(mapping: mapping)
                        .contentShape(Rectangle())
                        .onContinuousHover(coordinateSpace: .local) { phase in
                            switch phase {
                            case .active(let p):
                                mapping.guideCursor = MappingPoint(x: p.x / max(1,w), y: p.y / max(1,h)).clamped()
                            case .ended:
                                mapping.guideCursor = nil
                            }
                        }
                        .gesture(SpatialTapGesture(coordinateSpace: .local).onEnded { tap in
                            mapping.addGuidePoint(MappingPoint(x: tap.location.x / max(1,w), y: tap.location.y / max(1,h)).clamped())
                        })
                }
            }
            .frame(width: w, height: h).clipped()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var inspector: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                switch step {
                case .scan: scanControls
                case .surfaces:
                    surfaceTools
                    shapeControls
                case .effects: lookControls
                case .publish: publishControls
                }
            }.padding(14).frame(maxWidth: .infinity, alignment: .leading)
        }.onDisappear { mapping.audio.stop() }
    }

    private func heading(_ key: String) -> some View {
        Text(L10n.text(key).uppercased()).font(.caption.bold()).tracking(1.4)
    }
    private func wide(_ title: String, _ icon: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(title, systemImage: icon).frame(maxWidth: .infinity) }
    }

    @ViewBuilder private var scanControls: some View {
        Text("LIGHTFORM " + mapping.deviceModel.rawValue).font(.caption.bold()).tracking(1.4)
        Picker(L10n.text("Gerätemodell"), selection: $mapping.deviceModel) {
            ForEach(LightformDevice.allCases) { Text($0.rawValue).tag($0) }
        }.disabled(mapping.deviceUnavailable)
        TextField(L10n.device("LF1-Adresse"), text: $mapping.lf1Address)
        wide(L10n.text("Neuer Scan"), "viewfinder") { mapping.performDeviceAction(.scan) }
            .buttonStyle(.borderedProminent).tint(.blue).disabled(mapping.deviceUnavailable)
        wide(L10n.device("Letzten Scan vom LF1 holen"), "arrow.down.circle") { mapping.performDeviceAction(.fetch) }
            .disabled(mapping.deviceUnavailable)
        wide(L10n.device("LF1-Scanordner öffnen …"), "folder") { mapping.importDeviceScan() }
            .disabled(mapping.scanning)
        Divider()
        heading("Ohne LF1-Kamera")
        wide(mapping.scanning ? L10n.text("Mac-Scan abbrechen") : L10n.text("Mit Mac-Kamera scannen"), "camera") { mapping.toggleScan() }
        wide(L10n.text("Hintergrund importieren …"), "photo") { mapping.importImage() }
    }

    @ViewBuilder private var surfaceTools: some View {
        heading("Werkzeuge")
        wide(L10n.text("Fläche"), "plus.rectangle") { mapping.addSurface() }
        wide(L10n.text("Auswahl"), "wand.and.stars") { selecting = true }
        Toggle(isOn: $mapping.guideMode) { Label(L10n.text("Linien"), systemImage: "scope").frame(maxWidth: .infinity) }
            .toggleStyle(.button)
        wide(L10n.text("Flächen erkennen"), "viewfinder.rectangular") { mapping.detectSurfaces() }
            .disabled(mapping.image == nil)
        Toggle(L10n.text("Perspektivische Vorschau"), isOn: $mapping.showWarp)
        Toggle(L10n.text("Scan als Zeichenhilfe einblenden"), isOn: $mapping.showBackground)
        Toggle(L10n.text("Raster anzeigen"), isOn: $mapping.showGrid)
        if mapping.selectedID != nil {
            DisclosureGroup(L10n.text("Eckpunkte feinjustieren")) {
                ForEach(0..<4, id: \.self) { corner in
                    HStack(spacing: 4) {
                        Text([L10n.text("OL"), L10n.text("OR"), L10n.text("UR"), L10n.text("UL")][corner]).frame(width: 24)
                        Button("←") { mapping.nudgeSelectedCorner(corner, dx: -0.001, dy: 0) }
                        Button("→") { mapping.nudgeSelectedCorner(corner, dx: 0.001, dy: 0) }
                        Button("↑") { mapping.nudgeSelectedCorner(corner, dx: 0, dy: -0.001) }
                        Button("↓") { mapping.nudgeSelectedCorner(corner, dx: 0, dy: 0.001) }
                    }.buttonStyle(.borderless)
                }
            }
        }
    }

    @ViewBuilder private var publishControls: some View {
        heading("Projekt")
        TextField(L10n.text("Projektname"), text: $mapping.title)
        Picker(L10n.text("Ausgabe"), selection: Binding<Int>(
            get: { Int(mapping.exportSize.width) },
            set: { mapping.exportSize = $0 == 1920 ? CGSize(width: 1920, height: 1080) : CGSize(width: 1280, height: 720) }
        )) {
            Text("1280 × 720").tag(1280)
            Text("1920 × 1080").tag(1920)
        }
        Picker(L10n.text("Art der Show"), selection: $mapping.loopShow) {
            Text(L10n.text("Jede Szene einzeln in Schleife")).tag(false)
            Text("AllScenesLoop").tag(true)
        }.pickerStyle(.radioGroup)
        Text(mapping.loopShow ? L10n.text("Alle Szenen nacheinander als ein Video, endlos.")
             : L10n.text("Jede Szene läuft, bis du eine andere wählst."))
            .font(.caption).foregroundStyle(.secondary)
        TextField(L10n.device("LF1-Adresse"), text: $mapping.lf1Address)
        wide(L10n.text("Show veröffentlichen"), "square.and.arrow.up") { mapping.performDeviceAction(.publish) }
            .buttonStyle(.borderedProminent).tint(Color(red: 0, green: 0.52, blue: 0.42))
            .disabled(mapping.deviceUnavailable)
        Divider()
        heading("Wiedergabe auf dem Gerät")
        HStack {
            Button(L10n.text("Play")) { mapping.sendPlaybackCommand("play") }
            Button(L10n.text("Pause")) { mapping.sendPlaybackCommand("pause") }
            Button(L10n.text("Stopp")) { mapping.sendPlaybackCommand("stop") }
        }
        Menu(L10n.text("Szene auf dem Gerät wählen")) {
            ForEach(Array(mapping.scenes.enumerated()), id: \.element.id) { index, scene in
                Button(scene.name) { mapping.sendPlaybackCommand("slide", scene: index) }
            }
        }.disabled(mapping.loopShow)
        Divider()
        heading("Direkt senden")
        wide(L10n.device("Einzelbild an LF1 senden"), "photo") { mapping.uploadToLF1() }
            .disabled(mapping.isUploading || mapping.isLiveStreaming)
        wide(mapping.isLiveStreaming ? L10n.text("Live stoppen") : L10n.text("Live starten (8 fps)"), "dot.radiowaves.left.and.right") {
            if mapping.isLiveStreaming { mapping.stopLiveStreaming() } else { mapping.startLiveStreaming() }
        }.disabled(mapping.isUploading)
        Toggle(L10n.text("gRPC-Sitzung"), isOn: $mapping.experimentalControl)
    }

    // Ein Undo-Schritt je Reglerbewegung, gesichert beim Anfassen.
    private func checkpointOnDrag(_ editing: Bool) {
        if editing { mapping.checkpoint() }
    }

    // Zugriff über die ID: SwiftUI liest Bindings auch noch, nachdem die Fläche gelöscht wurde.
    private var selectedSurface: Binding<MappingSurface>? {
        guard let id = mapping.selectedID,
              let current = mapping.surfaces.first(where: {$0.id == id}) else { return nil }
        return Binding(
            get: { mapping.surfaces.first(where: {$0.id == id}) ?? current },
            set: { value in
                if let i = mapping.surfaces.firstIndex(where: {$0.id == id}) { mapping.surfaces[i] = value }
            })
    }

    @ViewBuilder private var shapeControls: some View {
        if let item = selectedSurface {
            Divider()
            heading("Fläche")
            TextField(L10n.text("Name"), text: item.name)
            Toggle(L10n.text("Fläche sichtbar"), isOn: Binding(get: { item.wrappedValue.isVisible },
                set: { mapping.checkpoint(); item.wrappedValue.isVisible = $0 }))
            if item.wrappedValue.maskPNG != nil {
                Button(L10n.text("Maske bearbeiten")) { editingMask = true }
                    .sheet(isPresented: $editingMask) {
                        SelectionEditor(reference: mapping.image, disparity: mapping.disparityImage, distance: mapping.distanceImage, initialMask: item.wrappedValue.maskPNG) { png in
                            mapping.checkpoint()
                            item.wrappedValue.maskPNG = png
                        }
                    }
            }
            HStack {
                Button(L10n.text("Nach vorn")) { mapping.moveSelected(1) }
                Button(L10n.text("Nach hinten")) { mapping.moveSelected(-1) }
            }
            Button(L10n.text("Fläche duplizieren")) { mapping.duplicateSelected() }
            Text(L10n.text("Vier gelbe Eckpunkte mit der Maus ziehen."))
                .font(.caption).foregroundStyle(.secondary)
            Button(L10n.text("Fläche zurücksetzen")) { mapping.resetSelected() }
            Button(L10n.text("Rückgängig")) { mapping.undo() }
            Button(L10n.text("Fläche löschen"), role: .destructive) { mapping.removeSelected() }
        } else {
            Text(L10n.text("Fläche auswählen, um die Ecken zu bearbeiten."))
                .font(.caption).foregroundStyle(.secondary)
            Button(L10n.text("Rückgängig")) { mapping.undo() }
        }
    }

    @ViewBuilder private var lookControls: some View {
        AudioControls(audio: mapping.audio) { mapping.notice = $0 }
        wide(L10n.text("Bilder und Videos importieren …"), "photo.on.rectangle") { mapping.addMedia() }
        if let item = selectedSurface {
            Divider()
            HStack {
                Text(L10n.text("Deckkraft"))
                Slider(value: item.opacity, in: 0...1, onEditingChanged: checkpointOnDrag)
            }
            Picker(L10n.text("Mischmodus"), selection: Binding(get: { item.wrappedValue.blend ?? "Normal" },
                set: { mapping.checkpoint(); item.wrappedValue.blend = $0 })) {
                ForEach(["Normal","Addieren","Multiplizieren","Negativ multiplizieren"], id: \.self) { Text(L10n.text($0)).tag($0) }
            }
            Text(L10n.text("Effekt")).font(.caption.bold())
            EffectBrowser(selection: item.wrappedValue.effect ?? -1) { value in
                mapping.checkpoint()
                item.wrappedValue.originalSettings = nil
                item.wrappedValue.effect = value < 0 ? nil : value
            }
            if item.wrappedValue.effect != nil {
                Text(L10n.text("Audio-Stärke")).font(.caption)
                Slider(value: Binding(get: { item.wrappedValue.audioStrength ?? 0 },
                    set: { item.wrappedValue.audioStrength = $0 }), in: 0...1, onEditingChanged: checkpointOnDrag)
                Text(L10n.text("Geschwindigkeit")).font(.caption)
                Slider(value: Binding(get: { item.wrappedValue.speed ?? 1 },
                    set: { item.wrappedValue.speed = $0 }), in: 0...4, onEditingChanged: checkpointOnDrag)
                if let def = OriginalDefinition.all.first(where: { $0.id == item.wrappedValue.effect }) {
                    OriginalControls(definition:def,settings:item.originalSettings)
                } else {
                Text(L10n.text("Mustergröße / Frequenz")).font(.caption)
                Slider(value: Binding(get: { item.wrappedValue.scale ?? 1 },
                    set: { item.wrappedValue.scale = $0 }), in: 0.25...4, onEditingChanged: checkpointOnDrag)
                }
            }
            Text(L10n.text("Bildquelle")).font(.caption.bold())
            Picker(L10n.text("Bildquelle"), selection: Binding<String>(
                get: { item.wrappedValue.mediaID?.uuidString ?? (item.wrappedValue.usesScanImage == true ? "scan" : "none") },
                set: { mapping.assignMedia($0) }
            )) {
                Text(L10n.text("Keine Quelle")).tag("none")
                Text(L10n.text("Scanbild projizieren")).tag("scan")
                ForEach(mapping.media) { asset in
                    Text(asset.name).tag(asset.id.uuidString)
                }
            }
            .labelsHidden()
            if mapping.media.contains(where: { $0.kind == .video }) {
                Text(L10n.device("Videos laufen im Projektionsfenster und im LF1-Livestream in Schleife."))
                    .font(.caption2).foregroundStyle(.secondary)
            }
        } else {
            Text(L10n.text("Links eine Fläche auswählen, um Effekte anzuwenden."))
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct DeviceStatusView: View {
    @ObservedObject var device: DeviceModel
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(L10n.device("Lightform LF1 · Diagnose")).font(.title2.bold())
                Spacer()
                Text(L10n.text("Nur lesend")).foregroundStyle(.secondary)
            }
            HStack {
                Text(L10n.device("LF1-IP"))
                TextField(L10n.text("IP-Adresse"), text: $device.address).frame(width: 190)
                Text("Port 50051").foregroundStyle(.secondary)
                Spacer()
                Button(L10n.text("TCP testen")) { device.testTCP() }
                Button(L10n.text("Gerätedaten lesen")) { device.startReadOnly() }.disabled(device.running).buttonStyle(.borderedProminent)
                Button(L10n.text("Stoppen")) { device.stopStream() }.disabled(!device.running)
            }
            GroupBox(L10n.text("Gerät")) {
                VStack(alignment: .leading, spacing: 8) {
                    LabeledContent(L10n.text("Verbindung"), value: device.status)
                    LabeledContent("Firmware", value: device.firmware)
                    LabeledContent(L10n.text("Projekt (erkannt)"), value: device.projectName)
                    LabeledContent(L10n.text("Folie (erkannt)"), value: device.slideName)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(8)
            }
            Text(L10n.text("Empfangene Meldungen")).font(.headline)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(device.messages.enumerated()), id: \.offset) { _, message in
                        Text(message).font(.system(.caption, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled)
                    }
                }.padding(10)
            }.background(.black.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
        }.padding(20)
    }
}


// Offline-Analyse gespeicherter LF1-Netzwerkmitschnitte.
// Führt ausschließlich einen lokalen Python-Prozess aus. Keine Netzwerkbefehle.
struct LF1ProtocolAnalysisView: View {
    @State private var report = L10n.text("Noch keine PCAP-Datei geöffnet.")
    @State private var fileName = "–"
    @State private var busy = false

    private let findings = [
        L10n.text("Bestätigt: LF1 nutzt HTTP/2 und gRPC über TCP-Port 50051."),
        L10n.text("Bestätigt: gRPC-Pfad /metarpc.MetaRPC/Talk."),
        L10n.text("In den Aufzeichnungen sichtbar: PROJECT_PLAY, PROJECT_PAUSE, PROJECT_STOP, PROJECT_NEXT_SLIDE, PROJECT_PREV_SLIDE und PROJECT_SET_SLIDE."),
        L10n.text("Bestätigt durch Creator-Mitschnitt: POST http://LF1:7344/livelight/frame mit image/jpeg und HTTP 200. Dies ist eine Livebild-Schnittstelle, kein bestätigter Projektdatei-Upload."),
        L10n.text("Kurze Client-Nachrichten wurden aufgezeichnet, sind aber noch nicht eindeutig bestimmten Aktionen zugeordnet.")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(L10n.device("LF1-Protokollanalyse")).font(.title2.bold())
                Spacer()
                Text(L10n.device("Offline · keine Befehle an den LF1"))
                    .foregroundStyle(.secondary)
            }
            GroupBox(L10n.text("Gesicherte Erkenntnisse")) {
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(findings, id: \.self) { finding in
                        Text("• " + finding).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }.padding(8)
            }
            HStack {
                Button(L10n.text("PCAP-Datei untersuchen …")) { openCapture() }
                    .disabled(busy)
                    .buttonStyle(.borderedProminent)
                Text(fileName).foregroundStyle(.secondary)
                Spacer()
                if busy { ProgressView().controlSize(.small) }
            }
            Text(L10n.text("Analyseergebnis (nur lokal)")).font(.headline)
            ScrollView {
                Text(report)
                    .font(.system(.caption, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .padding(12)
            }
            .background(.black.opacity(0.10), in: RoundedRectangle(cornerRadius: 8))
            Text(L10n.text("Unterstützt klassische Ethernet-PCAP-Dateien. Bei unvollständigen Mitschnitten können Analysefehler auftreten. Die Analyse beweist keine sichere Bildübertragung."))
                .font(.caption).foregroundStyle(.secondary)
        }.padding(20)
    }

    private func openCapture() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.init(filenameExtension: "pcap")!]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let capture = panel.url else { return }
        fileName = capture.lastPathComponent
        guard let script = Bundle.main.url(forResource: "lf1_analyzer", withExtension: "py") else {
            report = L10n.text("Fehler: lf1_analyzer.py fehlt im App-Paket.")
            return
        }
        busy = true
        report = L10n.format("Analysiere %@ …", fileName)
        let path = capture.path
        let scriptPath = script.path
        Task.detached {
            let p = Process()
            p.executableURL = LF1Tools.pythonURL
            p.arguments = [scriptPath, path]
            let output = Pipe()
            p.standardOutput = output
            p.standardError = output
            let result: String
            do {
                try p.run()
                let data = output.fileHandleForReading.readDataToEndOfFile()
                p.waitUntilExit()
                result = String(data: data, encoding: .utf8) ?? L10n.text("Ausgabe konnte nicht dekodiert werden.")
            } catch {
                result = L10n.format("Analyse fehlgeschlagen: %@", error.localizedDescription)
            }
            await MainActor.run {
                self.report = result.isEmpty ? L10n.text("Keine auswertbaren TCP-Daten gefunden.") : result
                self.busy = false
            }
        }
    }
}

struct ContentView: View {
    var body: some View {
        MappingEditorView().frame(minWidth: 980, minHeight: 650)
            .background(CloseGuard())
    }
}

// Gemeinsame Darstellung für Editor und Vorschaufenster.
private struct GuideOverlay: View {
    @ObservedObject var mapping: MappingModel
    var body: some View {
        Canvas { context, size in
            func view(_ p: MappingPoint) -> CGPoint { CGPoint(x: p.x * size.width, y: p.y * size.height) }
            var lines = Path()
            for line in mapping.guideLines where !line.isEmpty {
                lines.addLines(line.map(view))
                for p in line.map(view) {
                    context.fill(Path(ellipseIn: CGRect(x: p.x - 3, y: p.y - 3, width: 6, height: 6)), with: .color(.white))
                }
            }
            context.stroke(lines, with: .color(.white), lineWidth: 2)
            guard let cursor = mapping.guideCursor else { return }
            let c = view(cursor)
            var cross = Path()
            cross.move(to: CGPoint(x: 0, y: c.y)); cross.addLine(to: CGPoint(x: size.width, y: c.y))
            cross.move(to: CGPoint(x: c.x, y: 0)); cross.addLine(to: CGPoint(x: c.x, y: size.height))
            if let last = mapping.guideLines.last?.last { cross.move(to: view(last)); cross.addLine(to: c) }
            context.stroke(cross, with: .color(.yellow), lineWidth: 1)
        }
    }
}

private struct PlayerFrameView: View {
    @ObservedObject var mapping: MappingModel
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0 / 30)) { _ in
            ZStack {
                Color.black
                if let frame = mapping.playerFrame() {
                    Image(nsImage: frame).resizable().aspectRatio(contentMode: .fit)
                }
            }
        }
    }
}

private struct ProjectionView: View {
    @ObservedObject var mapping: MappingModel
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0 / 30)) { _ in
            ZStack {
                Color.black
                if let frame = mapping.playerActive ? mapping.playerFrame() : mapping.compositeImage() {
                    Image(nsImage: frame).resizable().aspectRatio(contentMode: .fit)
                        .overlay { if mapping.guideMode { GuideOverlay(mapping: mapping) } }
                }
            }
        }
    }
}

private final class MovieTexture {
    private let player: AVPlayer
    private let output: AVPlayerItemVideoOutput
    private var last: NSImage?
    private var observer: NSObjectProtocol?

    init(url: URL) {
        let item = AVPlayerItem(url: url)
        output = AVPlayerItemVideoOutput(pixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ])
        item.add(output)
        player = AVPlayer(playerItem: item)
        player.isMuted = true
        player.actionAtItemEnd = .none
        observer = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime,
            object: item, queue: .main) { [weak self] _ in
                self?.player.seek(to: .zero)
                self?.player.play()
            }
        player.play()
    }

    func frame() -> NSImage? {
        let time = player.currentTime()
        if output.hasNewPixelBuffer(forItemTime: time),
           let buffer = output.copyPixelBuffer(forItemTime: time, itemTimeForDisplay: nil) {
            let input = CIImage(cvPixelBuffer: buffer)
            if let cg = PerspectiveRenderer.context.createCGImage(input, from: input.extent) {
                last = NSImage(cgImage: cg, size: input.extent.size)
            }
        }
        return last
    }

    deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        player.pause()
    }
}

// Alle Effekte in einer durchsuchbaren Liste statt in einem langen Aufklappmenü.
private struct EffectBrowser: View {
    let selection: Int
    let select: (Int) -> Void
    @State private var search = ""
    @State private var group = Group.all

    enum Group: String, CaseIterable {
        case all = "Alle", creator = "Creator", generators = "Generatoren", motifs = "Motive", scan = "Bild & Scan"
    }
    private struct Entry: Identifiable {
        let id: Int
        let name: String
        let group: Group
    }

    private static let entries: [Entry] = {
        var list = [Entry(id: -1, name: L10n.text("Medienquelle"), group: .all)]
        list += OriginalDefinition.all.map { Entry(id: $0.id, name: $0.title, group: .creator) }
        list += (Array(0...9) + Array(16...27)).map { Entry(id: $0, name: SurfaceEffects.names[$0], group: .generators) }
        for motif in 0..<20 {
            list += (0..<4).map { style in
                Entry(id: 36 + motif * 4 + style,
                      name: SurfaceEffects.motifs[motif] + " · " + SurfaceEffects.spaces[style], group: .motifs)
            }
        }
        list += (Array(10...15) + Array(28...35)).map { Entry(id: $0, name: SurfaceEffects.names[$0], group: .scan) }
        return list
    }()

    // Die Suche gilt für alle Gruppen.
    private var visible: [Entry] {
        Self.entries.filter { entry in
            search.isEmpty ? group == .all || entry.group == group
                           : entry.name.localizedCaseInsensitiveContains(search)
        }
    }
    private var groups: [Group] {
        Group.allCases.filter { $0 != .creator || !OriginalDefinition.all.isEmpty }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            TextField(L10n.text("Effekt suchen"), text: $search).textFieldStyle(.roundedBorder)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 80), spacing: 4)], spacing: 4) {
                ForEach(groups, id: \.self) { item in
                    Button { group = item; search = "" } label: {
                        Text(L10n.text(item.rawValue)).font(.caption).lineLimit(1)
                            .frame(maxWidth: .infinity).padding(.vertical, 4)
                            .background(group == item ? Color.accentColor : Color.gray.opacity(0.2),
                                        in: RoundedRectangle(cornerRadius: 5))
                    }.buttonStyle(.plain)
                }
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(visible) { entry in
                        Button { select(entry.id) } label: {
                            Text(entry.name).lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 6).padding(.vertical, 4)
                                .background(entry.id == selection ? Color.accentColor.opacity(0.35) : Color.clear)
                                .contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                    if visible.isEmpty {
                        Text(L10n.text("Keine Treffer")).font(.caption).foregroundStyle(.secondary).padding(6)
                    }
                }
            }
            .frame(height: 260)
            .background(Color.black.opacity(0.2), in: RoundedRectangle(cornerRadius: 6))
        }
    }
}

private final class SurfaceEffects {
    let queue: MTLCommandQueue
    let pipeline: MTLComputePipelineState
    let texture: MTLTexture
    let context: CIContext
    let start = ProcessInfo.processInfo.systemUptime

    init?() {
        guard let device = MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue(),
              let function = device.makeDefaultLibrary()?.makeFunction(name: "surfaceEffect"),
              let pipeline = try? device.makeComputePipelineState(function: function) else { return nil }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm,
            width: 640, height: 360, mipmapped: false)
        descriptor.usage = [.shaderWrite, .shaderRead]
        guard let texture = device.makeTexture(descriptor: descriptor) else { return nil }
        self.texture = texture
        self.queue = queue
        self.pipeline = pipeline
        self.context = CIContext(mtlDevice: device)
    }

    static let motifs = [L10n.text("Seidenbruch"),L10n.text("Blitzadern"),L10n.text("Glaslamellen"),L10n.text("Seeanemonen"),L10n.text("Glühschwarm"),L10n.text("Höhenlinien"),L10n.text("Drahtfiguren"),L10n.text("Diamantfalten"),L10n.text("Biomembran"),L10n.text("Lichtschalter"),L10n.text("Interferenznetz"),L10n.text("Rauchfäden"),L10n.text("Finsternis"),L10n.text("Kristalltreppe"),L10n.text("Magnetpole"),L10n.text("Flügeladern"),L10n.text("Prismenregen"),L10n.text("Lichtzopf"),L10n.text("Gezeitenwirbel"),L10n.text("Nachtlaternen")]
    static let spaces = [L10n.text("Freifeld"),L10n.text("Strudel"),L10n.text("Polartunnel"),L10n.text("Spiegelkabinett")]
    static let names = [L10n.text("Farbstreifen"),L10n.text("Ringe"),L10n.text("Wellen"),L10n.text("Spirale"),L10n.text("Schachbrett"),L10n.text("Plasma"),L10n.text("Kaleidoskop"),L10n.text("Funkeln"),L10n.text("Lichtbahnen"),L10n.text("Regen"),L10n.text("Scan-Kanten"),L10n.text("Scan-Isolinien"),L10n.text("Scan-Farben"),L10n.text("Streiflicht (Normalenkarte)"),L10n.text("LF1-Disparitätswellen"),L10n.text("LF1-Maskendistanz"),L10n.text("Wasserlicht"),L10n.text("Kristallzellen"),L10n.text("Windrad"),L10n.text("Orbitalperlen"),L10n.text("Lichtfenster"),L10n.text("Doppelwellen"),L10n.text("Radar"),L10n.text("Sterntunnel"),L10n.text("Lichtgewebe"),L10n.text("Polarlicht"),L10n.text("Pulszellen"),L10n.text("Schraffur"),L10n.text("Neonkonturen"),L10n.text("Helligkeitswanderung"),L10n.text("Rasterdruck"),L10n.text("Reliefglut"),L10n.text("Tiefenschnitt"),L10n.text("Tiefenterrassen"),L10n.text("Kanten-Echo"),L10n.text("Konturenthüllung")]
    private weak var cachedReference: NSImage?
    private var scanTexture: MTLTexture?
    private lazy var blank: MTLTexture? = {
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: 1, height: 1, mipmapped: false)
        desc.storageMode = .shared
        let texture = queue.device.makeTexture(descriptor: desc)
        var zero: UInt32 = 0
        texture?.replace(region: MTLRegionMake2D(0,0,1,1), mipmapLevel: 0, withBytes: &zero, bytesPerRow: 4)
        return texture
    }()

    func frame(_ index: Int, speed: Double, scale: Double, modulation: Double, reference: NSImage?) -> NSImage? {
        if cachedReference !== reference || reference == nil {
            cachedReference = reference
            scanTexture = nil
            if let cg = reference?.cgImage(forProposedRect: nil, context: nil, hints: nil) {
                scanTexture = try? MTKTextureLoader(device: queue.device).newTexture(cgImage: cg, options: [.SRGB: false])
            }
        }
        guard let scan = scanTexture ?? blank else { return nil }
        guard let command = queue.makeCommandBuffer(),
              let encoder = command.makeComputeCommandEncoder() else { return nil }
        var params = SIMD4<Float>(Float((ProcessInfo.processInfo.systemUptime - start) * speed), Float(index), Float(scale), Float(modulation))
        encoder.setComputePipelineState(pipeline)
        encoder.setTexture(texture, index: 0)
        encoder.setTexture(scan, index: 1)
        encoder.setBytes(&params, length: MemoryLayout.size(ofValue: params), index: 0)
        encoder.dispatchThreadgroups(MTLSize(width: 80, height: 45, depth: 1),
                                     threadsPerThreadgroup: MTLSize(width: 8, height: 8, depth: 1))
        encoder.endEncoding()
        command.commit()
        command.waitUntilCompleted()
        guard command.status == .completed, let input = CIImage(mtlTexture: texture, options: nil),
              let cg = context.createCGImage(input, from: input.extent) else { return nil }
        return NSImage(cgImage: cg, size: input.extent.size)
    }
}


private struct SceneStrip: View {
    @ObservedObject var mapping: MappingModel
    @State private var confirmDelete = false
    private func clock(_ seconds: Double) -> String {
        String(format: "%d:%02d", Int(seconds) / 60, Int(seconds) % 60)
    }
    var body: some View {
        VStack(alignment:.leading,spacing:8) {
            HStack(spacing: 8) {
                Button { mapping.skipScene(-1) } label: { Image(systemName: "backward.end.fill") }
                Button { mapping.togglePlayer() } label: { Image(systemName: mapping.playing ? "pause.fill" : "play.fill").frame(width: 18) }
                Button { mapping.skipScene(1) } label: { Image(systemName: "forward.end.fill") }
                Button { mapping.stopPlayer() } label: { Image(systemName: "stop.fill") }.disabled(!mapping.playerActive)
                Slider(value: Binding(get: { min(mapping.playerTime, mapping.playerDuration) },
                                      set: { mapping.seekPlayer($0) }), in: 0...max(1, mapping.playerDuration))
                Text(clock(mapping.playerTime) + " / " + clock(mapping.playerDuration)).font(.caption.monospacedDigit())
                if mapping.playerActive { Text(mapping.playerSceneName).font(.caption).lineLimit(1) }
            }
            HStack {
                Text(L10n.text("SZENEN")).font(.caption.bold()).tracking(1.4)
                Spacer()
                Menu {
                    Button(L10n.text("Leere Szene")) { mapping.addScene(copy:false) }
                    Button(L10n.text("Aktuelle Szene duplizieren")) { mapping.addScene(copy:true) }
                    Divider()
                    Button(L10n.text("Nach links")) { mapping.shiftScene(-1) }.disabled(mapping.activeIndex==0)
                    Button(L10n.text("Nach rechts")) { mapping.shiftScene(1) }.disabled(mapping.activeIndex+1==mapping.scenes.count)
                    Button(L10n.text("Szene löschen"),role:.destructive) { confirmDelete=true }.disabled(mapping.scenes.count<2)
                } label: { Label(L10n.text("Szenen"),systemImage:"plus.rectangle.on.rectangle") }.fixedSize()
            }
            ScrollView(.horizontal) {
                HStack {
                    ForEach(mapping.scenes) { scene in
                        let i = mapping.scenes.firstIndex(where:{ $0.id == scene.id }) ?? 0
                        Button { mapping.stopPlayer(); mapping.selectScene(i) } label: {
                            HStack {
                                Image(systemName: "film").foregroundStyle(i == mapping.activeIndex ? Color.mint : Color.secondary)
                                Text(scene.name).fontWeight(.semibold).lineLimit(1)
                                Text("\(i==mapping.activeIndex ? mapping.movieSeconds:scene.seconds)s ×\(scene.repetitions)").font(.caption)
                            }.padding(.horizontal,10).padding(.vertical,6)
                                .background(i==mapping.activeIndex ? Color.teal.opacity(0.32):Color.secondary.opacity(0.09),in:RoundedRectangle(cornerRadius:7))
                        }.buttonStyle(.plain)
                    }
                }
            }
            HStack {
                TextField(L10n.text("Szenenname"),text:Binding(
                    get: { mapping.scenes[mapping.activeIndex].name },
                    set: { mapping.scenes[mapping.activeIndex].name = $0 })).frame(minWidth: 70, maxWidth: 165)
                let seconds = mapping.movieSeconds
                let repetitions = mapping.scenes[mapping.activeIndex].repetitions
                Stepper(L10n.format(seconds == 1 ? "%@ Sekunde" : "%@ Sekunden", String(seconds)),
                        value: $mapping.movieSeconds, in: 1...300)
                Stepper(L10n.format(repetitions == 1 ? "%@ Durchlauf" : "%@ Durchläufe", String(repetitions)),
                        value: Binding(get: { mapping.scenes[mapping.activeIndex].repetitions },
                                       set: { mapping.scenes[mapping.activeIndex].repetitions = $0 }), in: 1...32)
                Spacer()
            }.controlSize(.small)
        }.padding(12).background(Color(white: 0.105))
        .disabled(mapping.deviceUnavailable)
        .alert(L10n.text("Ausgewählte Szene löschen?"),isPresented:$confirmDelete) {
            Button(L10n.text("Abbrechen"),role:.cancel) {}
            Button(L10n.text("Löschen"),role:.destructive) { mapping.removeScene() }
        }
    }
}
