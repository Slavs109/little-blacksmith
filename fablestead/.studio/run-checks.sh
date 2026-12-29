#!/usr/bin/env bash
# Studio-native test runner. Does not build, sign, publish or modify user saves.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="${GODOT_BIN:-godot}"
OUT="${FABLESTEAD_TEST_OUT:-$(mktemp -d)}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
export FABLESTEAD_V1_SIM="$ROOT/tests/fixtures/v01-sim.json"
export FABLESTEAD_V1_SLOT="$ROOT/tests/fixtures/v01-slot.json"
export FABLESTEAD_FIXTURES_DIR="$ROOT/tests/fixtures"
python3 "$ROOT/.studio/resource-router.py" --root "$ROOT" --check
python3 "$ROOT/.studio/check-adoption.py"
cd "$ROOT"
run_isolated() {
    local test="$1"; shift
    local d; if [[ "$test" == persona_test ]]; then
        d="$(mktemp -d "$OUT/fablestead-persona-review.XXXXXX")"
    elif [[ "$test" == ui_onboarding_pilot_test ]]; then
        d="$(mktemp -d "$OUT/fablestead-onboarding.XXXXXX")"
    elif [[ "$test" == ui_paper_pilot_test ]]; then
        d="$(mktemp -d "$OUT/fablestead-ui-review.XXXXXX")"
    else
        d="$(mktemp -d "$OUT/$test.XXXXXX")"
    fi
    mkdir -p "$d"/{data,config,cache}
    PAPER_CANDIDATE=1 FABLE_FULLSCREEN_EXPECT_FULL=1 XDG_DATA_HOME="$d/data" XDG_CONFIG_HOME="$d/config" XDG_CACHE_HOME="$d/cache" "$GODOT" "$@" >"$d/run.log" 2>&1 || { tail -80 "$d/run.log"; return 1; }
    # Godot sometimes returns zero on script error: detect engine script errors, not merely exit code.
    if grep -Eq 'SCRIPT ERROR:|Parse Error:|^FAIL[: ]' "$d/run.log"; then tail -80 "$d/run.log"; return 1; fi
    tail -2 "$d/run.log"
}
run_isolated import --headless --editor --path "$ROOT" --import
for t in sim_test founding_test audio_test ui_scene_test ui_founding_test legacy_ui_migration; do
    run_isolated "$t" --headless --path "$ROOT" --fixed-fps 60 --script "res://tests/$t.gd"
done
if [[ -f "$ROOT/tests/assets_validation.gd" && -f "$ROOT/assets/studio/manifest.json" ]]; then
    run_isolated assets_validation --headless --path "$ROOT" --fixed-fps 60 --script res://tests/assets_validation.gd
fi
for t in "$ROOT"/tests/*_pilot_test.gd "$ROOT"/tests/persona_test.gd "$ROOT"/tests/environment_lookdev_test.gd "$ROOT"/tests/fullscreen_camera_test.gd "$ROOT"/tests/budget_policy_test.gd; do
    [[ -f "$t" ]] || continue
    run_isolated "$(basename "$t" .gd)" --headless --path "$ROOT" --fixed-fps 60 --script "$t"
done
printf 'Native source checks passed; logs: %s\n' "$OUT"
printf 'Android device, Maestro, installed visual and performance review not executed by this script.\n'
