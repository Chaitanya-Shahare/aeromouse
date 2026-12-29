#!/bin/bash
# Builds and signs build/AeroMouse.app.
# SIGN_IDENTITY overrides the signing identity; "-" signs ad hoc.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release --product AeroMouse

app=build/AeroMouse.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/AeroMouse" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
cp Resources/*.icns Resources/*.pdf "$app/Contents/Resources/"

# macOS ties the Accessibility grant to the signature, so prefer a stable identity.
identity=${SIGN_IDENTITY:-$(security find-identity -v -p codesigning | awk '/"Apple Development:/ { print $2; exit }')}
if [[ -z "$identity" || "$identity" == "-" ]]; then
    identity=-
    echo "warning: signing ad hoc; grant Accessibility again after each rebuild (see README)" >&2
fi
codesign --force --sign "$identity" "$app"
codesign --verify --strict "$app"
echo "Built $PWD/$app"
