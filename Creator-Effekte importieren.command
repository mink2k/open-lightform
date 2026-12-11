#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source Tools/cli-language.sh
export OPEN_LIGHTFORM_LANGUAGE=$(ol_cli_language)
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
if [[ -z "${DEVELOPER_DIR:-}" && -d /Applications/Xcode.app/Contents/Developer ]]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
if [[ "$OPEN_LIGHTFORM_LANGUAGE" == en ]]; then
    folder_prompt="Choose the folder containing your four Lightform Built-In ZIPs"
    dependencies="This import needs shaderc and spirv-cross. Install them with Homebrew now?"
    missing_tools="glslc and spirv-cross are required. See Tools/README.en.md."
    cancel="Cancel"
    install="Install"
    complete="77 effects imported. Quit Open Lightform with ⌘Q and reopen it. Select a surface and find the Lightform Creator group under Effect."
else
    folder_prompt="Ordner mit den vier eigenen Lightform-Built_In-ZIPs auswählen"
    dependencies="Für den Import werden shaderc und spirv-cross benötigt. Jetzt über Homebrew installieren?"
    missing_tools="Benötigt werden glslc und spirv-cross. Siehe Tools/README.md."
    cancel="Abbrechen"
    install="Installieren"
    complete="77 Effekte importiert. Open Lightform mit ⌘Q beenden und neu öffnen. Fläche auswählen und unter Effekt die Gruppe Lightform Creator aufrufen."
fi
folder=$(osascript -e 'on run argv' -e 'return POSIX path of (choose folder with prompt (item 1 of argv))' -e 'end run' "$folder_prompt") || exit 0
if ! command -v glslc >/dev/null || ! command -v spirv-cross >/dev/null; then
    if ! command -v brew >/dev/null; then
        echo "$missing_tools"
        exit 1
    fi
    osascript -e 'on run argv' -e 'set {messageText, cancelLabel, installLabel} to argv' -e 'display dialog messageText buttons {cancelLabel, installLabel} default button installLabel cancel button cancelLabel' -e 'end run' "$dependencies" "$cancel" "$install" >/dev/null || exit 0
    brew install shaderc spirv-cross
fi
xcrun -sdk macosx metal --version
python3 Tools/import_effects.py "$folder"
osascript -e 'on run argv' -e 'display dialog (item 1 of argv) buttons {"OK"} default button "OK"' -e 'end run' "$complete"
