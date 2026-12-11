# Xcode-Projekt

**Deutsch** · [English](README.en.md)

[Zur Projektübersicht](../README.md)

Öffne im Finder **OpenLightStudio.xcodeproj**. Das interne Target heißt `OpenLightStudio`, die gebaute Anwendung **Open Lightform.app**. Das [Buildskript](../Mac-App-bauen.command) verwendet beide Namen.

[project.pbxproj](project.pbxproj) verbindet Swift- und Metal-Quellen, Ressourcen, Bridging Header und Build-Konfigurationen. Beim Hinzufügen einer Swift-Datei in Xcode die Target Membership prüfen. Bei neuen Hilfsdateien unter Resources im gebauten App-Bundle kontrollieren, ob der in Swift verwendete relative Pfad stimmt. Persönliche Xcode-Einstellungen gehören in `xcuserdata` und sind lokal ausgenommen.
