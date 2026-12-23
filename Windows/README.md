# Open Lightform für Windows · Vorschau 0.1.0

**Deutsch** · [English](README.en.md)

Ein separates Testprogramm für Windows 10/11 (64-bit, Intel/AMD). Es ist keine vollständige Portierung der Mac-App. Getestet wird der LF1-Ablauf mit einem vorhandenen Scanbild, einer Fläche und drei Effekten. Kein Gerätescan, Upload, LFC-, LF2- oder LF2+-Support. Die Wiedergabe auf einem echten LF1 ist noch nicht bestätigt.

## Starten

1. Lade bei [GitHub Releases](https://github.com/mink2k/open-lightform/releases) unter **Assets** die Datei **Open-Lightform-Windows-x64.zip** herunter.
2. Rechtsklick auf die ZIP → **Alle extrahieren**. Starte dann **Open-Lightform-Windows.exe** im entpackten Ordner. Belasse den Unterordner `_internal` daneben. Für den Editor brauchst du weder Python noch FFmpeg.
3. Die Vorschau ist nicht digital signiert. Nutze nur die ZIP aus dem offiziellen Projekt-Repository. Wenn Windows oder deine Organisation den Start blockiert, deaktiviere keine Schutzfunktionen. Notiere stattdessen die Meldung.

## Drei Effekte prüfen

1. Wähle **Demo**, um mit einer Testfläche zu beginnen. Alternativ: **Open scan** → `projector.jpg` aus einem vorhandenen LF1-Scan (JPEG oder PNG). Markiere mindestens drei Ecken der Fläche im Uhrzeigersinn oder gegen den Uhrzeigersinn. Mit **Undo corner** nimmst du die letzte Ecke zurück. Für präzises Mapping nimm das originale 16:9-Projektorbild.
2. Wähle **Solid color** für die Maskenkanten, **Animated color stripes** für die Bewegung und **Pulsing loop** für den Übergang vom Ende zum Anfang.
3. **Preview / edit** wechselt zwischen projiziertem Ergebnis und Flächenauswahl. Der Hintergrund ausserhalb der Fläche sollte in der Vorschau schwarz sein.

## Export (optional)

- Installiere [FFmpeg](https://ffmpeg.org/download.html#build-windows) mit `libx264` und füge den Ordner mit `ffmpeg.exe` zum Windows-**Path** hinzu. Starte Open Lightform danach neu. In einem neuen Terminal sollte `ffmpeg -version` funktionieren. FFmpeg ist nicht Teil dieser ZIP.
- **Export MP4** schreibt einen stummen Clip mit vier Sekunden Laufzeit, 1920 × 1080 Pixeln und 30 Bildern pro Sekunde. Prüfe das Video zuerst am PC.
- **Export LF1 ZIP** erstellt ein Offline-Testpaket im Format des bestehenden LF1-Packers. Der Windows-Editor sendet nichts ans Gerät. Die Wiedergabe auf realer LF1-Hardware ist noch offen. Nutze für spätere Hardwaretests nur eine bewusst ersetzbare Testshow, nicht deine einzige Kopie einer produktiven Show.

## Feedback

Windows-Version, Effekt, Import/Export erfolgreich (ja/nein), genaue Fehlermeldung. Keine lokalen IP-Adressen, Seriennummern oder privaten Scans posten.

Unabhängiges Projekt, nicht mit Lightform verbunden. MIT-Lizenz. Entwickelt mit Unterstützung von ChatGPT und Codex.

## Für GitHub-Betreuende

Der [Workflow Windows preview](../.github/workflows/windows-preview.yml) erstellt und prüft die ZIP auf einem Windows-Runner. Die Datei liegt danach unter **Actions → Windows preview → Lauf öffnen → Artifacts**. Der öffentliche Download gehört unter **Releases → Assets**, damit die Gruppe sich nicht bei GitHub anmelden muss. Einen neuen Build nur als Vorabversion veröffentlichen, solange die echte LF1-Wiedergabe noch nicht getestet ist.
