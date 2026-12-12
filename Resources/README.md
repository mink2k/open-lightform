# Laufzeitressourcen

**Deutsch** · [English](README.en.md)

[Projektübersicht](../README.md) · [Scan und Veröffentlichung](LF1Tools/README.md)

| Datei | Verwendung |
| --- | --- |
| [Info.plist](Info.plist) | Anzeigename, Version, Bundle-Einstellungen und Texte für Kamera, Mikrofon und lokales Netzwerk |
| [lf1_reader.py](lf1_reader.py) | Öffnet den Diagnosestrom des LF1 und zeigt auslesbare Geräteinformationen an. Benötigt Python mit h2. |
| [lf1_live_control.py](lf1_live_control.py) | Experimenteller Aufbau einer HTTP/2-Sitzung für die Live-Vorschau. Eine bestätigte Verbindung garantiert noch kein sichtbares Bild. |
| [lf1_analyzer.py](lf1_analyzer.py) | Liest lokal klassische Ethernet-PCAP-Dateien und untersucht TCP-Daten auf Port 50051. PCAPNG wird hier nicht unterstützt. |
| [LF1Tools](LF1Tools/README.md) | Eigenständige Python-Helfer und Vorlagen für Scans und Shows |

Für die Diagnose auf einem anderen Mac zuerst den Interpreterpfad in [ContentView.swift](../Source/ContentView.swift) prüfen. Die lokalen Mitschnitte können IP-Adressen und Projektnamen enthalten. Für Fehlerberichte reichen in der Regel die bereinigte Fehlermeldung und die Geräteversion.
