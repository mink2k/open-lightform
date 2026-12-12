# Tests für Beiträge und Releases

**Deutsch** · [English](README.en.md)

Alle Befehle im Hauptordner des Repositorys ausführen. Sie senden keine Daten an den LF1.

## Geometrie ohne Gerät

```sh
cc Tests/ScanGeometryTest.c -lm -o /tmp/olf-geometry-test
/tmp/olf-geometry-test
```

[ScanGeometryTest.c](ScanGeometryTest.c) prüft bekannte Entfernungen und ungültige Messwerte. Bei Erfolg endet der Test mit Status 0.

## LFC-Scanabruf ohne Gerät

`python3 Tests/test_lfc_scan.py` prüft lokale Testdaten, HTTP-GET-Pfade, Abbruch bei ungültigen Daten und die getrennten LF1-/LFC-Aktionen. Es gibt keine Netzwerkverbindung zu einem Gerät.

## Effekte auf dem Mac

```sh
bash Tests/check-macos.sh
```

[check-macos.sh](check-macos.sh) baut die App in einem temporären Verzeichnis. [MetalSmoke.swift](MetalSmoke.swift) rendert alle 116 IDs mit zwei Audiopegeln und vergleicht die Pixel. Für die visuelle Abnahme zusätzlich einen Generator und einen scanabhängigen Effekt in der Vorschau öffnen.

## Lokaler Pakettest mit Python 3, FFmpeg und ffprobe

```sh
work=$(mktemp -d)
ffmpeg -v error -f lavfi -i 'color=black:s=1920x1080:r=30:d=1' -c:v libx264 "$work/scene-0.mp4"
python3 Resources/LF1Tools/publisher.py sequence "$work" "$work/test.zip" Demo loop 2
unzip -t "$work/test.zip"
unzip -p "$work/test.zip" manifest.json
```

Erwartet wird ein intaktes Archiv mit einer wiederholten Videofolie, etwa zwei Sekunden Laufzeit und `looping` auf `true`. Für jeden Durchlauf ein neues temporäres Verzeichnis verwenden.

## Manuelle Abnahme

- Eine Fläche mit Aussparung erstellen, als Gesamt-PNG exportieren und die Aussparung auf deckendes Schwarz prüfen.
- Zwei Szenen mit verschiedenen Effekten speichern, neu laden und Reihenfolge, Dauer und Masken vergleichen.
- Bei einem ausdrücklich freigegebenen LF1 die vorhandene Show vor dem Upload sichern. Den Wechsel zwischen den Szenen und die Wiedergabe nach dem Schließen der Mac-App prüfen. Im Bericht Modell und Firmware nennen.
