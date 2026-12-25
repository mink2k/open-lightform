<p align="center"><img src="docs/logo.png" alt="Open Lightform Logo" width="180"></p>

# Open Lightform

**Deutsch** · [English](README.en.md)

![Editor mit Flächen, Effekten und Szenen](docs/screenshot.png)

Ein unabhängiger macOS-Editor für Projection Mapping mit dem Lightform LF1. Mit dem LF1 den Raum scannen, auf dem Scan Flächen maskieren und eine animierte Szenenfolge für die Wiedergabe auf dem Gerät veröffentlichen. 

Zu dem Umstand das die original Software nicht weiter entwickelt wird, kommt hinzu das sich mit der fortlaufenden Entwicklung der Grafikengine wieder viel getan hat. Deswegen ist diese Version auf die Apple silicon (M-Prozessoren) und Apples Grafikengine Metal optimiert. Ihr werdet die Unterschiede merken. Der openSource Lightform Creator rendert die Videos deutlich schneller.

Beim Veröffentlichen gibt es zwei Varianten: jede Szene einzeln in Schleife und anwählbar, oder alle Szenen als ein Video in Schleife (`AllScenesLoop`).

Wenn ihr dies für ein anderes Lightform Gerät nutzen möchtet, schaut euch meinen Workflow bei GPT an. Über diesen und in Verbindung mit Wireshark ist es total einfach die Verbindung mit anderen LF Geräten herzustellen.

**Version 2.7 · macOS 14+ · SwiftUI und Metal · Lightform LF1**

