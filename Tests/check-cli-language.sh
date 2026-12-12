#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
for script in Tools/cli-language.sh Mac-App-bauen.command "Creator-Effekte importieren.command"; do
    bash -n "$script"
done
source Tools/cli-language.sh
[[ $(OPEN_LIGHTFORM_LANGUAGE=en ol_cli_language) == en ]]
[[ $(OPEN_LIGHTFORM_LANGUAGE=de ol_cli_language) == de ]]
[[ $(OPEN_LIGHTFORM_LANGUAGE= LC_ALL= LANG=en_US.UTF-8 ol_cli_language) == en ]]
[[ $(OPEN_LIGHTFORM_LANGUAGE= LC_ALL= LANG=de_CH.UTF-8 ol_cli_language) == de ]]
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/empty"
for lang in de en; do
    if output=$(HOME="$tmp" OPEN_LIGHTFORM_LANGUAGE="$lang" python3 Tools/import_effects.py "$tmp/empty" 2>&1); then
        printf 'Expected the empty import folder to be rejected.\n' >&2
        exit 1
    fi
    case "$lang" in
        de) [[ "$output" == *"Im gewählten Ordner fehlt Lightform-Built_In-1_0_0.zip"* ]] ;;
        en) [[ "$output" == *"Selected folder is missing Lightform-Built_In-1_0_0.zip"* ]] ;;
    esac
done
