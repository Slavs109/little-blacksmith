# Project state
Last updated: Crownfall cinematic ledger overhaul on `cursor/crownfall-kingdom-builder-9507`

## Current work and verified status
The UI and canvas art were rebuilt around a dark ledger and war-table presentation: obsidian chrome, oxblood actions, brass accents, and sepia decree cards. Local `testDebugUnitTest lintDebug lintRelease detekt ktlintCheck assembleDebug assembleRelease` succeeded. 24 unit tests passed, including 4 full-screen Paparazzi snapshots. Release APK is 1,159,645 bytes and has no INTERNET permission.

## Implemented features
- Seasonal kingdom economy, seven buildings, workers, housing, morale
- Court decrees, Crown Authority / Dread flavor, and chronicle
- Forge weapon/armor tiers
- Turn-based tactical battles on seven territories
- Offline 8-hour production cap
- JSON save with corruption fallback
- Procedural audio and accessibility toggles
- Shared Android CI, Detekt, ktlint, Maestro flows

## Known bugs and reproduction steps
None found in executed unit tests.

## Technical decisions and rationale
- Pure Kotlin game module for JVM unit tests
- Crown Authority and Dread are derived from morale and diplomacy, so save version 1 stays compatible
- Debug signing fallback so preview APKs install when release secrets are absent
- Original Canvas art and synthesized audio to stay offline and license-clean
- Workflows pinned to `Slavs109/android-build-tools@b6f348a06a9131f83d6358b95f13da60baa28bae`
- Detekt `TooManyFunctions` file threshold raised to 90 because the Compose screens and canvas renderers are split into many small draw and layout functions

## Lessons learned
Hardcoded canvas pixel sizes made units and buildings unreadably small on a phone-density Paparazzi device. Drawing now scales from canvas width.

## Test evidence (run links, commit, outcomes)
See TEST_REPORT.md. Local gates passed. CI evidence will be the PR checks after this push.

## Next steps and blockers
Confirm CI and all 6 Maestro flows on the new commit. This VM has no `/dev/kvm`. Real-device testing remains.
