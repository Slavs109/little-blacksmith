# Fablestead 0.2 bounded persona test — actual native headless Godot 4.8
**10,602 checks / 0 failures** in dedicated isolated test data. Exact baseline source
SHA recorded in TESTED-SOURCE.json, no app code or signing material changed.
A later separate visual A* / motion change occurred in live UI after the copy;
these results apply only to tested source and need revalidation on the next freeze.
The test uses actual scene control signal callbacks and deterministic model calls,
not physical taps, Android, subjective human enjoyment, or phone performance.

- **Beginner, 3 seeds** (7, 31, 47): actual quick-goal and Build button signal path
  exposes first house with two explicit actions (first locate nonspending, then
  real wood/coin cost). Farm, woodlot, mill affordable following visible guide,
  genuine first-week production, all 16 initial residents alive at day 7.
- **Efficiency, 9 economy/difficulty combinations** with varied fixed seeds.
  Bounded 3 successful constructions/day, public build, trade, upgrade, claim
  and explicit decline only. All 9 reached day49 first-winter completion, all
  16 initial residents alive and all households housed. Daily resource balances
  and seasonal save roundtrips checked. Repeated identical normal/mixed seed7
  has byte-equal metrics/snapshot SHA. Private hard had 22 blocked build
  attempts and 21 trades; shared easy 0 blocked /3 trades. This is heuristic
  friction evidence, not exhaustive balance or enjoyment.
- **Chaos, bounded 160 operations**: 57 accepted, 90 rejected atomically, 13
  day advances. Fixed RNG, no injected game resources. Rejected invalid data
  without mutation, invalid hours, periodic exact roundtrip. Actual isolated
  slot write twice; corrupt JSON primary recovered exact previous saved sim +
  selected villager, malformed/oversized (>2 MiB) slot with no backup is rejected
  while live state retained. No user save touched.
- **Accessibility / small-scope**: actual native audio sliders and reduced
  decorative motion persist across fresh scene, settings modal time pauses
  and resumes, focus flags checked, Spanish tabs and English-event limitation,
  zoom extreme bounds with unchanged sim, center returns 1x. Oversized 2000
  population data-only snapshot rejected as scene save; 16-resident tested scene remains (prototype cap 24).
  Not screen-reader testing, touch ergonomics, thermal, FPS or phone usability.

All failed/rejected simulated user operations distinguished from assertion
failures. Early harness compile typo (type inference on test variable) fixed,
not a production-game defect; final rerun fresh and clean.
Reproduce on an isolated project copy, with prepared imported assets:
  mkdir -p /tmp/fablestead-persona-review/data
  XDG_DATA_HOME=/tmp/fablestead-persona-review/data godot --headless --path <copy> --script res://tests/persona_test.gd
Never point XDG_DATA_HOME at owner save data. Harness refuses non-persona path
or existing save/settings. No source or settings from live owner game read.
