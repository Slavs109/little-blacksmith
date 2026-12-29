# Actual economy ledger and market commission — 0.5 refinement pilot

Base: exact Fablestead Rebuild commit
`b572d6fdaeff9d4fb80f0d7c991c1cba5b67d0e4`; all 349 source/evidence
archive manifest entries were verified before development. Existing art
and animation assets, game identity, player saves, combat and council
policies are preserved. This is an isolated prototype-quality refinement,
not a production or stage-gate approval.

## What changed

The village ledger displays actual, measured resource gains and uses for
the current day and previous recorded day separately. No extrapolated or
fabricated rates are presented. All authoritative resource changes pass
through the capped credit/debit functions: existing farm/lumber/quarry
production, baking, wood sales, construction/upgrade costs, construction
refunds, emergency relief, daily resident meals, migration supplies,
raid losses and rewards, milestone rewards, and supply commissions.
Production and trade counters are tracked separately; clipped or blocked
production contributes zero. Outgoing-day meals are counted in that day,
and migration occurs in the new day. The UI reports the previous actual
meal count, current and previous trade earnings, and stock reserve for the
next resident meal. Low food, low grain, depleted building materials,
and recorded prior-day food decline are shown only when the corresponding
measured conditions hold.

The People drawer separates next-job forecast from actual assigned
resident jobs and currently on-task, walking, resting or other states.
The same autonomous job planner still allocates work and guard shifts.

A bounded optional market commission becomes available after founding the
hamlet and completing a market. Dispatch costs exactly 6 food and 4 wood
and earns exactly 12 coins, with a three-day cooldown. It requires at least
two daily resident meals remaining after dispatch, enough wood/food, and
free coin storage. The commission is independent of existing automatic
market exports; no extra worker, free resource, new artwork or artificial
progression requirement is introduced. It offers a deliberate opportunity
cost (ship supplies for coin or retain them for building/growth) without
changing the approved primary milestone checklist. Localized UI shows
cost/reward, unavailability reason, actual outcome and next offered day.

## Save compatibility and independent review repairs

The three economy extension fields are persisted atomically in the existing
version-1 format. A genuine old save lacking all three starts its ledger at
the exact current inventory/time and is labeled partial even at clock zero;
no prior-day history is invented. Incomplete extensions, malformed
counts, invented net inventory, future cooldown, prior-day meal mismatches,
and cooldown resets inconsistent with recorded supply-delivery events
are rejected before any live state changes. Current inventory must reconcile
to its opening balance plus gains less uses; previous closing must equal
current opening. Opening counters are normalized on valid JSON restore.
Current-day meal counter must be zero (meals posted only at rollover);
prior meals must equal the actual completed-day feed report. Production
cannot report coins, and trade must not exceed recorded coin income.
This provides structural and conservation checks, not cryptographic
anti-cheat against arbitrary coordinated offline save manipulation.

## Actual evidence

Three seeded villages (7/23/47) achieved the existing hamlet by genuine
construction, production and raid defense, completed actual market and
quarry, and delivered a supply commission from earned supplies. All paid
6 food +4 wood for +12 coins. Daily cooldown prevented immediate repeat,
and each village dispatched a second real order exactly on day 7. The
independent probe reconciles every stock delta on every tick, including
daily rollover meals, costs, refunds, real relief and raid loss/reward.
Seed 7 on day 6 recorded food +6/−8, wood +20/−20, stone +5/−0,
grain +6/−6, and coins +27/−1; six actual residents fed, 27 coins
actually earned in trade. Seed 23 recorded food +6/−8, wood +18/−22,
stone +5/−0, grain +6/−6, coins +30/−1, and six fed; seed 47 matched
seed 7. Day 7 began with day 6's exact closing inventory. The second
commission recorded food −6, wood −4, coins +12 in this new day, and
trade earnings +12. No mocked income or production quantities.

Tests check exact JSON state+continued deterministic play, true legacy
partial records, same-day duplicate rejection, reserve/cap constraints,
twelve distinct malformed/cooldown/ledger tamper shapes atomically rejected
per seed, actual current assignment/forecast divergence until the next
tick, and all living worker states counted. Boundary fixtures for low stock
and capped coin storage explicitly adjust their synthetic ledger in/out
counters and are labeled test fixtures; the primary economy results use
only actual earned gameplay.

Native Godot touch evidence uses the existing authenticated loopback-only
Xorg renderer at 1280x720 and 1600x900, not Android. The initial 1600x900
test used pre-scaling input coordinates, which opened the wrong drawer;
the test was corrected to the studio's existing screen-transform helper
and re-run. Actual render captures show the workforce, measured ledger,
successful paid commission and cooldown, and localized Spanish controls.

Final validated results: **4,420 full source checks, zero failures** (2,650
existing plus 1,770 economy). The two secure native viewports passed
**1,779 checks each**, eight actual screenshots total. Only the host
llvmpipe VSync capability warning remained; the earlier test scene
ObjectDB teardown warning was corrected by orderly audio stop and frame
cleanup. No Android or physical device performance claims.

## Remaining gaps

This is a useful economic decision and forecasting pilot, not a complete
economy. Additional trade variety, resident specialization, richer
long-term progression and multiple tactical defenses remain independent
future work. Owner exact art approval, human playtest, Android device and
physical performance, accessibility, final production signing and release
requirements remain outstanding. No commercial quality or release score
is asserted from these source/native tests.
