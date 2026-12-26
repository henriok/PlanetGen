#!/bin/zsh
# Shows every view of a built PlanetGen.app in its real window and prints the
# frame rate, adaptive render scale and CPU per view (#43). Uses the window
# size from the last session; maximise it first for a worst case.
# Usage: scripts/live-bench.sh [PlanetGen.app]
set -euo pipefail
APP="${1:-${0:A:h:h}/builds/dev/PlanetGen.app}"
OUT="$(mktemp -t planetgen-livebench)"
PLANETGEN_LIVEBENCH="$OUT" "$APP/Contents/MacOS/PlanetGen" >/dev/null 2>&1
cat "$OUT"
rm -f "$OUT"
