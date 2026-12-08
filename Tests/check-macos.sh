#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
build_dir=$(mktemp -d)
trap 'rm -rf "$build_dir"' EXIT
xcodebuild -project OpenLightStudio.xcodeproj -target OpenLightStudio -configuration Release CODE_SIGNING_ALLOWED=NO SYMROOT="$build_dir/products" OBJROOT="$build_dir/objects" build
xcrun swift Tests/MetalSmoke.swift "$build_dir/products/Release/Open Lightform.app/Contents/Resources/default.metallib"
