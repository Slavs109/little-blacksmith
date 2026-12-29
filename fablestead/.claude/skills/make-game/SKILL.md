---
name: make-game
description: Take a new or existing game through the studio's stage gates. Use when asked to create, continue, overhaul or release a game.
---
# Make a game

1. Read `docs/game-workflow.md` and `templates/GAME_WORKFLOW.json` in android-build-tools.
2. In the game repository run `game-workflow.py status` (`init` if there is no state file).
3. Work only on the CURRENT stage. Do not start the work of a later one.
4. Produce real evidence, record it, then run `check` and `pass`. Commit the state file with the evidence.
5. At an approval stage, give the owner a build or captures to judge and stop. Record `approve` only with words they actually said about this stage.
6. Never write evidence for tests, playtests or reviews that did not happen. A blocked stage is reported as blocked.

Follow AGENTS.md for reuse, licensing, signing and release rules.
