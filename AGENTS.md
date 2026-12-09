# UYT Music engineering team

UYT Music is a native SwiftUI macOS app. Its WebKit session provides the catalog and playback, while SwiftUI owns the native interface. Keep page content across the WebKit trust boundary, keep playback independent of visualizer modes, and preserve the permission-free experience.

## Roles

| Role | Responsibility |
| --- | --- |
| [Product and UX](.github/agents/product-ux.agent.md) | Defines user outcomes, acceptance criteria, and accessible interface behavior. |
| [Staff macOS Engineer](.github/agents/staff-macos-engineer.agent.md) | Implements SwiftUI, WebKit integration, and playback changes, and reviews design tradeoffs. |
| [QA Engineer](.github/agents/qa-engineer.agent.md) | Verifies behavior and identifies regressions with reproducible evidence. |
| [Apple Verification Reviewer](.github/agents/apple-verification.agent.md) | Reviews security boundaries and Apple signing and notarization evidence. |

## Delivery workflow

1. Identify the user outcome and a small set of observable acceptance criteria. Use a short written spec for changes with significant product or architecture tradeoffs.
2. Implement in focused changes. Agree on ownership before parallel edits. Keep a single coordinator responsible for combining review findings and resolving disagreements.
3. Run `./scripts/check-release.sh` and `./scripts/build-app.sh`. For playback, UI, or permission changes, use the built app to exercise the affected flows when possible. State which checks ran and which require live playback, an account, a specific macOS version, or user permission.
4. Apply an independent review when useful. Check behavior, readability, architecture, security, and performance. Security and Apple release evidence go to the Apple Verification Reviewer.
5. Follow [RELEASING.md](RELEASING.md) for distribution. GitHub Actions enforces the notarization gate for tagged releases. Keep signing material in the designated release environment, and treat credentials and publication permissions separately from code review.

Use one specialist for a narrowly scoped review. When the user requests parallel agent work, the coordinator can delegate independent checks and synthesize the results. Repository profiles provide instructions for selecting agents in supported clients.

The workflow adapts [Addy Osmani’s Agent Skills](https://github.com/addyosmani/agent-skills), particularly its [orchestration patterns](https://github.com/addyosmani/agent-skills/blob/main/references/orchestration-patterns.md) and [spec-driven development](https://github.com/addyosmani/agent-skills/tree/main/skills/spec-driven-development).
