# Open Lightform for Windows · Preview 0.1.0

[Deutsch](README.md) · **English**

A standalone preview for 64-bit Windows 10/11 (Intel/AMD), not a complete port of the Mac app. Try the LF1 workflow using an existing scan image, one surface, and three effects. No device scanning, upload, or LFC/LF2/LF2+ support. Playback on physical LF1 hardware has not yet been verified.

## Getting started

1. On [GitHub Releases](https://github.com/mink2k/open-lightform/releases), download **Open-Lightform-Windows-x64.zip** under **Assets**.
2. Right-click the ZIP and choose **Extract All**. Open **Open-Lightform-Windows.exe** in the extracted folder. Keep the `_internal` folder alongside it. You do not need Python or FFmpeg to use the editor.
3. This preview is unsigned. Use only the ZIP from the project’s official repository. If Windows or your organization blocks the app, do not disable security features. Note the message for your test report instead.

## Try all three effects

1. Click **Demo** for a sample surface. Alternatively, choose **Open scan**, select the `projector.jpg` from an existing LF1 scan (JPEG or PNG), and click at least three corners in clockwise or counterclockwise order. Use **Undo corner** to remove the last point. Use the original 16:9 projector image for accurate alignment.
2. Choose **Solid color** to check mask edges, **Animated color stripes** to check motion, and **Pulsing loop** to check the transition from end to start.
3. **Preview / edit** toggles between the projected result and the surface editor. The preview should be black outside the surface.

## Export (optional)

- Install [FFmpeg](https://ffmpeg.org/download.html#build-windows) with `libx264` and add the folder containing `ffmpeg.exe` to Windows **Path**. Restart Open Lightform afterwards. In a new terminal, check that `ffmpeg -version` works. FFmpeg is not bundled.
- **Export MP4** writes a silent four-second clip at 1920 × 1080 and 30 fps. Check it on the PC first.
- **Export LF1 ZIP** produces an offline test package in the format of the existing LF1 packer. The app does not send anything to the device. Actual LF1 playback remains unverified. For later hardware testing, use a disposable test show rather than the only copy of your current show.

## Feedback

Please include your Windows version, the effect, whether import/export worked, and the exact error if any. Do not post local IP addresses, serial numbers or private scans.

Independent project, not affiliated with Lightform. MIT licensed. Developed with help from ChatGPT and Codex.

## For GitHub maintainers

The [Windows preview workflow](../.github/workflows/windows-preview.yml) builds and tests the ZIP on a Windows runner. Find it in **Actions → Windows preview → run → Artifacts**. Use **Releases → Assets** for a public download that does not require testers to sign in. Keep the build marked as a prerelease while live LF1 playback remains unverified.
