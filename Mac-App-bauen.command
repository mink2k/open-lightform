#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source Tools/cli-language.sh
language=$(ol_cli_language)
project=$(pwd)
destination=${1:-"$project/dist"}
mkdir -p "$destination"
destination=$(cd "$destination" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
if [[ -z "${DEVELOPER_DIR:-}" && -d /Applications/Xcode.app/Contents/Developer ]]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
xcodebuild -project OpenLightStudio.xcodeproj -target OpenLightStudio -configuration Release \
    ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual SYMROOT="$work/products" OBJROOT="$work/objects" build
app="$work/products/Release/Open Lightform.app"
test -x "$app/Contents/MacOS/Open Lightform"
test -s "$app/Contents/Resources/default.metallib"
cmp LICENSE "$app/Contents/Resources/LICENSE"
codesign --verify --deep --strict "$app"
if [[ -e "$destination/Open Lightform.app" ]]; then
    if [[ "$language" == en ]]; then
        echo "Open Lightform.app already exists in the destination. Move it in Finder before rebuilding."
    else
        echo "Im Ziel liegt bereits Open Lightform.app. Verschiebe sie vor dem erneuten Build im Finder."
    fi
    exit 1
fi
ditto "$app" "$destination/Open Lightform.app"
if [[ "$language" == en ]]; then
    echo "App built in $destination"
else
    echo "App erstellt in $destination"
fi
