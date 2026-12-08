#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
if [[ -z "${DEVELOPER_DIR:-}" && -d /Applications/Xcode.app/Contents/Developer ]]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
folder=$(osascript -e 'POSIX path of (choose folder with prompt "Ordner mit den vier eigenen Lightform-Built_In-ZIPs auswählen")') || exit 0
if ! command -v glslc >/dev/null || ! command -v spirv-cross >/dev/null; then
    if ! command -v brew >/dev/null; then
        echo "Benötigt werden glslc und spirv-cross. Siehe Tools/README.md."
        exit 1
    fi
    osascript -e 'display dialog "Für den Import werden shaderc und spirv-cross benötigt. Jetzt über Homebrew installieren?" buttons {"Abbrechen", "Installieren"} default button "Installieren" cancel button "Abbrechen"' >/dev/null || exit 0
    brew install shaderc spirv-cross
fi
xcrun -sdk macosx metal --version
python3 Tools/import_effects.py "$folder"
osascript -e 'display dialog "77 Effekte importiert. Open Lightform mit ⌘Q beenden und neu öffnen. Fläche auswählen und unter Effekt die Gruppe Lightform Creator aufrufen." buttons {"OK"} default button "OK"'
