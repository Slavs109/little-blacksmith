# Little Blacksmith
Follow https://github.com/Slavs109/android-build-tools/blob/main/AGENTS.md and docs/ai-game-development.md in that shared repository. Free-first, no additional paid services. Godot 4, landscape Android, offline. Preserve signing and saves. Require rendered gameplay review, game-specific regression tests, emulator install and launch, verified signed APK before release. Never report unexecuted tests as passed.

## Project-specific user exception
Skip Android emulator and emulator-dependent Maestro tests for this project. Retain headless gameplay tests, desktop rendered review, Android export, signature and checksum checks. Label APK as not device-tested until physical testing occurs. No other quality gate is waived.
