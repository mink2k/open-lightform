# Mac-App bauen

Der [Workflow](mac-app.yml) startet bei einem Push auf `main` oder `master`. Manuell funktioniert es über **Actions → Mac-App bauen → Run workflow**, sobald die Workflow-Datei im Standardbranch liegt und Actions im Repository aktiviert ist.

Der GitHub-Mac prüft den Metal-Compiler, führt den C-Geometrietest aus und startet [Mac-App-bauen.command](../../Mac-App-bauen.command). Das Skript fordert beide Prozessorarchitekturen an. Vor dem Verpacken prüft der Workflow die ausführbare Datei auf arm64 und x86_64, die lokale Signatur und die LF1-Ressourcen.

Nach einem erfolgreichen Lauf steht unter **Artifacts** die Datei **Open-Lightform-Mac.zip** bereit. Entpacken, **Open Lightform.app** nach **Programme** ziehen und die [Tests](../../Tests/README.md) auf einem Mac durchführen. Für die Freigabe siehe [Release-Anleitung](../../docs/GITHUB.md).

Der Build ist ad hoc signiert. Gatekeeper kann die heruntergeladene App blockieren. Eine Developer-ID-Signatur und eine Apple-Notarisierung sind im automatischen Build nicht enthalten. Bei einem Fehler zeigt der erste rote Schritt das zugehörige Protokoll.
