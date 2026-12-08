#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export CLANG_MODULE_CACHE_PATH="$PWD/.build/clang-cache"
app="$PWD/dist/UYT Music.app"
mkdir -p "$app/Contents/MacOS" "$CLANG_MODULE_CACHE_PATH"
swiftc -O -parse-as-library \
    -sdk "${SDKROOT:-$(xcrun --sdk macosx --show-sdk-path)}" \
    -target "$(uname -m)-apple-macosx14.0" \
    Sources/UYTMusic/*.swift -o "$app/Contents/MacOS/UYTMusic"
cp scripts/Info.plist "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
printf '%s\n' "$app"
