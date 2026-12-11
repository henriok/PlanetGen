#!/bin/zsh
# Renders the phase 0 review shots with GPU timings into builds/demo-shots.
set -euo pipefail
ROOT="${0:A:h:h}"
cd "$ROOT/Packages/PlanetKit"
swift build -c release --product planet-shots 2>&1 | grep -E "error:" || true
cd "$ROOT"
mkdir -p builds/demo-shots
Packages/PlanetKit/.build/release/planet-shots builds/demo-shots "${1:-2560}" "${2:-1600}" | tee builds/demo-shots/timings.txt
swift scripts/shot-stats.swift builds/demo-shots/*.png
