# Runtime resources

[Deutsch](README.md) · **English** · [Project overview](../README.en.md) · [Scanning and publishing](LF1Tools/README.en.md)

| File | Purpose |
| --- | --- |
| [Info.plist](Info.plist) | Display name, version, bundle settings, and purpose strings for the camera, microphone, and local network |
| [lf1_reader.py](lf1_reader.py) | Opens the LF1 diagnostics stream and displays available device information. Requires Python with h2. |
| [lf1_live_control.py](lf1_live_control.py) | Experimental HTTP/2 session for live preview. A connected session does not guarantee a visible image. |
| [lf1_analyzer.py](lf1_analyzer.py) | Analyzes classic Ethernet PCAP files locally, looking at TCP traffic on port 50051. PCAPNG is not supported. |
| [LF1Tools](LF1Tools/README.en.md) | Standalone Python helpers and templates for scans and shows |

For diagnostics on another Mac, first check the interpreter path in [ContentView.swift](../Source/ContentView.swift). Local captures can contain IP addresses and project names. A sanitized error message and the device version are usually enough for a bug report.
