# Lightform hardware: status and testing

[Deutsch](HARDWARE.md) · **English**

| Model | Open Lightform status |
| --- | --- |
| LF1 | Default. Fetch, new scan, publishing, and live output are unchanged. |
| LFC | Experimental: retrieve an existing scan only. No new device scan, upload, or live output. |
| LF2 / LF2+ | Not supported yet. The app sends no device commands with these profiles selected. |

## LFC: first check on hardware

1. Put a Mac and an LFC with an existing, nonsensitive scan (such as a blank wall) on the same local network. If there is no scan, do not start one from Open Lightform for this check.
2. In the right inspector, choose **Device model → LFC**, enter the local **LFC address**, and click **Fetch latest scan from LFC**.
3. Check whether the projector image appears on the canvas. The existing show should be unaffected. The app retrieves seven images via HTTP GET and opens them locally.
4. Report only the model, firmware, macOS version, and success or a redacted error. Do not post IP addresses, serial numbers, private scan images, or packet captures publicly.

An [LFC hardware report for firmware 2.1.22.255](https://github.com/BruceFloyd/LightFormOpen/issues/3) documents the exact seven scan files used here. It also documents a Creator upload, but does not establish that uploading or starting playback from Open Lightform works. The app itself has not been verified on an LFC.

Next, package a synthetic two-color project locally and compare it with a Creator export. Check a new hardware scan and a short upload separately. Test upload and playback only on equipment explicitly approved for it, using a disposable show; check start, then scene repeats and continuous looping.

## LF2 and LF2+: before testing

Because of the risk of fire and damage, do not use affected devices without the [official Lightform safety update](https://lightform.notion.site/Firmware-Update-Workflow-462f094bf1a546ccaab2b79e539d8ec4). Track LF2 and LF2+ separately; the LFC result does not establish compatibility. Open Lightform does not update firmware.
