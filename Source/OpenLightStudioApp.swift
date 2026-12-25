import SwiftUI

@main
struct OpenLightStudioApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("Open Lightform", id: "main") {
            ContentView()
        }
        .defaultSize(width: 1240, height: 860)
        .commands {
            CommandGroup(replacing: .undoRedo) {
                Button(L10n.text("Widerrufen")) { edit(redo: false) }
                    .keyboardShortcut("z", modifiers: .command)
                Button(L10n.text("Wiederholen")) { edit(redo: true) }
                    .keyboardShortcut("z", modifiers: [.command, .shift])
            }
            CommandGroup(replacing: .saveItem) {
                Button(L10n.text("Projekt öffnen …")) { MappingModel.current?.loadProject() }
                    .keyboardShortcut("o", modifiers: .command)
                Button(L10n.text("Projekt speichern …")) { MappingModel.current?.saveProject() }
                    .keyboardShortcut("s", modifiers: .command)
            }
        }
    }

    // In Textfeldern gilt das Widerrufen des Texts, sonst das der Flächen.
    @MainActor
    private func edit(redo: Bool) {
        if let text = NSApp.keyWindow?.firstResponder as? NSTextView {
            if redo { text.undoManager?.redo() } else { text.undoManager?.undo() }
        } else if NSApp.keyWindow?.sheetParent == nil {
            if redo { MappingModel.current?.redo() } else { MappingModel.current?.undo() }
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        MappingModel.current?.confirmDiscard() == false ? .terminateCancel : .terminateNow
    }
}

// Der Schliessen-Knopf (auch ⌘W) beendet die App. So bleibt das Fenster bei "Abbrechen" offen.
struct CloseGuard: NSViewRepresentable {
    final class GuardView: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            let button = window?.standardWindowButton(.closeButton)
            button?.target = NSApp
            button?.action = #selector(NSApplication.terminate(_:))
        }
    }
    func makeNSView(context: Context) -> GuardView { GuardView() }
    func updateNSView(_ view: GuardView, context: Context) {}
}
