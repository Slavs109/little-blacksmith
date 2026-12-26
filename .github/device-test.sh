#!/usr/bin/env bash
set -euo pipefail
# Dismiss leftover system ANR dialogs after Maestro. App ANRs remain failures.
for _ in 1 2 3 4 5; do
  focus="$(adb shell dumpsys window | grep -m1 mCurrentFocus | tr -d '\r' || true)"
  [[ "$focus" == *"Not Responding"* ]] || exit 0
  if [[ "$focus" == *"littleblacksmith"* ]]; then
    echo "Crownfall stopped responding"
    exit 1
  fi
  adb shell input tap 540 1350 || true
  sleep 2
done
