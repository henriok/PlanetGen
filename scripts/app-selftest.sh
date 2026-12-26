#!/bin/zsh
# Runs the app's headless self-test against a built PlanetGen.app and fails if
# the app does not launch, a view fails to render, or GPU time breaks the
# 30 fps floor (33.3 ms) at the adaptive views' lowest scale (1280x800 for a
# 2560x1600 view; full-resolution times are reported as "info" lines).
# FPS_FLOOR_MS overrides the GPU limit per frame.
# Usage: [FPS_FLOOR_MS=33.3] [GOLDEN_UPDATE=1] scripts/app-selftest.sh <PlanetGen.app> [output-dir]
set -euo pipefail
APP="${1:?usage: app-selftest.sh <PlanetGen.app> [output-dir]}"
OUT="${2:-${0:A:h:h}/builds/selftest}"
rm -rf "$OUT" && mkdir -p "$OUT"
# Galaxy Simulator's old Sol file from PlanetKit's tests (shared-format check);
# taken from the resolved package checkout, or PLANETKIT_DIR.
ROOT="${0:A:h:h}"
for kit in "${PLANETKIT_DIR:-}" "$ROOT/builds/DerivedData/SourcePackages/checkouts/PlanetKit" "${APP:A:h:h:h}/DerivedData/SourcePackages/checkouts/PlanetKit"; do
  f="$kit/Tests/PlanetForgeTests/Fixtures/galaxysimulator-sol.json"
  [[ -n "$kit" && -f "$f" ]] && { export PLANETGEN_GS_LEGACY_FIXTURE="$f"; break; }
done
# Frozen files from every format version (#42); they must keep opening.
export PLANETGEN_FIXTURES="$ROOT/Tests/Fixtures"
# Golden images of every view (#48), compared with PlanetKit's ImageDiff.
# GOLDEN_UPDATE=1 writes new references after an intended visual change.
export PLANETGEN_GOLDEN="$ROOT/Tests/Golden"
[[ "${GOLDEN_UPDATE:-0}" == 1 ]] && export PLANETGEN_GOLDEN_UPDATE=1
PLANETGEN_SELFTEST="$OUT" "$APP/Contents/MacOS/PlanetGen" >"$OUT/stdout.log" 2>&1 || {
  print -u2 "Self-test: app exited with status $? (see $OUT/stdout.log)"; exit 1
}
REPORT="$OUT/report.txt"
[[ -s "$REPORT" ]] || { print -u2 "Self-test: no report written"; exit 1; }
cat "$REPORT"
awk -v floor="${FPS_FLOOR_MS:-33.3}" '
  /^info / { next }
  !/gpu=/ { print "Self-test failed: " $0 > "/dev/stderr"; bad = 1; next }
  { match($0, /gpu=[0-9.]+/); ms = substr($0, RSTART + 4, RLENGTH - 4) + 0
    if (ms > floor + 0) { print "Below fps floor (" floor " ms): " $0 > "/dev/stderr"; bad = 1 } }
  END { exit bad }
' "$REPORT"
# Reduce Motion (#47): the same accessibility checks with the setting on.
PLANETGEN_REDUCE_MOTION=1 PLANETGEN_A11YTEST="$OUT/reduce-motion.txt" "$APP/Contents/MacOS/PlanetGen" >>"$OUT/stdout.log" 2>&1 || true
[[ -f "$OUT/reduce-motion.txt" ]] || { print -u2 "Reduce Motion check: no report"; exit 1; }
[[ -s "$OUT/reduce-motion.txt" ]] && { print -u2 "Reduce Motion check failed:"; cat "$OUT/reduce-motion.txt" >&2; exit 1; }
for png in "$OUT"/*.png(N); do [[ -s "$png" ]] || { print -u2 "Empty image: $png"; exit 1; }; done
print "Self-test passed"
