# Fablestead prototype

A high-fantasy isometric village simulation, separate from Little Blacksmith and Crownfall. Approved concept focuses on autonomous named villagers, policy governance, seasons, configurable economy and eventual kingdom scale. The 0.6 prototype starts at a founding camp and tests building a small village, not a complete game.

Open this project directory with Godot 4.8 and run the scene. Use pause / 1× / 4×, select a resident, inspect family, adjust ration/tax/priority policies, trade at the market, choose economy and difficulty at new seed, and use the three local save slots. Pan and pinch the map; tap a plot to build, upgrade homes and farms, connect roads and mill, manage seasonal choices, discover woodland and claim milestones. Prepare for winter.

The separate Android preview package is com.slavs109.fablestead. Stable internal test signer; version code 6. No ads/network dependencies. This build is not a commercial release. Prototype art is private owner-supplied draft material pending redistribution clearance; the public code project can run using labelled original geometry fallback when draft sprites are absent. The owner-only prototype source bundle includes the exact draft sprites and provenance. Fonts Lato and Lora are SIL OFL 1.1 with licenses. No signing secrets in the repo.

See GAME_DESIGN.md and TEST_REPORT.md for actual verified scope and limitations, and docs/REFERENCE_REVIEW.md for original development targets.

## Studio standards
Run `python3 .studio/resource-router.py --check` and `bash .studio/run-checks.sh` from this directory. See docs/STUDIO_ADOPTION.md. Prototype stage awaits human playtesting and owner approval before vertical-slice production.

0.4 maintains the approved paper-craft sprites while improving terrain materials, paths, trees, decorative details and UI readability. See TEST_REPORT.md and docs/ART_DIRECTION_REVIEW_0_3.md.

0.5 uses the whole screen for the village map. Use the dock or tap a site/citizen to open a contextual panel, close it to return to the uninterrupted world.

0.6 adds civic budget policy and real four-step founding guide, ledger, funding help and visual identity variations.
