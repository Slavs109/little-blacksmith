# Test report

## Commands executed
```
./gradlew testDebugUnitTest lintDebug lintRelease detekt ktlintCheck assembleDebug assembleRelease
```

`ktlintFormat` was run before the final gate pass.

## Results
- `testDebugUnitTest`: 24 tests, 0 failures
  - EconomyTest: 8
  - CombatAndDecreeTest: 8
  - SaveAndSimulationTest: 4 (includes 1,000 seeded season/battle campaigns)
  - KingdomScreenshotTest: 4 full-screen Paparazzi snapshots (Kingdom, Map, Battle, Court)
- `lintDebug`: passed
- `lintRelease`: passed
- `detekt`: passed
- `ktlintCheck`: passed
- `assembleDebug`: passed
- `assembleRelease`: passed

## APK inspection
- Release APK: `app/build/outputs/apk/release/app-release.apk`
- Size: 1,159,645 bytes (~1.11 MiB), under the 30 MiB budget
- Package: `com.slavs109.littleblacksmith`
- Permissions: `VIBRATE` plus the AndroidX `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`
- INTERNET: absent
- Signing: debug certificate fallback so the release APK is installable without keystore secrets
- minSdk 26, targetSdk 35

## Screenshots
Full-screen Paparazzi captures, visually inspected for contrast and layout:
- `docs/screenshots/kingdom-full.png`
- `docs/screenshots/map-full.png`
- `docs/screenshots/battle-full.png`
- `docs/screenshots/court-full.png`

## CI
- Earlier PR runs passed security scan and the shared APK workflow after Maestro ANR and Court scroll fixes.
- This visual overhaul is pushed to the same PR branch. CI and the 6 Maestro flows need to rerun on the new commit.
- Maestro selectors were preserved: `CROWNFALL`, `Begin the reign`, `Upgrade Farmstead`, `Court`, `Hold Court`, `Map`, `March on Millford`, `Shield Wall`, `Fight Round`, `Settings`, `Reduced Motion`, `Close Settings`, and `Farmstead  ·  Lv 2`.

## Limitations
- This VM has no `/dev/kvm`, so the Android emulator, Maestro device runs, real audio playback, battery, and thermal checks were not executed here.
- Maestro flows are present for CI emulator runs.
- Paparazzi reviewed full-screen Kingdom, Map, Battle, and Court layouts, not a live phone session.
- Real-device playtesting remains outstanding. Label preview APKs as not device-tested until that happens.
