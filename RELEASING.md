# Releasing UYT Music for macOS

GitHub distributes this app outside the Mac App Store. Apple’s Developer ID process checks the signed binary through notarization and Gatekeeper. Mac App Store review is a separate distribution process.

## One-time GitHub setup

1. In the Apple Developer account, obtain a **Developer ID Application** signing certificate and export it with its private key as a password-protected `.p12`. Create an App Store Connect **team API key** authorized to use notarization. Follow [Apple’s Developer ID documentation](https://developer.apple.com/developer-id/) and [Apple’s automated notarization instructions](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow).
2. Create the `apple-release` environment under **Settings → Environments** in GitHub. Restrict deployments to release tags (`v*`) and restrict who can create those tags through a GitHub ruleset. Protect `main` so changes to the workflow receive review.
3. Add the environment variable `APPLE_SIGNING_IDENTITY`. Its value is the full Developer ID Application identity shown in Keychain Access. Set the following environment secrets in GitHub. Keep the values out of source control and chat.

| Secret | Value |
| --- | --- |
| `APPLE_CERTIFICATE_P12_BASE64` | Base64-encoded password-protected `.p12` |
| `APPLE_CERTIFICATE_PASSWORD` | Export password for the certificate archive |
| `APPLE_NOTARY_KEY_BASE64` | Base64-encoded App Store Connect team API key (`.p8`) |
| `APPLE_NOTARY_KEY_ID` | App Store Connect API key ID |
| `APPLE_NOTARY_ISSUER_ID` | App Store Connect issuer ID |

4. Commit the desired `CFBundleShortVersionString` and an increased `CFBundleVersion` in `scripts/Info.plist`. After the build and security checks pass, push a tag matching the version on the current `main` commit. For version 1.5.1 the tag is `v1.5.1`.

## Verification and publication

GitHub Actions checks the tag against the current `main` commit, builds on Apple Silicon, signs with Hardened Runtime and a secure timestamp, and sends the app to Apple. Publication requires an `Accepted` notarization result, a valid stapled ticket, strict signature verification, and a passing Gatekeeper distribution assessment. The ZIP is created after stapling, then unpacked to validate its contents before publication. The release includes a SHA-256 checksum.

Use the repository’s **Apple Verification Reviewer** Copilot agent for an independent review of future macOS changes and release evidence. The GitHub Actions workflows run the build and Apple verification gates separately.
