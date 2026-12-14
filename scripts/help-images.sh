#!/bin/zsh
# Renders the Help window illustrations through the app's renderer into
# App/Help/Images (bundled as resources). Re-run after visual changes.
# Usage: scripts/help-images.sh [PlanetGen.app]   (default: builds/dev/PlanetGen.app)
set -euo pipefail
ROOT="${0:A:h:h}"
APP="${1:-$ROOT/builds/dev/PlanetGen.app}"
OUT="$ROOT/App/Help/Images"
TMP="$(mktemp -d)"
PLANETGEN_HELPIMAGES="$TMP" "$APP/Contents/MacOS/PlanetGen" >"$TMP/stdout.log" 2>&1
COUNT=$(ls "$TMP"/help-*.jpg 2>/dev/null | wc -l | tr -d ' ')
[[ "$COUNT" -gt 0 ]] || { print -u2 "No images rendered (see $TMP/stdout.log)"; exit 1; }
mkdir -p "$OUT"
rm -f "$OUT"/help-*.jpg(N)
mv "$TMP"/help-*.jpg "$OUT"/
rm -rf "$TMP"
print "Rendered $COUNT help images into $OUT"
