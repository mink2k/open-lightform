# App and image processing

[Deutsch](README.md) · **English** · [Project overview](../README.en.md) · [Effect catalog](../docs/EFFEKTE.en.md)

## Where to make changes

| File | Responsibility and entry point |
| --- | --- |
| [OpenLightStudioApp.swift](OpenLightStudioApp.swift) | App entry point, main window title, and default size |
| [ContentView.swift](ContentView.swift) | `MappingEditorView` arranges layers, canvas, and inspector. `MappingModel` manages projects, the device, and scenes. `SceneStrip` controls ordering and duration. |
| [SelectionEditor.swift](SelectionEditor.swift) | `flood` computes a contiguous selection, `paint` applies brush strokes, and `raster` produces the grayscale mask. |
| [Effects.metal](Effects.metal) | `surfaceEffect` selects a shader by ID. Additional effects live in `expandedEffect` and `studioField`. |
| [OriginalEffects.swift](OriginalEffects.swift) | Loads optional effect definitions, creates parameter controls, and prepares original shaders. See [credits](../NOTICE.en.md). |
| [LF1Workflow.swift](LF1Workflow.swift) | `DeviceScan` checks seven scan images. `LF1Tools.run` starts the Python helpers and passes errors to the app. |
| [StructuredScan.swift](StructuredScan.swift) | Separate scan using the Mac camera. `acquire` coordinates patterns and captures. |
| [GeometryMaps.swift](GeometryMaps.swift) | `GeometryMaps.reconstruct` computes depth and normals using a calibrated camera/projector rig. |
| [ScanGeometry.h](ScanGeometry.h) | Geometry code in C made available to Swift through the bridging header |
| [AudioInput.swift](AudioInput.swift) | Microphone selection and input level for effect modulation |
| [ShowMovie.swift](ShowMovie.swift) | `ShowMovie.write` saves rendered frames to a 1920 × 1080 H.264 video. |

## How an image moves through the app

In `ContentView.swift`, `imageFor` provides an effect or media image for each surface. `PerspectiveRenderer.warp` applies the selection mask and warps the image to its four corners. `composite` combines the layers over a black background. The drawing overlay and grid belong to the editor view.

When publishing, `performDeviceAction` calls the video exporter. Then [publisher.py](../Resources/LF1Tools/publisher.py) packages and sends the output. If the output differs across stages, compare the full PNG export, the rendered video, and then the device playback.
