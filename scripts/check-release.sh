#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

for script in scripts/{build-app,notarize-app,check-release}.sh; do
    bash -n "$script"
done
plutil -lint scripts/Info.plist
git diff --check HEAD
if git ls-files | grep -Ei '(^|/)(\.env(\.|$)|id_(rsa|ed25519)$)|\.(p8|p12|pfx|key|mobileprovision|provisionprofile)$'; then
    echo "A credential-like file is tracked. Remove it before release." >&2
    exit 1
fi

scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT
CLANG_MODULE_CACHE_PATH="$scratch/clang-cache" swiftc Sources/UYTMusic/{WebTrust,PlaybackClock,CatalogRefresh}.swift scripts/WebTrustChecks.swift -o "$scratch/web-trust-checks"
"$scratch/web-trust-checks"
