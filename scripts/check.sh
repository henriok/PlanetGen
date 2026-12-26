#!/bin/zsh
# Full local check: PlanetKit and app unit tests, regression shots, dev
# build and the app self-test through the built bundle.
# Usage: scripts/check.sh
set -euo pipefail
ROOT="${0:A:h:h}"
# PlanetKit checkout: PLANETKIT_DIR, default ../PlanetKit next to this repo
# (git clone https://github.com/henriok/PlanetKit.git).
KIT="${PLANETKIT_DIR:-${ROOT:h}/PlanetKit}"
[[ -f "$KIT/Package.swift" ]] || { print -u2 "PlanetKit not found at $KIT; clone it or set PLANETKIT_DIR"; exit 66; }
cd "$ROOT"
print "== Unit tests"
(cd "$KIT" && swift test 2>&1 | grep -E "error:|✘|passed|failed")
print "== App unit tests"
xcodegen generate --quiet
xcodebuild -quiet test -project PlanetGen.xcodeproj -scheme PlanetGen -derivedDataPath builds/test CODE_SIGN_IDENTITY=- 2>&1 \
  | grep -E "error:|failed|recorded an issue" && exit 1 || print "App unit tests passed"
print "== Regression shots"
zsh scripts/regression-shots.sh
print "== Dev build"
zsh scripts/build-dev.sh
print "== App self-test"
zsh scripts/app-selftest.sh builds/dev/PlanetGen.app
print "All checks passed"
