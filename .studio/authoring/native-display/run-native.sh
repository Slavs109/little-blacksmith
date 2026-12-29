#!/usr/bin/env bash
# Local-only, cookie-authenticated native Xorg renderer for isolated QA.
# Does not provide Android/emulator results; never expose display externally.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
project="$(realpath "${1:?project path}")"
out="$(realpath -m "${2:?evidence directory}")"
number="${3:-94}"
[[ "$number" =~ ^[0-9]+$ && "$number" -ge 90 && "$number" -le 99 ]]
mkdir -p "$out"; [[ ! -e "$out/xorg.auth" ]]
umask 077
auth="$out/xorg.auth"; touch "$auth"
xauth -f "$auth" add "127.0.0.1:$number" MIT-MAGIC-COOKIE-1 "$(mcookie)"
gcc -shared -fPIC -O2 "$here/xorg-loopback-only.c" -o "$out/xorg-loopback-only.so" -ldl
LD_PRELOAD="$out/xorg-loopback-only.so" Xorg ":$number" -config "$here/xorg.conf" -logfile "$out/xorg.log" -listen tcp -nolisten local -nolisten unix -noreset -auth "$auth" >"$out/xorg.stdout" 2>&1 &
pid=$!
trap 'kill "$pid" 2>/dev/null || true; rm -f "$auth"' EXIT
sleep 2; kill -0 "$pid"
python - "$number" <<'PY' >"$out/loopback-verification.txt"
import sys
port=f'{6000+int(sys.argv[1]):04X}'
listeners=[]
for path,expected in [('/proc/net/tcp','0100007F'),('/proc/net/tcp6','00000000000000000000000001000000')]:
 try:
  for line in open(path).read().splitlines()[1:]:
   fields=line.split();host,p=fields[1].split(':')
   if p==port and fields[3]=='0A':
    assert host==expected,(path,host,p);listeners.append((path,host,p))
 except FileNotFoundError:pass
assert listeners,'No verified local display listener'
print(listeners)
PY
if DISPLAY="127.0.0.1:$number" XAUTHORITY=/dev/null timeout 5 xdpyinfo >/dev/null 2>&1;then echo 'Unauthorized X access unexpectedly succeeded'; exit 1;fi
DISPLAY="127.0.0.1:$number" XAUTHORITY="$auth" timeout 10 xdpyinfo >/dev/null
echo 'Authenticated display verified; unauthenticated rejected' >>"$out/loopback-verification.txt"
for size in 1280x720 1600x900;do
 for test in economy_ledger_test profession_visual_test council_policy_test construction_visual_test ui_rebuild_test recovery_ui_test;do
  d="$out/fablestead-rebuild-$size-$test";mkdir -p "$d"/{data,config,cache,shots}
  DISPLAY="127.0.0.1:$number" XAUTHORITY="$auth" LIBGL_ALWAYS_SOFTWARE=1 XDG_DATA_HOME="$d/data" XDG_CONFIG_HOME="$d/config" XDG_CACHE_HOME="$d/cache" REBUILD_UI_SHOTS="$d/shots" FABLESTEAD_PROFESSION_SHOTS="$d/shots" FABLESTEAD_CONSTRUCTION_SHOTS="$d/shots" REBUILD_RECOVERY_SHOTS="$d/shots" godot --audio-driver Dummy --path "$project" --resolution "$size" --rendering-method gl_compatibility --fixed-fps 60 --script "res://tests/$test.gd" >"$d/run.log" 2>&1
  if grep -Eq 'SCRIPT ERROR:|Parse Error:|^FAIL[: ]' "$d/run.log";then tail -60 "$d/run.log";exit 1;fi
  tail -2 "$d/run.log"
 done
done
