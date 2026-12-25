# Project state
Last updated / commit: Crownfall native rewrite on `cursor/crownfall-kingdom-builder-9507`

## Current work and verified status
Native Kotlin/Compose rewrite implemented. Local `testDebugUnitTest lintDebug lintRelease detekt ktlintCheck assembleDebug assembleRelease` succeeded. 22 unit tests passed. Release APK is 1,143,261 bytes and has no INTERNET permission.

## Implemented features
- Seasonal kingdom economy, seven buildings, workers, housing, morale
- Court decrees and chronicle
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
- Debug signing fallback so preview APKs install when release secrets are absent
- Original Canvas art and synthesized audio to stay offline and license-clean
- Shared contribution to android-build-tools deferred until a dedicated shared-repo change is authorized
- Workflows pinned to `Slavs109/android-build-tools@b6f348a06a9131f83d6358b95f13da60baa28bae`

## Lessons learned
Godot preview CI in this repository was replaced rather than repaired, per the user's request to use the blacksmith repo for a native Android game.

## Test evidence (run links, commit, outcomes)
See TEST_REPORT.md. Local gates passed. CI evidence will be the PR checks.

## Next steps and blockers
Open PR against main. Emulator/Maestro on this VM is blocked by missing `/dev/kvm`. Real-device testing remains.

Never mark untested work as passing. Update after each meaningful change.
