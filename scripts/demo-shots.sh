#!/bin/zsh
# Renders the phase 0 review shots with GPU timings into builds/demo-shots.
set -euo pipefail
ROOT="${0:A:h:h}"
# PlanetKit checkout: PLANETKIT_DIR, default ../PlanetKit next to this repo
# (git clone https://github.com/henriok/PlanetKit.git).
KIT="${PLANETKIT_DIR:-${ROOT:h}/PlanetKit}"
[[ -f "$KIT/Package.swift" ]] || { print -u2 "PlanetKit not found at $KIT; clone it or set PLANETKIT_DIR"; exit 66; }
cd "$KIT"
swift build -c release --product planet-shots 2>&1 | grep -E "error:" || true
cd "$ROOT"
mkdir -p builds/demo-shots
"$KIT/.build/release/planet-shots" builds/demo-shots "${1:-2560}" "${2:-1600}" | tee builds/demo-shots/timings.txt
swift scripts/shot-stats.swift builds/demo-shots/*.png
