# Scanning and publishing shows on the LF1

[Deutsch](README.md) · **English** · [Back to Resources](../README.en.md) · [Swift entry point](../../Source/LF1Workflow.swift)

## Scan

[scan.py](scan.py) uses `scannen` to start a new pattern scan over gRPC on port 50051. The `abrufen` command retrieves the last scan over HTTP on port 7345. The helper checks sizes and file signatures and moves the output to its destination only when all downloads are complete.

| Files | Purpose |
| --- | --- |
| `projector.jpg`, `projector1.jpg`, `camera.jpg` | Projector views and camera image. The editor uses `projector.jpg` as a drawing guide. |
| `disparity.png`, `invDisparity.png` | Relative depth data for selection and effects |
| `mask.png`, `invMaskDistance.png` | Device mask and distance data for edge processing |

`lfc-abrufen` retrieves the same seven files experimentally using HTTP GET (without redirects) into an `LFC-Scan-…` folder. It does not start a scan or change any show. [Hardware test guide](../../docs/HARDWARE.en.md)

## Publish

[publisher.py](publisher.py) uses FFmpeg and ffprobe. `pack` packages a video. `sequence` processes scenes, repeats, and loop mode. `send` validates the archive and transfers it on port 7346. After confirmation, the command-line helper sends an OSC play command over UDP port 8000.

[vorlage.json](vorlage.json) is the manifest template. [maske.png](maske.png) is a black full-HD grayscale image for `audioReactiveMask`. At this point, surface masks are already baked into the video frames.

For development without hardware, use the [local package test](../../Tests/README.en.md). Live JPEG output is separate and uses port 7344.
