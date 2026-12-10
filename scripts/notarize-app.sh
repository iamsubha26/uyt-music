#!/bin/bash
set -euo pipefail

app="${1:?Pass the signed app bundle path}"
archive="${2:?Pass the output ZIP path}"
: "${APPLE_NOTARY_KEY_PATH:?Set the path to the App Store Connect team API key}"
: "${APPLE_NOTARY_KEY_ID:?Set the App Store Connect key ID}"
: "${APPLE_NOTARY_ISSUER_ID:?Set the App Store Connect issuer ID}"

test -d "$app"
test ! -e "$archive"
codesign --verify --deep --strict "$app"
signing_info="$(codesign -dv --verbose=4 "$app" 2>&1)"
grep -q '^Authority=Developer ID Application:' <<< "$signing_info"
grep -q 'flags=.*runtime' <<< "$signing_info"
grep -q '^Timestamp=' <<< "$signing_info"

scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT
ditto -c -k --keepParent "$app" "$scratch/submission.zip"
notary_auth=(--key "$APPLE_NOTARY_KEY_PATH" --key-id "$APPLE_NOTARY_KEY_ID" --issuer "$APPLE_NOTARY_ISSUER_ID")
submit_exit=0
xcrun notarytool submit "$scratch/submission.zip" "${notary_auth[@]}" \
    --wait --timeout 25m --output-format json > "$scratch/submission.json" || submit_exit=$?
submission_id="$(plutil -extract id raw "$scratch/submission.json" 2>/dev/null || true)"
status="$(plutil -extract status raw "$scratch/submission.json" 2>/dev/null || true)"
if [[ -n "$submission_id" ]]; then
    xcrun notarytool log "$submission_id" "${notary_auth[@]}" "$scratch/notary-log.json"
    cat "$scratch/notary-log.json"
else
    cat "$scratch/submission.json"
fi
if [[ "$submit_exit" != 0 || "$status" != Accepted ]]; then
    echo "Apple did not accept notarization. No release archive was created." >&2
    exit 1
fi

xcrun stapler staple "$app"
xcrun stapler validate "$app"
codesign --verify --deep --strict "$app"
/usr/bin/syspolicy_check distribution "$app"

# Package after stapling so the distributed app includes Apple's ticket.
ditto -c -k --keepParent "$app" "$scratch/distribution.zip"
ditto -x -k "$scratch/distribution.zip" "$scratch/verify"
bundled_app="$scratch/verify/$(basename "$app")"
xcrun stapler validate "$bundled_app"
codesign --verify --deep --strict "$bundled_app"
/usr/bin/syspolicy_check distribution "$bundled_app"
mv "$scratch/distribution.zip" "$archive"
