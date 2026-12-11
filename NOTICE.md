# Herkunft, Copyright und Lizenzstatus

**Deutsch** · [English](NOTICE.en.md)

## Originaleffekte von Lightform Creator

**Originaleffekte aus Lightform Creator © Lightform, Inc. und jeweilige Rechteinhaber. Alle Rechte vorbehalten.**

Bei der Entwicklung der privaten Ausgabe wurden 77 Originaleffekte aus vier Lightform-Built-In-Paketen verwendet. Für diese Ausgabe übersetzt SPIRV-Cross vorbereitete SPIR-V-Programme in Metal Shading Language. In den ausgewerteten Metadaten steht 70-mal „Lightform“ und viermal „by Lightform“. Bei Breath, Pulse und Scorch fehlt das Credit-Feld. Der frühere private Konverter hatte dort „Lightform“ als Standardwert ergänzt. Diese Angaben dokumentieren die Herkunft. Einzelne Bestandteile können weiteren Rechteinhabern zugeordnet sein.

Der [lokale Import](Tools/README.md) verarbeitet eigene Pakete im Benutzerordner. Die MIT-Lizenz des Importwerkzeugs erstreckt sich nicht auf die eingelesenen oder konvertierten Drittinhalte. Die öffentliche Fassung enthält den eigenen Lader und die Bedienelemente für den optionalen Katalog in [OriginalEffects.swift](Source/OriginalEffects.swift). Die Originalquellen, SPIR-V-Dateien, übersetzten Originalshader, Texturen und der Originalkatalog mit Presets sind aus dem öffentlichen Paket ausgenommen. Für diese Dateien wird hier keine Weitergabeerlaubnis erteilt. Die Namensnennung allein ist keine Lizenz.

## Eigene Effekte und Projektdateien

Der [öffentliche Katalog](docs/EFFEKTE.md) beschreibt die 116 in [Effects.metal](Source/Effects.metal) implementierten Einträge. Eine private Projektdatei kann zusätzliche Effekt-IDs enthalten. Fehlt deren Definition, liefert der Renderer für die betroffene Fläche kein Bild. Für einen Austausch zuerst eine Projektkopie mit öffentlich verfügbaren Effekten speichern. Projektdateien können reale Aufnahmen und lokale Pfade enthalten.

## Projektstatus

Open Lightform ist ein unabhängiges Community-Projekt. Die Produktnamen Lightform, Lightform Creator und LF1 dienen zur Beschreibung von Herkunft und Kompatibilität. Eine Unterstützung oder Freigabe durch Lightform wird nicht beansprucht.

Copyright © 2026 Open Lightform contributors. Der hier veröffentlichte Projektcode, die 116 projektinternen Effekte und Varianten sowie die Dokumentation stehen unter der [MIT-Lizenz](LICENSE). Für die separat bezogenen Lightform-Originaleffekte gelten die Rechte ihrer jeweiligen Inhaber. Xcode, FFmpeg, Python, grpcio und h2 werden separat bezogen und unterliegen ihren jeweiligen Bedingungen.

[Creator beim Hersteller](https://lightform.com/creator) · [Lightform – rechtliche Hinweise](https://lightform.com/legal) · [Nutzungsbedingungen](https://lightform.com/wp-content/uploads/2018/07/Lightform-Terms-of-Service.pdf) · [GitHub zu Repository-Lizenzen](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/licensing-a-repository)
