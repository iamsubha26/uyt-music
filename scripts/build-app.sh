#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export CLANG_MODULE_CACHE_PATH="$PWD/.build/clang-cache"
app="$PWD/dist/UYT Music.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$CLANG_MODULE_CACHE_PATH"
swiftc -O -parse-as-library \
    -sdk "${SDKROOT:-$(xcrun --sdk macosx --show-sdk-path)}" \
    -target "$(uname -m)-apple-macosx14.0" \
    Sources/UYTMusic/*.swift -o "$app/Contents/MacOS/UYTMusic"
cp scripts/Info.plist "$app/Contents/Info.plist"
cp assets/AppIcon.icns "$app/Contents/Resources/MusicNote.icns"
rm -f "$app/Contents/Resources/AppIcon.icns"
if [[ -n "${SIGNING_IDENTITY:-}" ]]; then
    [[ "$SIGNING_IDENTITY" == "Developer ID Application: "* ]] || {
        echo "Release signing requires a Developer ID Application identity." >&2
        exit 1
    }
    signing_options=(--force --options runtime --timestamp --sign "$SIGNING_IDENTITY")
    if [[ -n "${SIGNING_KEYCHAIN:-}" ]]; then signing_options+=(--keychain "$SIGNING_KEYCHAIN"); fi
    codesign "${signing_options[@]}" "$app"
else
    codesign --force --sign - "$app"
fi
codesign --verify --strict "$app"
printf '%s\n' "$app"
