#!/bin/zsh
# Full local check, the CI equivalent: unit tests, regression shots, dev
# build and the app self-test through the built bundle.
# Usage: scripts/check.sh
set -euo pipefail
ROOT="${0:A:h:h}"
cd "$ROOT"
print "== Unit tests"
(cd Packages/PlanetKit && swift test 2>&1 | grep -E "error:|✘|passed|failed")
print "== Regression shots"
zsh scripts/regression-shots.sh
print "== Dev build"
zsh scripts/build-dev.sh
print "== App self-test"
zsh scripts/app-selftest.sh builds/dev/PlanGen3.app
print "All checks passed"
