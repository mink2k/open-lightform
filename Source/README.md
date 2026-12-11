# App und Bildverarbeitung

**Deutsch** · [English](README.en.md)

[Projektübersicht](../README.md) · [Effektkatalog](../docs/EFFEKTE.md)

## Wo ändere ich was?

| Datei | Aufgabe und Einstiegspunkt |
| --- | --- |
| [OpenLightStudioApp.swift](OpenLightStudioApp.swift) | Einstiegspunkt, Titel und Standardgröße des Hauptfensters |
| [ContentView.swift](ContentView.swift) | Die Ansicht `MappingEditorView` ordnet Ebenen, Arbeitsfläche und Inspektor an. `MappingModel` verwaltet Projekte, Gerät und Szenen. `SceneStrip` steuert Reihenfolge und Laufzeit. |
| [SelectionEditor.swift](SelectionEditor.swift) | `flood` berechnet die zusammenhängende Auswahl, `paint` setzt Pinselstriche und `raster` erzeugt die Graustufenmaske. |
| [Effects.metal](Effects.metal) | `surfaceEffect` wählt anhand der ID den Shader. `expandedEffect` und `studioField` enthalten die zusätzlichen Effekte. |
| [OriginalEffects.swift](OriginalEffects.swift) | Lädt optionale Effektdefinitionen, erzeugt Parameterregler und bereitet die Originalshader auf. Siehe [Credits](../NOTICE.md). |
| [LF1Workflow.swift](LF1Workflow.swift) | `DeviceScan` prüft die sieben Scanbilder. `LF1Tools.run` startet die Python-Helfer und reicht Fehler an die App weiter. |
| [StructuredScan.swift](StructuredScan.swift) | Separater Scan über die Mac-Kamera. `acquire` koordiniert Muster und Kameraaufnahmen. |
| [GeometryMaps.swift](GeometryMaps.swift) | `GeometryMaps.reconstruct` berechnet mit einer Rig-Kalibrierung Tiefe und Normalen. |
| [ScanGeometry.h](ScanGeometry.h) | Geometrieberechnung in C, über den Bridging Header für Swift zugänglich |
| [AudioInput.swift](AudioInput.swift) | Mikrofonwahl und Eingangspegel für die Effektmodulation |
| [ShowMovie.swift](ShowMovie.swift) | `ShowMovie.write` schreibt die gerenderten Bilder als H.264-Video mit 1920 × 1080 Pixeln. |

## Weg eines Bildes

In `ContentView.swift` liefert `imageFor` pro Fläche einen Effekt oder ein Medium. `PerspectiveRenderer.warp` wendet die Auswahlmaske an und verzerrt das Bild anhand der vier Ecken. `composite` kombiniert die Ebenen und legt Schwarz dahinter. Zeichenhilfe und Raster gehören zur Editoransicht.

Für veröffentlichte Szenen ruft `performDeviceAction` den Videoexport auf. Danach übernimmt [publisher.py](../Resources/LF1Tools/publisher.py) das Verpacken und Senden. Bei unterschiedlichen Ergebnissen zuerst Gesamt-PNG, dann das gerenderte Video und zuletzt die Geräteausgabe vergleichen.
