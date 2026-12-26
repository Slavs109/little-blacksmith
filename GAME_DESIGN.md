# Crownfall — Game Design

## Core gameplay loop
Rule the storybook valley of Crownfall. Assign folk, upgrade illustrated buildings, gather seasonal production, answer court decrees, temper arms at the forge, then march on rival territories in turn-based tactical battles. Offline hours continue production up to eight hours.

## Agreed GrillMe direction
- Native Android Kotlin / Jetpack Compose, portrait, fully offline.
- Storybook medieval presentation with parchment panels, forest greens, slate stone, lantern gold.
- Resources: Gold, Grain, Timber, Iron, Population/Housing, Morale.
- Seven upgradeable buildings with quadratic costs.
- Court decrees with tradeoffs and a chronicle.
- 7 rival territories, 3-unit triangle, stances, forge and terrain bonuses.
- Reduced Motion, 48dp targets, independent audio/haptic toggles.

## Reference benchmarks
1. **Reigns** — seasonal court choices with readable tradeoffs. Crownfall uses two-choice decrees that move resources, morale, troops, and diplomacy, plus a chronicle. https://www.reignsgame.com/
2. **Kingdom: Two Crowns** — spend stores to grow a visible settlement. Crownfall shows buildings upgrading on a Compose diorama. https://kingdomthegame.com/
3. **Battle of Polytopia** — compact conquest map and readable unit roles. Crownfall uses a small territory list with terrain identities. https://www.battleofpolytopia.com/
4. **Bad North** — readable tactical counters. Crownfall uses Infantry > Cavalry > Archers > Infantry plus stances. https://www.badnorth.com/
5. **Stronghold** — food, industry, morale, and army readiness as one economy. Crownfall ties grain upkeep, housing, forge tiers, and barracks caps together. https://www.strongholdgame.com/

Desired behaviors taken as design targets only. No proprietary code or assets were copied.

## Controls and accessibility
Touch only. Bottom tabs: Kingdom, Court, Map, Army, Lore. 48dp+ buttons. Reduced Motion freezes weather drift and forge glow. TalkBack labels on resources, settings, and actions.

## Progression and balance
Quadratic upgrade costs: `12 * (level+1)^2` gold plus timber/iron. Forge tiers 0–4. Housing `8 + keepLevel * 6`. Army cap `6 + barracks*4 + soldiers`. Seasonal grain/trade/timber modifiers. Winter grain upkeep. 8-hour offline cap.

## Art and audio direction
Warm parchment UI, deep forest chrome, lantern gold titles (Cinzel), Source Serif body. Canvas diorama with seasonal sky and particles. Procedural ambience and SFX: coin, upgrade, anvil, clash, fanfare.

## Free asset sources and licenses
OFL fonts and original vectors/synthesis only. See GAME_ASSETS.csv.

## Save format and migrations
`filesDir/crownfall-save.json` version 1 via kotlinx.serialization. Backup copy before overwrite. Corrupt primary falls back to backup, then a new game. Settings stored beside the save.

## Performance budgets
60 FPS target, APK under 30 MiB, no INTERNET permission, minSdk 26.

## Test cases and playtest evidence
Unit tests cover economy, seasons, offline cap, decrees, triangle/terrain/forge, save corruption, and 1,000 seeded campaigns. Maestro flows cover launch, upgrade, decree, battle, settings, persistence. See TEST_REPORT.md.

## Android export and release
Application ID `com.slavs109.littleblacksmith`. Shared `android-apk.yml` builds a debug-signed release APK when keystore secrets are absent.
