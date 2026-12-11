# Open Lightform auf GitHub veröffentlichen

**Deutsch** · [English](GITHUB.en.md)

## Repository einrichten

1. Die ZIP entpacken und den Ordner `open-lightform` öffnen. Die Datei `README.md` und der Ordner `Source` liegen hier direkt nebeneinander.
2. Auf GitHub ein leeres Repository namens `open-lightform` erstellen. README, MIT-Lizenz und .gitignore sind bereits enthalten. Die entsprechenden Optionen bei der Erstellung leer lassen.
3. Im Finder **⌘ ⇧ .** drücken, damit auch `.github` und `.gitignore` sichtbar sind. Falls der Finder eine lokale `.DS_Store` anzeigt, diese auslassen.
4. Im leeren Repository **uploading an existing file** wählen. Bei einem bestehenden Repository **Add file → Upload files** verwenden. Den gesamten Inhalt des entpackten Ordners mit seiner Unterordnerstruktur in die Uploadfläche ziehen.
5. Die Dateiliste kontrollieren. `LICENSE` und `README.md` gehören direkt ins Hauptverzeichnis. Der Workflow muss unter `.github/workflows/mac-app.yml` liegen. Den verlinkten Chat vor der Veröffentlichung auf persönliche Angaben prüfen.
6. Als Commit-Nachricht eignet sich „Open Lightform 2.7 mit Metal-Effekten und lokalem Creator-Import“. Über **Commit changes** speichern. Auf der Startseite sollte die Projektbeschreibung unter der Dateiliste erscheinen.

Alternativ das leere Repository mit GitHub Desktop klonen. Die Dateien inklusive der beiden versteckten Einträge in den Klon kopieren, Änderungen prüfen, committen und **Push origin** wählen. Dieser Weg erhält die gesetzten Ausführungsrechte der Skripte. Nach einem Browser-Upload lassen sich beide Skripte im Projektordner auch mit Bash öffnen.

## Kurzbeschreibung für das Feld About

Open Lightform ist ein unabhängiger macOS-Editor für Projection Mapping mit dem Lightform LF1. SwiftUI, Metal, 116 Effekte und Varianten, Masken, Szenenfolgen und optionaler lokaler Import eigener Creator-Pakete.

**Topics:** `projection-mapping`, `lightform`, `lf1`, `macos`, `swiftui`, `metal`, `video-mapping`

## App für ein Release

Der Upload auf `main` oder `master` löst bei aktivierten GitHub Actions den [Mac-Build](../.github/workflows/README.md) aus. Öffne **Actions → Mac-App bauen**, wähle den erfolgreichen Lauf und lade unter **Artifacts** die Datei **Open-Lightform-Mac.zip** herunter. Bei einem anderen Branch starte den Workflow manuell, sobald er im Standardbranch liegt.

Teste die App nach dem Entpacken auf einem Mac. Für einen öffentlichen Download mit bestätigter Entwickleridentität sind Developer-ID-Signierung und Apple-Notarisierung gesondert vorzubereiten. Erstelle anschließend unter **Releases → Draft a new release** einen Release mit passendem Tag, hänge das geprüfte App-ZIP an und beschreibe die getesteten Macs, den Signierungsstatus und die externen Gerätewerkzeuge. Nach deiner Freigabe finden Nutzer die App bei den Release-Dateien.

[GitHub-Upload](https://docs.github.com/en/repositories/working-with-files/managing-files/adding-a-file-to-a-repository) · [Releases](https://docs.github.com/en/repositories/releasing-projects-on-github/managing-releases-in-a-repository) · [Apple Developer ID](https://developer.apple.com/developer-id/) · [Projektübersicht](../README.md)
