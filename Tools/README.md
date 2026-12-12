# Eigene Lightform-Creator-Effekte übernehmen

**Deutsch** · [English](README.en.md)

Der Import ist für Besitzer der vier unten genannten Built-In-Pakete gedacht. Verwende nur vertrauenswürdige Originaldateien, die du für diesen Zweck nutzen und umwandeln darfst. Das Werkzeug liest die ZIPs direkt. Die Originalpakete musst du selbst bereitstellen. Hinweise zu Drittinhalten stehen in [NOTICE.md](../NOTICE.md).

## Einmal auf dem Mac einrichten

1. Das Repository vollständig entpacken. Verwende die zum Repository passende fertige App mit Importfunktion. Alternativ kannst du diesen Projektstand mit **Mac-App-bauen.command** bauen. Falls schon eine App in diesem dist-Ordner liegt, verschiebe sie zuvor zur Seite. Die neue App liegt unter **dist → Open Lightform.app**. Eine ältere 2.7-Ausgabe kennt den Benutzerordner für Effekte noch nicht.
2. Im Finder die eigenen Sicherungen oder Downloads nach „Lightform-Built_In“ durchsuchen. Diese vier ZIPs zusammen in einen separaten Ordner außerhalb des Repositorys legen. Die Dateinamen müssen übereinstimmen.

   - `Lightform-Built_In-1_0_0.zip`
   - `Lightform-Built_In-2_0_0.zip`
   - `Lightform-Built_In-3_0_0.zip`
   - `Lightform-Built_In-4_0_0.zip`

3. Im Hauptordner **Creator-Effekte importieren.command** doppelklicken und den Ordner mit den vier ZIPs auswählen. Alternativ im Hauptordner im Terminal `bash "Creator-Effekte importieren.command"` ausführen.
4. Der Import braucht Python 3, Xcode mit Metal-Compiler, glslc und SPIRV-Cross. Ist Homebrew vorhanden, fragt der Starter vor der Installation fehlender Werkzeuge nach. Manuell lautet der Befehl `brew install shaderc spirv-cross`. Ohne Homebrew müssen beide Programme bereits im Suchpfad liegen.
5. Nach der Erfolgsmeldung Open Lightform mit **⌘Q** beenden und die neue App öffnen. Eine Fläche anlegen und rechts unter **Effekt → Lightform Creator** zuerst **Checkerboard** ausprobieren. Effekte mit Scandaten benötigen einen passenden Scan. Presets erscheinen bei Effekten, die welche enthalten.

Terminalmeldungen folgen der Spracheinstellung des Terminals. Mit `OPEN_LIGHTFORM_LANGUAGE=de` oder `OPEN_LIGHTFORM_LANGUAGE=en` vor dem Befehl lässt sich die Sprache für einen Aufruf festlegen.

## Was passiert beim Import?

[import_effects.py](import_effects.py) liest Effektprogramme, Parameter, Credits, Texturen und Presets. Manche Versionen verweisen auf ältere Pakete. Der Import prüft die sortierten Effektnamen, damit gespeicherte IDs von 1000 bis 1076 stabil bleiben. [compat.glsl](compat.glsl) stellt Hilfsfunktionen und Eingaben für die Umwandlung bereit. glslc erzeugt SPIR-V, SPIRV-Cross übersetzt es in Metal-Code und der lokale Metal-Compiler prüft jeden Effekt. Es wird keine Show an den LF1 gesendet.

Die Dateien liegen in `~/Library/Application Support/Open Lightform/Originals`. Die App liest beim Start die Datei `current.txt`. Erst nach erfolgreicher Konvertierung aller 77 Effekte aktiviert der Import einen neuen Unterordner. Vorherige Versionen bleiben lokal liegen. Zum Deaktivieren die App schließen und im Finder über **Gehe zu → Gehe zum Ordner** den obigen Pfad öffnen. Die Datei `current.txt` in `current.off` umbenennen. Für die erneute Aktivierung den Namen zurückändern und die App neu starten.

## Grenzen und Fehler

- **Paket fehlt**. Prüfe den ausgewählten Ordner und die Schreibweise einschließlich der ZIP-Endung. Einzelne Versionen, entpackte Unterordner und .lit-Projekte sind als Quelle ungeeignet.
- **Unbekannter Katalog**. Eine andere Version kann IDs verschieben. Den Import mit dem unterstützten vollständigen Satz wiederholen.
- **Metal-Fehler**. Xcode und die Metal-Toolchain prüfen. Für einen Fehlerbericht den letzten Effektnamen und die erste Compilerfehlermeldung angeben.
- **Die Gruppe fehlt**. Im Finder die frisch gebaute App aus dist öffnen. Kontrolliere, ob im Benutzerordner current.txt vorhanden ist.
- Die Wiedergabe kann bei Kanteneffekten, geschätzten Normalen und Audioreaktionen vom Creator abweichen. Der Import überträgt Effekte, keine vollständigen Projekte oder Medienbibliotheken.

[Zurück zum Projekt](../README.md) · [Homebrew shaderc](https://formulae.brew.sh/formula/shaderc) · [Homebrew spirv-cross](https://formulae.brew.sh/formula/spirv-cross)
