#!/bin/bash
# Builds dist/AutoClick.app
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release
bin="$(swift build -c release --show-bin-path)"

app="dist/AutoClick.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin/AutoClick" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
cp Resources/AppIcon.icns "$app/Contents/Resources/"

# A stable identity keeps the Accessibility grant across rebuilds; ad-hoc does not.
identity="$(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2; exit}')"
codesign --force --sign "${identity:--}" "$app"
echo "Built $PWD/$app"
