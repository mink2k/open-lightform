# Import your own Lightform Creator effects

[Deutsch](README.md) · **English**

This importer is for owners of the four Built-In packs listed below. Use only trustworthy originals that you are allowed to use and convert for this purpose. The tool reads the ZIPs directly. The project does not supply them; see [NOTICE](../NOTICE.en.md) for information about third-party content.

## One-time Mac setup

1. Unpack the entire repository. Use a matching prebuilt app that supports import, or build this revision with **Mac-App-bauen.command**. If an app is already in the `dist` folder, move it aside before building. The new app appears at **dist → Open Lightform.app**. Older builds also labeled 2.7 do not recognize the per-user effect folder.
2. Use Finder to look for “Lightform-Built_In” in your own backups or downloads. Put these four ZIPs in a single folder outside the repository. The filenames must match exactly:

   - `Lightform-Built_In-1_0_0.zip`
   - `Lightform-Built_In-2_0_0.zip`
   - `Lightform-Built_In-3_0_0.zip`
   - `Lightform-Built_In-4_0_0.zip`

3. At the repository root, double-click **Creator-Effekte importieren.command** and select the folder with the four ZIPs. Alternatively, run `bash "Creator-Effekte importieren.command"` in Terminal at the repository root.
4. Import requires Python 3, Xcode with the Metal compiler, glslc, and SPIRV-Cross. If Homebrew is available, the launcher asks before installing missing tools. To install them yourself, run `brew install shaderc spirv-cross`. Without Homebrew, both tools must already be on your command search path.
5. After the success message, quit Open Lightform with **⌘Q**, open the matching app, and add a surface. Start with **Effect → Lightform Creator → Checkerboard** in the right sidebar. Effects that use scan data require a suitable scan. Presets appear for effects that include them.

Terminal messages follow your locale. To force English or German for one run, set `OPEN_LIGHTFORM_LANGUAGE=en` or `OPEN_LIGHTFORM_LANGUAGE=de` before the command.

## What the importer does

[import_effects.py](import_effects.py) reads effect programs, parameters, credits, textures, and presets. Some versions reference earlier packs. The importer checks sorted effect names so saved IDs 1000 through 1076 stay stable. [compat.glsl](compat.glsl) provides conversion helpers and inputs. glslc produces SPIR-V, SPIRV-Cross translates it to Metal code, and the local Metal compiler checks every effect. The importer sends no show to the LF1.

Files are stored in `~/Library/Application Support/Open Lightform/Originals`. The app reads `current.txt` at launch. A new subfolder is activated only after all 77 effects have been converted successfully. Previous versions stay on disk. To disable the catalog, quit the app, open that path via **Go → Go to Folder** in Finder, and rename `current.txt` to `current.off`. To re-enable it, restore the original filename and relaunch the app.

## Limits and errors

- **Missing pack**: Check your chosen folder and filenames, including the ZIP extension. Individual versions, unpacked folders, and .lit projects are not valid sources.
- **Unrecognized catalog**: A different version may shift effect IDs. Try again with the complete supported set.
- **Metal error**: Check Xcode and the Metal toolchain. When reporting an error, include the last effect name and first compiler error.
- **Group missing**: Open the matching app and confirm that the user folder contains `current.txt`.
- Edge effects, estimated normals, and audio reactions may differ from Creator. The importer transfers effects, not entire projects or media libraries.

[Back to the project](../README.en.md) · [Homebrew shaderc](https://formulae.brew.sh/formula/shaderc) · [Homebrew spirv-cross](https://formulae.brew.sh/formula/spirv-cross)
