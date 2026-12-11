import Foundation

/// Uses the app language chosen by macOS. German keys are also the fallback
/// strings, so an incomplete localization never exposes identifiers in the UI.
enum L10n {
    static func text(_ key: String) -> String {
        Bundle.main.localizedString(forKey: key, value: key, table: nil)
    }

    /// Translate the whole sentence before substituting dynamic values.
    static func format(_ key: String, _ values: String...) -> String {
        String(format: text(key), arguments: values.map { $0 as CVarArg })
    }
}

extension L10n {
    /// Localize known helper diagnostics for display only, after the caller
    /// has received the original text. Never translate device payloads or
    /// the machine-readable strings used to parse the gRPC stream.
    static func helperDiagnostic(_ output: String) -> String {
        output.components(separatedBy: "\n").map { line in
            let exact = text(line)
            if exact != line { return exact }
            let messagePrefix = "Nachricht "
            if line.hasPrefix(messagePrefix) {
                let parts = line.components(separatedBy: " | ")
                let header = parts[0]
                let tail = parts.dropFirst().isEmpty ? "" : " | " + parts.dropFirst().joined(separator: " | ")
                let counts = String(header.dropFirst(messagePrefix.count))
                    .replacingOccurrences(of: "komprimiert (", with: text("komprimiert ("))
                    .replacingOccurrences(of: " Bytes", with: text(" Bytes"))
                return text(messagePrefix) + counts + tail
            }
            for prefix in ["FEHLER: ", "gRPC verbunden: ", "gRPC-Trailer: ",
                           "Vorgang beendet: Unerwartete Bilddaten: ", "Unerwartete Bilddaten: ",
                           "LF1 hat den Upload nicht bestätigt (HTTP "] {
                if line.hasPrefix(prefix) {
                    let suffix = String(line.dropFirst(prefix.count))
                    return text(prefix) + text(suffix)
                }
            }
            return line
        }.joined(separator: "\n")
    }
}
