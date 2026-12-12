# Mitmachen bei Open Lightform

**Deutsch** · [English](CONTRIBUTING.en.md)

Zum Einstieg eine Aufgabe aus dem [Entwicklungsplan](docs/ROADMAP.md) wählen. Der [Quellcode-Wegweiser](Source/README.md) führt zu den jeweils beteiligten Dateien.

## Einen Fehler melden

Schreibe in den Titel, welcher Arbeitsschritt betroffen ist. Beschreibe anschließend die kleinste Folge von Klicks, die das Problem auslöst, das erwartete und das tatsächliche Ergebnis. Nenne die macOS- und Xcode-Version sowie bei Geräteproblemen das LF1-Modell und die Firmware. Bei Bildfehlern hilft die Angabe, ob sie im Editor, im Gesamt-PNG, im Livebild oder in der veröffentlichten Show auftreten.

Für Beispiele synthetische Bilder und kurze Testvideos verwenden. Persönliche Scanbilder, Netzwerkadressen, Gerätekennungen und private Dateipfade vor dem Teilen entfernen.

## Einen Beitrag vorbereiten

1. Einen Branch für eine konkrete Änderung anlegen. Mit `bash Mac-App-bauen.command` den Ausgangszustand prüfen.
2. Bei Änderungen am JSON-Format eine ältere Projektdatei laden und als Kopie speichern. Vorhandene Effekt-IDs müssen ihre Bedeutung behalten.
3. Die passenden [Tests](Tests/README.md) ausführen. Bei einer Änderung an den Effekten auch den [Katalog](docs/EFFEKTE.md) aktualisieren.
4. Im Pull Request kurz angeben, was sich für Nutzer ändert, wie es getestet wurde und welche Geräteprüfungen offen sind. Bei neuen Dateien die Herkunft und die Rechte zur Veröffentlichung nennen.

Für Beiträge gilt die [MIT-Lizenz](LICENSE). Bitte reiche nur Inhalte ein, die du unter diesen Bedingungen freigeben darfst.

Der [Copyright-Hinweis](NOTICE.md) beschreibt den Umgang mit den Creator-Effekten und den Lizenzstatus des Projekts.