[Installation](#auf-dem-mac-bauen) · [Creator-Import](Tools/README.md) · [MIT-Lizenz](LICENSE) · [Effektkatalog](docs/EFFEKTE.md) · [Entwicklungsplan](docs/ROADMAP.md) · [Mitmachen](CONTRIBUTING.md) · [Herkunft und Copyright](NOTICE.md)

## Fertige Mac-App installieren

Wenn unter **Releases** ein Download namens **Open-Lightform-Mac.zip** verfügbar ist, entpacke ihn und ziehe **Open Lightform.app** in den Ordner **Programme**. Zum Starten der fertigen App und für die eingebauten Effekte genügt ein Metal-fähiger Mac ab macOS 14. Xcode ist dafür entbehrlich.

Open Lightform folgt der bevorzugten macOS-App-Sprache. Eigene Namen in bestehenden Projekten bleiben unverändert.

Für die Gerätefunktionen gelten die [zusätzlichen Voraussetzungen](#gerätefunktionen). Xcode mit Metal-Compiler ist für den lokalen Build und für den [optionalen Import von Creator-Effekten](Tools/README.md) erforderlich. Wer die App nur nutzen möchte, kann den Abschnitt zum lokalen Build überspringen.

## Mit dem Fadenkreuz nachzeichnen

**Vorschau** öffnen, das Fenster auf den Projektor ziehen und oben **Linien** einschalten. Klicks in der Arbeitsfläche setzen Punkte. Eingabetaste: neue Linie, Rücktaste: Punkt zurück, Esc: beenden. **Als Fläche** macht aus dem letzten Linienzug ab drei Punkten eine Maske. Hilfslinien werden nicht gespeichert und erscheinen nicht in Exporten oder veröffentlichten Shows.

## Ablauf und Show-Player

Oben führen vier Schritte durch das Projekt: **Scannen**, **Flächen**, **Effekte**, **Veröffentlichen**. Unten spielt der Player alle Szenen mit Dauer und Durchläufen in der Arbeitsfläche und im Vorschaufenster ab. Er zeigt die Vorschau auf dem Mac und liest nichts vom Gerät. **Play**, **Pause**, **Stopp** und die Szenenwahl unter Veröffentlichen steuern den LF1 über dieselben Nachrichten wie Lightform Creator (gRPC, Port 50051).

## Andere Lightform-Geräte

Rechts unter **Gerätemodell** lassen sich LF2, LF2+ und LFC wählen. Die App spricht sie über dieselben Schnittstellen wie den LF1 an. Das ist eine Annahme und noch nicht am Gerät getestet. [probe_device.py](Tools/probe_device.py) prüft nur lesend, was ein Gerät anbietet. LF2 und LF2+ vorher auf Firmware 2.4.1 aktualisieren.

## Die erste Fläche anlegen

1. Die App öffnen und über **Fläche** ein Rechteck anlegen.
2. In der rechten Seitenleiste **Effekt → Generatoren → Farbstreifen** wählen. Die gelben Eckpunkte passen das Rechteck an die Projektionsfläche an.
3. Unter **Vorschau** das Ergebnis im eigenen Fenster betrachten. Dieser Einstieg funktioniert ohne LF1.
4. Für eine echte Szene die LF1-Adresse eintragen und **Neuer Scan** wählen. Mit **Auswahl** eine Maske auf dem Scan zeichnen. Zum gezielten Testen die erste Rechteckfläche ausblenden.
5. Das Projekt über **Datei** speichern. Erst **Show veröffentlichen** rendert die Szenen für die eigenständige Wiedergabe und kann die Show auf dem Gerät ersetzen.

## Wegweiser zum Code

| Ordner | Was liegt dort? |
| --- | --- |
| [Source](Source/README.md) | SwiftUI, Szenenmodell, Masken, Kamera, Metal und Video |
| [Resources](Resources/README.md) | App-Metadaten, Diagnose und Live-Steuerung |
| [Resources/LF1Tools](Resources/LF1Tools/README.md) | Scanabruf, Paketformat und Übertragung zum LF1 |
| [OpenLightStudio.xcodeproj](OpenLightStudio.xcodeproj/README.md) | Build-Ziel, Projektverweise und enthaltene Ressourcen |
| [Tools](Tools/README.md) | Lokaler Import eigener Creator-Effektpakete |
| [Tests](Tests/README.md) | Geometrie, GPU-Test und manuelle Prüffälle |
| [.github](.github/README.md) und [workflows](.github/workflows/README.md) | GitHub Actions und Download-Artefakt |
| [docs](docs/README.md) | Effekt-IDs, Bildquellen und konkrete Aufgaben für Beiträge |

Im Hauptordner baut [Mac-App-bauen.command](Mac-App-bauen.command) die App. [.gitignore](.gitignore) hält unter anderem lokale Builds, Netzwerkmitschnitte und Originaleffekte aus neuen Commits heraus.

## Gegenüber Lightform Creator

Der vertraute Ablauf aus Scan, Flächenauswahl und Effektgestaltung stammt aus Lightform Creator. Open Lightform implementiert diesen Ablauf für den LF1 mit einer eigenen macOS-Anwendung. Das Projekt steht in keiner Verbindung zum Hersteller. [Lightform Creator im Überblick](https://lightform.com/creator)

| Bereich | Umsetzung in Open Lightform |
| --- | --- |
| Oberfläche | Ein deutsch- und englischsprachiger SwiftUI-Editor mit Ebenen links, Projektionsfläche in der Mitte, Inspektor rechts und Szenenleiste unten. |
| Bildausgabe | Die Effekte laufen auf dem Mac mit Metal. Core Image setzt perspektivisch verzerrte Ebenen, Masken und Mischmodi zu einem Projektorbild mit schwarzem Hintergrund zusammen. |
| Effekte | Die öffentliche Ausgabe enthält 36 eigene Effekte und 80 Varianten aus 20 weiteren Motiven in vier Darstellungsarten. Einige Effekte benötigen Scanbilder oder Geometriekarten. |
| Masken | Zauberstab, Pinsel, Lasso und Polygon bearbeiten Full-HD-Masken. Der Auswahleditor lässt sich für Details bis auf 800 % vergrößern. |
| Szenen und Show | Dauer und Wiederholungen gelten pro Szene. Der Mac rendert die Szenen als Video, verpackt sie und sendet sie an den LF1. Die veröffentlichte Show kann das Gerät eigenständig abspielen. |
| Projektdateien | Das eigene JSON-Format speichert Szenen, Masken und Scanbilder. Videos werden über lokale Dateipfade referenziert. Einen Import von Creator-Projekten im Format .lit gibt es in Version 2.7 nicht. |

Das Projekt konzentriert sich auf den LF1. Der Abruf des Gerätescans liefert unter anderem das Projektorbild und eine Disparitätskarte. Die Disparitätskarte enthält relative Tiefenwerte. Der experimentelle Live-Modus ist vom Veröffentlichen einer Show getrennt. Eine vollständige Funktions- oder Bildgleichheit mit Creator ist nicht bestätigt.

## Auf dem Mac bauen

Beim **macOS-Build** übersetzt Xcode den Swift- und Metal-Code und bündelt ihn mit den Bildern und Hilfsprogrammen zu einer startfähigen Mac-App. Wer die fertige App bereits hat, kann sie direkt im Finder öffnen.

Voraussetzungen sind macOS 14 oder neuer, ein Metal-fähiger Mac und vollständiges Xcode mit macOS-SDK und Metal-Compiler. Im Projektordner ausführen:

```sh
bash Mac-App-bauen.command
```

Danach liegt die reguläre Anwendung unter `dist/Open Lightform.app`. Im Finder nach Programme ziehen oder direkt öffnen. Alternativ in Xcode `OpenLightStudio.xcodeproj` öffnen und das Ziel `OpenLightStudio` starten. Der lokale Build ist ad hoc signiert.

## Eigene Creator-Effekte importieren

Mit [Creator-Effekte importieren.command](Creator-Effekte%20importieren.command) lassen sich die vier unterstützten Built-In-ZIPs lokal für Metal aufbereiten. Die mit diesem Stand gebaute App lädt den Katalog beim nächsten Start. Der Import ist optional. Bei der Prüfung der vier Pakete wurden 77 Effekte und 89 Presets erkannt. Die vollständige Umwandlung und Wiedergabe auf dem Mac ist noch zu prüfen.

[Schritt für Schritt zum Import](Tools/README.md) · [Rechte und Herkunft](NOTICE.md)

## Gerätefunktionen

Mac und LF1 mit demselben Netzwerk verbinden und die IP-Adresse des eigenen Geräts im Inspektor eintragen. Für den lokalen Editor ist keine Verbindung zum LF1 erforderlich.

- Der Gerätezugriff verwendet Python 3. Für „Neuer Scan“ benötigt der verwendete Interpreter das Paket `grpcio`. Der Scan-Helfer erkennt eine bestehende Umgebung unter `~/Library/Application Support/OpenLight/Scan-venv`.
- „Show veröffentlichen“ benötigt `ffmpeg` und `ffprobe` auf dem Mac. Die App berücksichtigt die üblichen Homebrew-Pfade. Eine Veröffentlichung kann die bisherige Show auf dem Gerät ersetzen.
- Die optionalen Diagnose- und Live-Helfer erwarten in Version 2.7 Python unter `/opt/homebrew/bin/python3`. Die HTTP/2-Helfer verwenden das Modul `h2`.

## Prüfstand der Version 2.7

| Prüfung | Ergebnis |
| --- | --- |
| Geometrie und lokales Verpacken einer Testshow | Erfolgreich geprüft |
| Creator-Import mit vier Built-In-Paketen | Katalog, benötigte Texturen und SPIR-V-Kompilierung geprüft |
| Vollständiger macOS-Build, Metal-Import und LF1-Test dieses Paketstands | Noch offen |

[Tests selbst ausführen](Tests/README.md) · [Repository auf GitHub einrichten](docs/GITHUB.md)

## Tests und Download-Build

`bash Tests/check-macos.sh` baut die App und prüft die 116 Shader-Einträge auf einem Mac mit Metal-Gerät. Bei einem Push auf `main` oder `master` erstellt [GitHub Actions](.github/workflows/README.md) automatisch einen Build für Apple Silicon und Intel. Das App-ZIP steht bei erfolgreichem Abschluss im Workflow bereit. Bei Änderungen an App, Werkzeugen oder Build-Dateien in einem Pull Request aus demselben Repository läuft ebenfalls ein Test-Build. Für die öffentliche Freigabe ist ein eigener Release-Schritt vorgesehen.

## Wie Open Lightform entstanden ist

Open Lightform entstand in Zusammenarbeit mit **ChatGPT und Codex von OpenAI**. Die Projektleitung gab den Funktionsumfang vor und testete die Projektion mit einem LF1 und einem Epson EH-TW650. ChatGPT und Codex halfen beim Schreiben und Überarbeiten des Codes, bei der Analyse der Gerätekommunikation und bei der Dokumentation. Fotos und exportierte Testbilder halfen dabei, die Ausgabe des Editors mit der Projektion an der Wand zu vergleichen.

[Entwicklungsgeschichte und Tests](docs/ENTSTEHUNG.md) · [Geteilter Chat zum Projektstart](https://chatgpt.com/share/6aff8e17-a578-83eb-85ca-71131a507516)

## Lizenz

Copyright © 2026 Open Lightform contributors. Du darfst den veröffentlichten Projektcode und die eigenen Effekte kostenlos nutzen, verändern, weiterentwickeln und weitergeben, auch kommerziell. Bei Kopien oder wesentlichen Teilen der Software müssen der Copyright- und der Lizenzhinweis enthalten bleiben. Den vollständigen Text findest du in [LICENSE](LICENSE).

## Herkunft und Copyright

Für die private Entwicklung von Open Lightform wurden **77 Originaleffekte aus Lightform Creator** verwendet und für die Metal-Wiedergabe aufbereitet. **Originaleffekte © Lightform, Inc. und jeweilige Rechteinhaber.** Die öffentliche Fassung enthält die 116 projektinternen Effekte und Varianten. Herkunft, Unterschiede beim Öffnen privater Projekte und der Lizenzstatus stehen in [NOTICE.md](NOTICE.md).
