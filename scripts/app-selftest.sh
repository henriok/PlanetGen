#!/bin/zsh
# Runs the app's headless self-test against a built PlanetGen.app and fails if
# the app does not launch, a view fails to render, or GPU time breaks the
# 30 fps floor (33.3 ms) at 2560x1600.
# Usage: scripts/app-selftest.sh <PlanetGen.app> [output-dir]
set -euo pipefail
APP="${1:?usage: app-selftest.sh <PlanetGen.app> [output-dir]}"
OUT="${2:-${0:A:h:h}/builds/selftest}"
rm -rf "$OUT" && mkdir -p "$OUT"
PLANETGEN_SELFTEST="$OUT" "$APP/Contents/MacOS/PlanetGen" >"$OUT/stdout.log" 2>&1 || {
  print -u2 "Self-test: app exited with status $? (see $OUT/stdout.log)"; exit 1
}
REPORT="$OUT/report.txt"
[[ -s "$REPORT" ]] || { print -u2 "Self-test: no report written"; exit 1; }
cat "$REPORT"
awk '
  !/gpu=/ { print "Self-test failed: " $0 > "/dev/stderr"; bad = 1; next }
  { match($0, /gpu=[0-9.]+/); ms = substr($0, RSTART + 4, RLENGTH - 4) + 0
    if (ms > 33.3) { print "Below 30 fps floor: " $0 > "/dev/stderr"; bad = 1 } }
  END { exit bad }
' "$REPORT"
for png in "$OUT"/*.png(N); do [[ -s "$png" ]] || { print -u2 "Empty image: $png"; exit 1; }; done
print "Self-test passed"
