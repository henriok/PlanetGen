#!/bin/zsh
# Development build (Debug, optimised Swift, ad hoc signing) into builds/dev.
# Debug skips the hardened runtime so the ad hoc app may load Sparkle.
# Distribution builds use archive + Developer ID export instead.
set -euo pipefail
ROOT="${0:A:h:h}"
cd "$ROOT"
xcodegen generate --quiet
LOG="$(mktemp)"
if ! xcodebuild -project PlanetGen.xcodeproj -scheme PlanetGen -configuration Debug \
  -derivedDataPath builds/DerivedData \
  SWIFT_OPTIMIZATION_LEVEL=-O MTL_ENABLE_DEBUG_INFO=NO \
  CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= \
  build >"$LOG" 2>&1; then
  grep -E "error:" "$LOG" >&2 || tail -30 "$LOG" >&2
  print -u2 "Build failed (full log: $LOG)"; exit 1
fi
rm -f "$LOG"
mkdir -p builds/dev
rm -rf builds/dev/PlanetGen.app
ditto builds/DerivedData/Build/Products/Debug/PlanetGen.app builds/dev/PlanetGen.app
echo "Built $ROOT/builds/dev/PlanetGen.app"
