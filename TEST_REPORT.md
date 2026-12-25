# Test report

## Commands executed
```
./gradlew testDebugUnitTest lintDebug lintRelease detekt ktlintCheck assembleDebug assembleRelease
```

Also ran `./gradlew ktlintFormat` after an initial ktlint trailing-comma failure, then reran the full gate command.

## Results
- `testDebugUnitTest`: 22 tests, 0 failures
  - EconomyTest: 8
  - CombatAndDecreeTest: 8
  - SaveAndSimulationTest: 4 (includes 1,000 seeded season/battle campaigns)
  - KingdomScreenshotTest: 2 Paparazzi snapshots
- `lintDebug`: passed
- `lintRelease`: passed
- `detekt`: passed
- `ktlintCheck`: passed
- `assembleDebug`: passed
- `assembleRelease`: passed

## APK inspection
- Release APK: `app/build/outputs/apk/release/app-release.apk`
- Size: 1,143,261 bytes (~1.09 MiB), under the 30 MiB budget
- Rebuilt with `./gradlew assembleRelease ktlintCheck` after removing the unused DataStore dependency
- Package: `com.slavs109.littleblacksmith`
- Permissions: `VIBRATE` plus the AndroidX `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`
- INTERNET: absent
- Signing: debug certificate fallback so the release APK is installable without keystore secrets
- minSdk 26, targetSdk 35

## Screenshots
- `docs/screenshots/spring-diorama.png`
- `docs/screenshots/winter-diorama.png`

## CI
- First PR run: security scan passed; shared APK workflow built, signed, and launched the release APK.
- Maestro failed because a Pixel Launcher ANR dialog covered the already-visible CROWNFALL screen.
- Flows now dismiss the system `Wait` button before asserting the title. Persistence now checks Farmstead Lv 2 after restart.
- Second PR run: 5 of 6 Maestro flows passed. Hold Court crashed because Court nested two vertical scrolls. Court now reuses a non-scrolling chronicle list.

## Limitations
- This VM has no `/dev/kvm`, so the Android emulator, Maestro device runs, real audio playback, battery, and thermal checks were not executed here.
- Maestro flows are present for CI emulator runs.
- Paparazzi reviewed the kingdom diorama, not a full interactive session on a phone.
- Real-device playtesting remains outstanding. Label preview APKs as not device-tested until that happens.
