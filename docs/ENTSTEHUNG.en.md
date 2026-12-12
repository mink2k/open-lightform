# How Open Lightform was made

[Deutsch](ENTSTEHUNG.md) · **English** · [Project overview](../README.en.md)

The aim was to keep an existing Lightform LF1 usable with a modern Mac application. The project lead provided the hardware, creative requirements, device communication captures, and practical feedback. ChatGPT and Codex by OpenAI assisted with code, analysis, test packages, and documentation.

## From device to editor

1. **Device communication.** Local captures helped investigate scan retrieval, show transfer, and playback. The first test shows checked what actually played on the LF1.
2. **Editing.** The editor was built with SwiftUI, Metal, and Core Image. Feedback on the magic wand led to a zoomable mask view. Scenes with duration and repeats were added for longer sequences.
3. **Effects.** In private development, original Lightform Creator effects were prepared for playback on the Mac. The public version includes [116 project-owned entries](EFFEKTE.en.md). The [provenance notice](../NOTICE.en.md) explains the distinction.
4. **Projection.** In testing, the gaps between surfaces looked brighter on the wall than expected. Comparing a full PNG export, the encoded video, and photographs showed why the digital black level and visible projector brightness need separate checks.
5. **Further development.** The public version includes a local app build, a GitHub workflow, and [tests](../Tests/README.en.md). The [roadmap](ROADMAP.en.md) gives concrete starting points.

This summary covers the beginning of the project and subsequent collaboration. Tests of individual development builds on the LF1 do not replace testing a new release on a Metal-capable Mac with a connected device.
