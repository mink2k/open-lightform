# Wie Open Lightform entstanden ist

**Deutsch** · [English](ENTSTEHUNG.en.md)

[Projektübersicht](../README.md) · [Geteilter Chat zum Projektstart](https://chatgpt.com/share/6aff8e17-a578-83eb-85ca-71131a507516)

Ausgangspunkt war der Wunsch, einen vorhandenen Lightform LF1 mit einer modernen Mac-Anwendung weiterzuverwenden. Die Projektleitung brachte die Hardware, die gestalterischen Anforderungen, Aufzeichnungen der Gerätekommunikation und Rückmeldungen aus dem praktischen Einsatz ein. ChatGPT und Codex von OpenAI unterstützten die Umsetzung mit Code, Auswertungen, Testpaketen und Dokumentation.

## Vom Gerät zum Editor

1. **Gerätekommunikation.** Anhand lokaler Mitschnitte wurden Scanabruf, Übertragung einer Show und Abspielbefehl untersucht. Die ersten Testshows dienten dazu, die tatsächliche Wiedergabe am LF1 zu prüfen.
2. **Gestaltung.** Der Editor entstand mit SwiftUI, Metal und Core Image. Rückmeldungen aus der Arbeit mit dem Zauberstab führten zur vergrößerbaren Maskenansicht. Für längere Abläufe kamen Szenen mit Dauer und Wiederholungen hinzu.
3. **Effekte.** In der privaten Entwicklung wurden Originaleffekte von Lightform Creator für die Wiedergabe auf dem Mac aufbereitet. Die öffentliche Fassung enthält die [116 eigenen Einträge](EFFEKTE.md). Die [Herkunftshinweise](../NOTICE.md) erklären den Unterschied.
4. **Projektion.** Beim Test erschienen die Zwischenräume auf der Wand heller als erwartet. Der Vergleich von Gesamt-PNG, kodiertem Video und Fotos zeigte, warum digitaler Schwarzwert und sichtbare Helligkeit am Projektor getrennt geprüft werden müssen.
5. **Weiterentwicklung.** Die öffentliche Fassung enthält einen lokalen App-Build, einen GitHub-Workflow und [Tests](../Tests/README.md). Der [Entwicklungsplan](ROADMAP.md) nennt konkrete Einstiegspunkte.

Der verlinkte Chat gehört zum Projektstart. Diese Zusammenfassung umfasst auch die anschließende Zusammenarbeit. Tests einzelner Entwicklungsstände am LF1 ersetzen die Prüfung eines neuen Releases auf einem Mac mit Metal und einem angeschlossenen Gerät nicht.
