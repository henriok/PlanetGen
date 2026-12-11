#!/bin/zsh
# Renders the demo shots at 640x400 and compares them with the baselines in
# Tests/Baselines. UPDATE=1 replaces the baselines with the new renders.
# Usage: [UPDATE=1] scripts/regression-shots.sh
set -euo pipefail
ROOT="${0:A:h:h}"
cd "$ROOT/Packages/PlanetKit"
swift build -c release --product planet-shots 2>&1 | grep -E "error:" && exit 1 || true
cd "$ROOT"
OUT="builds/regression"
rm -rf "$OUT" && mkdir -p "$OUT"
Packages/PlanetKit/.build/release/planet-shots "$OUT" 640 400 > "$OUT/timings.txt"
if [[ "${UPDATE:-0}" == 1 ]]; then
  mkdir -p Tests/Baselines
  rm -f Tests/Baselines/*.png(N)
  cp "$OUT"/*.png Tests/Baselines/
  print "Baselines updated in Tests/Baselines"
  exit 0
fi
swift scripts/compare-shots.swift Tests/Baselines "$OUT"
