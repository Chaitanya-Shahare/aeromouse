#!/bin/bash
# Builds build/release/AeroMouse-<version>.zip for a GitHub release: universal and signed ad hoc.
# The version comes from Resources/Info.plist. Leaves build/AeroMouse.app alone.
set -euo pipefail
cd "$(dirname "$0")/.."

plist=Resources/Info.plist
version=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$plist")
minimum=$(/usr/libexec/PlistBuddy -c "Print LSMinimumSystemVersion" "$plist")

out=build/release
app=$out/AeroMouse.app
zip=$out/AeroMouse-$version.zip
rm -rf "$out"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$plist" "$app/Contents/"
cp Resources/*.icns Resources/*.pdf "$app/Contents/Resources/"

binaries=()
for arch in arm64 x86_64; do
    # No debug info and mapped paths keep local paths out of the public binary.
    build=(swift build -c release --product AeroMouse --triple "$arch-apple-macosx$minimum"
        -Xswiftc -gnone -Xswiftc -file-prefix-map -Xswiftc "$PWD=.")
    "${build[@]}"
    binaries+=("$("${build[@]}" --show-bin-path)/AeroMouse")
done
binary=$app/Contents/MacOS/AeroMouse
lipo -create "${binaries[@]}" -output "$binary"
strip -S -x "$binary" # Local symbols can contain paths too.

# Never use a personal certificate here: it would publish the holder's name or email.
codesign --force --sign - "$app"
codesign --verify --strict "$app"
lipo "$binary" -verify_arch arm64 x86_64
if grep -raqF -e "$HOME" -e "$PWD" "$app"; then
    echo "error: the app contains local paths" >&2
    exit 1
fi

ditto -c -k --norsrc --noextattr --keepParent "$app" "$zip"
echo "Built $zip"
shasum -a 256 "$zip"
