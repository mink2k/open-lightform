# Tests for contributions and releases

[Deutsch](README.md) · **English**

Run these commands at the repository root. They do not send anything to the LF1.

## Geometry without a device

```sh
cc Tests/ScanGeometryTest.c -lm -o /tmp/olf-geometry-test
/tmp/olf-geometry-test
```

[ScanGeometryTest.c](ScanGeometryTest.c) tests known distances and invalid measurements. It exits with status 0 on success.

## LFC scan retrieval without a device

`python3 Tests/test_lfc_scan.py` checks synthetic fixtures, HTTP GET paths, rejection of invalid data, and separation of LF1/LFC actions. It does not connect to a device.

## Effects on the Mac

```sh
bash Tests/check-macos.sh
```

[check-macos.sh](check-macos.sh) builds the app in a temporary directory. [MetalSmoke.swift](MetalSmoke.swift) renders all 116 IDs at two audio levels and compares the resulting pixels. For visual testing, also open a generator and a scan-dependent effect in Preview.

## Local package test with Python 3, FFmpeg, and ffprobe

```sh
work=$(mktemp -d)
ffmpeg -v error -f lavfi -i 'color=black:s=1920x1080:r=30:d=1' -c:v libx264 "$work/scene-0.mp4"
python3 Resources/LF1Tools/publisher.py sequence "$work" "$work/test.zip" Demo loop 2
unzip -t "$work/test.zip"
unzip -p "$work/test.zip" manifest.json
```

Expect a valid archive with a repeated video slide, approximately two seconds of playback, and `looping` set to `true`. Use a new temporary directory for every run.

## Manual checks

- Make a surface with a cutout, export a full PNG, and check that the cutout is opaque black.
- Save two scenes with different effects, reopen them, and compare their order, timing, and masks.
- On an LF1 you have explicit permission to use, back up the existing show before uploading. Check the resulting sequence in the rendered video and verify playback continues after closing the Mac app. Include the device model and firmware in any report.
