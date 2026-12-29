# Council work orders — bounded gameplay refinement of 0.4

Base: Slavs109/little-blacksmith on fablestead-rebuild, exact commit
`2711b89d30b63b094986716b5f7fd34ff8915fc9`. Existing game design, art,
save format version and Android identity remain unchanged. This is the
current prototype's next gameplay pilot, not an approved vertical-slice
advance or production release.

## Problem and design

The previous automatic labor queue favored construction so strongly
that an affordable batch of simultaneous building orders could suspend
food and material production; players had no way to influence this.
Council work orders in the People drawer now change the actual job
planner instead of adding numerical stat bonuses.

* Balanced: preserve existing automatic construction-first assignment.
* Food first: assign the first completed farm and bakery before general
  construction. Remaining jobs use the existing essential-first planner.
* Materials first: reserve those food producers plus the first completed
  wood and stone producers before additional general construction.
  Additional wood/stone sites also take priority over optional exports.

Every mode retains existing actual guard selection on raid days and
leaves at least one builder slot when capacity remains after defense and
construction is pending. No extra worker slots, free production or hidden
resource injections. Job assignments update on the next active
simulation tick; paused time stays paused. The People drawer forecasts
the same assignment plan, grouped by food, materials, builders, guard,
trade and free residents. It uses the existing localized HUD theme,
touch targets, scrolling behavior and automatic saves. Policy is
serialized as an optional validated field in version-1 saves; old saves
default to Balanced. Unknown policies are rejected atomically.

Building inspection now states true upgrade tradeoffs quantitatively
(6→8 beds, +32→+64 storage, 1→2 guard interceptions, 2→3 material/food
yield, or 3→4 coins per 2 wood). No production numbers, prices, asset
routes or upgrade rules changed. Both English and Spanish descriptions
use the same underlying game effects.

## Verified effects

Three deterministic worlds (seeds 7, 23, 47) earned all six cottage
construction orders by actual production, placed them legally, and then
forked from exact same pre-policy snapshots. Eight simulation seconds
later:

| Seed | Balanced food/wood/stone | Food first | Materials first |
|---|---|---|---|
| 7 | 42 / 12 / 30 | 46 / 12 / 30 | 46 / 14 / 32 |
| 23 | 42 / 12 / 30 | 46 / 12 / 30 | 46 / 14 / 32 |
| 47 | 42 / 10 / 30 | 46 / 10 / 30 | 46 / 12 / 32 |

The planner correctly forecasts 6 builders in Balanced, 4 builders + 2
food workers in Food first, and 2 builders + 2 food + 2 material workers
in Materials first. The test verifies the same actual worker assignments
after ticking, actual production changes, save roundtrip + continued
deterministic replay, rejecting malformed data without mutation,
no-op reselect, switching back, and actual raid defense in all three
policies. Native UI tests use actual screen-touch events on the People
drawer at 1280x720 and 1600x720, confirm selected state, live forecast,
worker assignments after 1 second of gameplay, autosave, Spanish text,
and screenshots. Headless tests exercise the same scene and underlying
simulation.

Checks: 2,359 legacy source checks pass; 129 new policy checks pass
headless; 137/137 native at each viewport (including native hit delivery
and six actual screenshots). Native screenshots show readable selected
policy, forecast and scrollable residents list. Native X11 initial Unix
socket startup failed; local TCP renderer retry succeeded. Host audio
device unavailable, so visual run used Godot fallback audio. No Android
device/emulator/Maestro performance or human fun validation claimed.

## Remaining gaps

Council orders increase meaningful decisions when labor is scarce but
are still three broad policies, not customizable individual schedules
or a full economy. Progression is still limited to hamlet and village
charter; more differentiated upgrades, defense choices, resident
relationships and longer-term objectives remain. Existing game art and
production stage remain unchanged. Owner golden-art approval and all
Android/production release requirements remain outstanding.
