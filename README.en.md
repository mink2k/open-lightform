<p align="center"><img src="docs/logo.png" alt="Open Lightform Logo" width="180"></p>

# Open Lightform

[Deutsch](README.md) · **English**

![Editor with surfaces, effects and scenes](docs/screenshot.png)

An independent macOS projection-mapping editor for the Lightform LF1. Scan a room with the LF1, mask surfaces on the scan, and publish an animated sequence for playback on the device.

The original software is no longer developed. Open Lightform takes advantage of Apple's Metal graphics engine and is optimized for Apple Silicon. Publishing offers two variants: each scene looping on its own and selectable, or all scenes as one looping video (`AllScenesLoop`). The [project history](docs/ENTSTEHUNG.en.md) covers how device communication was investigated with Wireshark. Compatibility with devices other than the LF1 is not confirmed.

**Version 2.7 · macOS 14+ · SwiftUI and Metal · Lightform LF1**

[Install](#install-the-prebuilt-mac-app) · [Creator import](Tools/README.en.md) · [MIT license](LICENSE) · [Effect catalog](docs/EFFEKTE.en.md) · [Roadmap](docs/ROADMAP.en.md) · [Contribute](CONTRIBUTING.en.md) · [Provenance and copyright](NOTICE.en.md)

## Install the prebuilt Mac app

If **Open-Lightform-Mac.zip** is available under [Releases](https://github.com/mink2k/open-lightform/releases), download and unpack it, then drag **Open Lightform.app** into **Applications**. A Metal-capable Mac running macOS 14 or later is enough for the prebuilt app and its built-in effects. Xcode is not needed.

Open Lightform follows your preferred macOS app language. Existing custom names saved in projects are not translated.

The [device features](#device-features) have additional requirements. Xcode with the Metal compiler is needed to build the app locally or [optionally import Creator effects](Tools/README.en.md). Skip the build instructions if you only want to use the app.

## Tracing with the crosshair

Open **Preview**, drag the window to the projector and switch on **Lines** at the top. Clicks on the canvas set points. Return: new line, Delete: remove point, Esc: finish. **Make surface** turns the last chain of three or more points into a mask. Guide lines are not saved and do not appear in exports or published shows.

## Workflow and show player

Four steps at the top lead through a project: **Scan**, **Surfaces**, **Effects**, **Publish**. The player at the bottom plays all scenes with their duration and repetitions on the canvas and in the preview window. It is a preview on the Mac and reads nothing from the device. **Play**, **Pause**, **Stop** and scene selection under Publish control the LF1 with the same messages Lightform Creator uses (gRPC, port 50051).

## Other Lightform devices

LF2, LF2+ and LFC can be selected under **Device model** on the right. The app talks to them through the same interfaces as the LF1. This is an assumption and has not been tested on a device. [probe_device.py](Tools/probe_device.py) checks, read-only, what a device offers. Update LF2 and LF2+ to firmware 2.4.1 first.

## Create your first surface

1. Open the app and add a rectangle via **Surface** (German: **Fläche**).
2. In the right sidebar, choose **Effect → Generators → Color Stripes** (**Effekt → Generatoren → Farbstreifen**). Drag the yellow corners to fit the projected area.
3. Open **Preview** (**Vorschau**) to see the result in a separate window. This works without an LF1.
4. For a device scan, enter your LF1's address and choose **New Scan** (**Neuer Scan**). Draw a mask on the scan using **Selection** (**Auswahl**). Hide the first rectangle to test the masked result on its own.
5. Use **File** (**Datei**) to save the project. **Publish Show** (**Show veröffentlichen**) renders the scenes for standalone playback and can replace the show already on the device.

## Find your way around the code

| Folder | Contents |
| --- | --- |
| [Source](Source/README.en.md) | SwiftUI, scene model, masks, camera, Metal, and video |
| [Resources](Resources/README.en.md) | App metadata, diagnostics, and live controls |
| [Resources/LF1Tools](Resources/LF1Tools/README.en.md) | Scan retrieval, package format, and transfer to the LF1 |
| [OpenLightStudio.xcodeproj](OpenLightStudio.xcodeproj/README.en.md) | Build target, project references, and bundled resources |
| [Tools](Tools/README.en.md) | Local import of your own Creator effect packs |
| [Tests](Tests/README.en.md) | Geometry tests, GPU smoke tests, and manual checks |
| [.github](.github/README.en.md) and [workflows](.github/workflows/README.en.md) | GitHub Actions and downloadable build artifact |
| [docs](docs/README.en.md) | Effect IDs, image inputs, and contribution ideas |

Run [Mac-App-bauen.command](Mac-App-bauen.command) from the repository root to build the app. [.gitignore](.gitignore) keeps local builds, network captures, original effects, and other local files out of new commits.

## How it compares with Lightform Creator

The scan, select, and apply-effects workflow comes from Lightform Creator. Open Lightform implements it for the LF1 as an independent macOS application. The project is not affiliated with the manufacturer. [Lightform Creator overview](https://lightform.com/creator)

| Area | How Open Lightform handles it |
| --- | --- |
| Interface | A German- and English-language SwiftUI editor with layers on the left, the projection canvas in the center, the inspector on the right, and the scene strip along the bottom. |
| Image output | Effects run on the Mac using Metal. Core Image combines perspective-warped layers, masks, and blending modes into a projector image on a black background. |
| Effects | The public version has 36 original effects and 80 variants based on 20 additional patterns in four modes. Some effects need scan images or geometry maps. |
| Masks | The magic wand, brush, lasso, and polygon tools edit full-HD masks. Zoom the selection editor up to 800% for detail work. |
| Scenes and shows | Duration and repeats are set for each scene. The Mac renders the scenes and sends them to the LF1, either as separate looping scenes or as one looping video. |
| Project files | The custom JSON format stores scenes, masks, and scan images. Videos reference local paths. Version 2.7 does not import Creator projects in the `.lit` format. |

The focus is the LF1. A scan includes, among other files, a projector image and a disparity map containing relative depth. Experimental live mode is separate from show publishing. Full feature or visual parity with Creator has not been verified.

## Build on a Mac

Xcode compiles the Swift and Metal code and bundles it with images and helper programs as a Mac app. If you already have the prebuilt app, you can open it directly in Finder.

You need macOS 14 or later, a Metal-capable Mac, and full Xcode with the macOS SDK and Metal compiler. From the repository root:

```sh
bash Mac-App-bauen.command
```

The app is written to `dist/Open Lightform.app`. Open it in Finder or drag it into Applications. Alternatively, open `OpenLightStudio.xcodeproj` in Xcode and run the `OpenLightStudio` target. Local builds are ad hoc signed.

## Import your own Creator effects

[Creator-Effekte importieren.command](Creator-Effekte%20importieren.command) converts the four supported Built-In ZIPs locally for Metal. An app built from this version loads the resulting catalog on the next launch. Import is optional. Examination of the four packs identified 77 effects and 89 presets. Full conversion and playback on a Mac still need verification.

[Step-by-step import guide](Tools/README.en.md) · [Rights and provenance](NOTICE.en.md)

## Device features

Connect the Mac and LF1 to the same network and enter your own device's IP address in the inspector. The local editor does not need an LF1 connection.

- Device helpers use Python 3. The interpreter used for **New Scan** must have `grpcio`. The scan helper recognizes an existing environment at `~/Library/Application Support/OpenLight/Scan-venv`.
- **Publish Show** requires `ffmpeg` and `ffprobe` on the Mac. The app checks standard Homebrew paths. Publishing can replace the show already on the device.
- In 2.7 the optional diagnostics and live helpers expect Python at `/opt/homebrew/bin/python3`. The HTTP/2 helpers use the `h2` package.

## Version 2.7 verification status

| Check | Result |
| --- | --- |
| Geometry and local packaging of a test show | Passed |
| Creator import with four Built-In packs | Catalog, required textures, and SPIR-V compilation checked |
| macOS CI build | [Universal build and ZIP upload passed](https://github.com/mink2k/open-lightform/actions/runs/48504376395) |
| Mac app launch, full Metal import, and LF1 hardware on this build | Not verified by CI |

[Run the tests](Tests/README.en.md) · [Set up the repository on GitHub](docs/GITHUB.en.md)

## Tests and downloadable builds

`bash Tests/check-macos.sh` builds the app and exercises all 116 shader IDs on a Mac with Metal. A push to `main` or `master` triggers [GitHub Actions](.github/workflows/README.en.md) to build for Apple Silicon and Intel. On success, the workflow provides the app ZIP as a downloadable artifact. Changes to the app, tools, or build files in a pull request from the same repository also trigger a test build. A public release is a separate step.

## How Open Lightform was made

Open Lightform was created with **ChatGPT and Codex by OpenAI**. The project lead defined the feature set and tested projection with an LF1 and an Epson EH-TW650. ChatGPT and Codex helped write and revise the code, analyze device communication, and prepare documentation. Photos and exported test images helped compare the editor output with the projection on the wall.

[Project history and tests](docs/ENTSTEHUNG.en.md)

## License

Copyright © 2026 Open Lightform contributors. The published code and original project effects may be used, modified, developed, and redistributed free of charge, including commercially. Copies or substantial portions of the software must include the copyright and license notices. See [LICENSE](LICENSE) for the full terms.

## Provenance and copyright

During private development, **77 original effects from Lightform Creator** were used and prepared for Metal playback. **Original effects © Lightform, Inc. and their respective rights holders.** The public version includes 116 project-owned effects and variants. See [NOTICE](NOTICE.en.md) for provenance, differences when opening private projects, and licensing.
