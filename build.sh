#!/bin/bash
# Builds dist/AutoClick.app for this Mac.
# With --release: a universal, ad-hoc signed app zipped as dist/AutoClick-mac.zip, with no personal certificate in it.
set -euo pipefail
cd "$(dirname "$0")"

args=(-c release)
if [ "${1:-}" = "--release" ]; then
    args+=(--arch arm64 --arch x86_64)
    identity="-"
else
    # A stable identity keeps the Accessibility grant across rebuilds; ad-hoc does not.
    identity="$(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2; exit}')"
fi

swift build "${args[@]}"
bin="$(swift build "${args[@]}" --show-bin-path)"

app="dist/AutoClick.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin/AutoClick" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
cp Resources/AppIcon.icns "$app/Contents/Resources/"
if [ "${1:-}" = "--release" ]; then strip -Sx "$app/Contents/MacOS/AutoClick"; fi # Drops local file paths.
codesign --force --sign "${identity:--}" "$app"
echo "Built $PWD/$app"

if [ "${1:-}" = "--release" ]; then
    ditto -c -k --keepParent "$app" dist/AutoClick-mac.zip
    echo "Packed $PWD/dist/AutoClick-mac.zip"
fi
