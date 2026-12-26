# Crownfall

A complete offline tactical kingdom builder for Android, written in Kotlin and Jetpack Compose. This repository previously held a Godot blacksmith prototype; it now ships **Crownfall**, a dark medieval realm of seasonal courts, ledger decrees, forge tiers, and turn-based conquest.

## Play
1. Assign farmers, woodcutters, miners, smiths, merchants, and soldiers.
2. Upgrade the Keep, Farmstead, Lumber Mill, Blacksmith Forge, Market Hall, Barracks, and Granary.
3. Hold Court to advance the season and answer a decree.
4. Temper weapons and armor, recruit Infantry / Archers / Cavalry, then march.
5. Each battle round, pick Shield Wall, Archer Volley, Flanking Charge, or Rally.

Returning after time away grants production capped at 8 hours.

## Architecture
- `game/` — deterministic economy, decrees, combat, and save codec. No Android UI types.
- `persist/` — versioned JSON save with backup fallback.
- `audio/` — offline procedural AudioTrack synthesis.
- `ui/` — Compose screens, kingdom diorama, and battlefield canvas.
- Application ID: `com.slavs109.littleblacksmith`
- No `INTERNET` permission.

## Controls
Portrait touch. Bottom tabs switch Kingdom, Court, Map, Army, and Lore. Settings include Music, SFX, Haptics, and Reduced Motion. Touch targets are at least 48dp.

## Build
```bash
./gradlew testDebugUnitTest lintDebug detekt ktlintCheck assembleDebug assembleRelease
```

CI calls the shared workflows in `Slavs109/android-build-tools` at the pin recorded in `.github/workflows/android.yml`.

## Screenshots
Full-screen Paparazzi captures:

![Kingdom](docs/screenshots/kingdom-full.png)

![War table](docs/screenshots/map-full.png)

![Battle for Ironkeep](docs/screenshots/battle-full.png)

![Court decree](docs/screenshots/court-full.png)

## License notes
Cinzel and Source Serif 4 are SIL OFL. All other art and audio are original. See `GAME_ASSETS.csv`.
