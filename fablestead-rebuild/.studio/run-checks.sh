#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="${FABLESTEAD_TEST_OUT:-$(mktemp -d)}"
mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"
GODOT="${GODOT_BIN:-godot}"
cd "$ROOT"
python3 .studio/resource-router.py --check
run() {
 local name="$1";shift
 local d;d="$(mktemp -d "$OUT/fablestead-rebuild-$name.XXXXXX")";mkdir -p "$d"/{data,config,cache}
 XDG_DATA_HOME="$d/data" XDG_CONFIG_HOME="$d/config" XDG_CACHE_HOME="$d/cache" "$GODOT" "$@" >"$d/run.log" 2>&1 || { tail -80 "$d/run.log";return 1; }
 if grep -Eq 'SCRIPT ERROR:|Parse Error:|^FAIL[: ]' "$d/run.log";then tail -80 "$d/run.log";return 1;fi
 tail -3 "$d/run.log"
}
run import --headless --editor --path "$ROOT" --import
for t in "$ROOT"/tests/*_test.gd;do
 [[ -f "$t" ]] || continue
 run "$(basename "$t" .gd)" --headless --path "$ROOT" --fixed-fps 60 --script "$t"
done
echo "Native source checks passed; Android installation and human gameplay gates not included."
