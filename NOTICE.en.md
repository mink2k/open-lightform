# Provenance, copyright, and licensing

[Deutsch](NOTICE.md) · **English**

## Original Lightform Creator effects

**Original Lightform Creator effects © Lightform, Inc. and their respective rights holders. All rights reserved.**

Development of the private version used 77 original effects from four Lightform Built-In packs. For that version, SPIRV-Cross translates prepared SPIR-V programs into Metal Shading Language. The examined metadata credits “Lightform” 70 times and “by Lightform” four times. Breath, Pulse, and Scorch lack a credit field; a previous private converter filled these in with “Lightform” by default. This documents provenance. Individual components may belong to additional rights holders.

The [local importer](Tools/README.en.md) processes your own packs in your user folder. The import tool's MIT license does not cover third-party inputs or converted assets. The public version includes its own loader and controls for the optional catalog in [OriginalEffects.swift](Source/OriginalEffects.swift). The original sources, SPIR-V files, translated original shaders, textures, and original catalog with presets are excluded from the public package. This project grants no permission to redistribute them. Attribution alone is not a license.

## Project-owned effects and project files

The [public catalog](docs/EFFEKTE.en.md) lists the 116 entries implemented in [Effects.metal](Source/Effects.metal). A private project file may contain additional effect IDs. If their definitions are missing, the renderer produces no image for the affected surface. Before sharing, save a copy that uses publicly available effects. Project files can contain real captures and local paths.

## Project status

Open Lightform is an independent community project. The names Lightform, Lightform Creator, and LF1 describe provenance and compatibility. There is no claim of endorsement or approval by Lightform.

Copyright © 2026 Open Lightform contributors. The published project code, 116 project-owned effects and variants, and documentation are available under the [MIT license](LICENSE). Original Lightform effects obtained separately are subject to their respective owners' rights. Xcode, FFmpeg, Python, grpcio, and h2 are obtained separately under their own terms.

[Creator by Lightform](https://lightform.com/creator) · [Lightform legal information](https://lightform.com/legal) · [Terms of service](https://lightform.com/wp-content/uploads/2018/07/Lightform-Terms-of-Service.pdf) · [GitHub on repository licenses](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/licensing-a-repository)
