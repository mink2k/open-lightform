# Installation

Requirements: macOS 14 or later and a Metal-capable Mac.

## Ready-made app

1. Sign in to GitHub and open the [Mac build workflow](https://github.com/mink2k/open-lightform/actions/workflows/mac-app.yml).
2. Open the latest green run and download **Open-Lightform-Mac.zip** under *Artifacts*.
3. Unpack it and drag **Open Lightform.app** into **Applications**.

The build is ad hoc signed. If macOS blocks the first launch, allow it under **System Settings → Privacy & Security**.

## Build it yourself

You need full Xcode. In the repository folder:

```sh
bash Mac-App-bauen.command
```

The app is written to `dist/Open Lightform.app`. Move an older copy out of `dist` first.

## Extras for device features

| Feature | Needs |
| --- | --- |
| Editor, effects, preview | nothing |
| Play, pause, stop, scene selection | Python 3 |
| Publish Show | Python 3, `ffmpeg`, `ffprobe` |
| New Scan with the LF1 | Python 3 with `grpcio` |

With [Homebrew](https://brew.sh):

```sh
brew install python ffmpeg
python3 -m venv "$HOME/Library/Application Support/OpenLight/Scan-venv"
"$HOME/Library/Application Support/OpenLight/Scan-venv/bin/pip" install grpcio
```
