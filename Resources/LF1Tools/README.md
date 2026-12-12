# LF1 scannen und Shows veröffentlichen

**Deutsch** · [English](README.en.md)

[Zurück zu Resources](../README.md) · [Swift-Aufruf](../../Source/LF1Workflow.swift)

## Scan

[scan.py](scan.py) startet mit `scannen` einen neuen Musterlauf über gRPC auf Port 50051. Mit `abrufen` lädt es den letzten Scan direkt über HTTP auf Port 7345. Der Helfer prüft Größe und Dateisignaturen und verschiebt das Ergebnis erst nach dem vollständigen Download in den Zielordner.

| Dateien | Bedeutung |
| --- | --- |
| `projector.jpg`, `projector1.jpg`, `camera.jpg` | Projektoransichten und Kamerabild. Im Editor dient `projector.jpg` als Zeichenhilfe. |
| `disparity.png`, `invDisparity.png` | Relative Tiefeninformation für Auswahl und Effekte |
| `mask.png`, `invMaskDistance.png` | Gerätemaske und Distanzinformation für die Kantenbearbeitung |

`lfc-abrufen` lädt die gleichen sieben Dateien versuchsweise mit HTTP GET (ohne Weiterleitungen) in einen Ordner `LFC-Scan-…`. Der Befehl startet keinen Scan und ändert keine Show. [Hardware-Testanleitung](../../docs/HARDWARE.md)

## Veröffentlichung

[publisher.py](publisher.py) verwendet FFmpeg und ffprobe. `pack` verpackt ein Video. `sequence` verarbeitet die Szenen, Wiederholungen und den Schleifenmodus. `send` prüft das Archiv und überträgt es an Port 7346. Nach der Bestätigung sendet der Kommandozeilenaufruf einen OSC-Play-Befehl an UDP-Port 8000.

[vorlage.json](vorlage.json) enthält die Grundstruktur des Manifests. [maske.png](maske.png) ist eine schwarze Full-HD-Graustufendatei für das Feld `audioReactiveMask`. Die räumlichen Flächenmasken sind zu diesem Zeitpunkt bereits in die Videobilder eingerechnet.

Zum Entwickeln ohne Gerät den [lokalen Pakettest](../../Tests/README.md) verwenden. Die JPEG-Liveausgabe läuft separat über Port 7344.
