# Wo du weiterarbeiten kannst

**Deutsch** · [English](ROADMAP.en.md)

Diese Vorschläge sind offene Aufgaben. Die Reihenfolge orientiert sich am Nutzen für das erste Arbeiten mit der App.

## 1. Fehlende Effekte im Projekt erklären · Einstieg

In [ContentView.swift](../Source/ContentView.swift) liefern `imageFor` und `layerSource` für unbekannte IDs keine nutzbare Ansicht. Ergänze eine Meldung in der Ebenenliste und eine Möglichkeit, einen verfügbaren Effekt zu wählen. Prüfe das mit einer Kopie eines Projekts und einer unbekannten ID. Beim bloßen Öffnen und Speichern muss die ursprüngliche ID erhalten bleiben.

## 2. Effektbibliothek durchsuchbar machen · Oberfläche

Beginne im Effekt-Picker von `MappingEditorView`. Führe Namen, IDs und benötigte Karten im Swift-Modell zusammen. Die Suche nach „Strudel“ sollte alle 20 passenden Varianten finden. Nach dem Löschen des Suchtexts muss die aktive Auswahl erhalten bleiben.

## 3. Eigene Metal-Motive ergänzen · Grafik

Erweitere `studioField` in [Effects.metal](../Source/Effects.metal) und die Motivliste in [ContentView.swift](../Source/ContentView.swift). Prüfe auch die Bereichsgrenzen 20 und 116, die Menüeinträge, die Namen in der Ebenenliste und [MetalSmoke.swift](../Tests/MetalSmoke.swift). Ein weiteres Motiv braucht vier freie IDs. Vor der Vergabe mit bestehenden privaten IDs abgleichen. Alte Projekte müssen weiter denselben Effekt anzeigen.

## 4. Python auf weiteren Macs finden · Geräteanbindung

[LF1Workflow.swift](../Source/LF1Workflow.swift) sucht bereits in einer Scan-Umgebung und in Homebrew-Pfaden. Diagnose und Live-Steuerung verwenden in `ContentView.swift` einen festen Pfad. Führe die Interpreterwahl zusammen. Teste auf Apple Silicon, einem Intel-Mac und mit fehlendem Modul. Die Fehlermeldung sollte den verwendeten Interpreter und das fehlende Paket nennen.

## 5. Fehler beim Veröffentlichen eingrenzen · Tests

Ergänze für [publisher.py](../Resources/LF1Tools/publisher.py) einen automatisierten Offline-Test mit zwei verschiedenfarbigen Clips. Prüfe Reihenfolge, Wiederholungen, Zeitangaben und Dateinamen im Manifest für `loop` und `once`. Bei einem fehlenden Clip darf kein gültig wirkendes Zielarchiv entstehen.

## 6. Zeitsteuerung beim Rendern stabilisieren · Video

[ShowMovie.swift](../Source/ShowMovie.swift) nimmt in Echtzeit auf. Untersuche die Zeitstempel bei hoher GPU-Last. Ein möglicher nächster Schritt ist eine feste Renderzeit pro Bild für vorab berechnete Effekte. Prüfe Länge und Bildfolge eines zehnsekündigen Clips. Behalte dabei die getrennten Anforderungen von Live-Audio und verknüpften Videos im Blick.
