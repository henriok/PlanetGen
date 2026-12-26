#!/bin/zsh
# Publishes a release built by build-release.sh (NOTARIZE=1): git tag, GitHub
# release with the zip, then the signed Sparkle feed on gh-pages. Needs one
# 1Password approval (GitHub token and Sparkle key, both op:// references).
# Usage: [PRERELEASE=1] scripts/publish-release.sh <version> <build-number>
set -euo pipefail
ROOT="${0:A:h:h}"
cd "$ROOT"
VERSION="${1:?usage: publish-release.sh <version> <build-number>}"
BUILD="${2:?missing build number}"
DEST="builds/releases/$VERSION"
ZIP="$DEST/PlanetGen-$VERSION.zip"
NOTES="release-notes/$VERSION.md"
UK="$DEST/DerivedData/SourcePackages/checkouts/UpgradeKit/scripts"
PAGES="${PAGES_DIR:-/tmp/planetgen-pages}"
[[ -f "$ZIP" && -f "$NOTES" ]] || { print -u2 "Missing $ZIP or $NOTES"; exit 66; }
[[ -z "$(git status --porcelain)" ]] || { print -u2 "Working tree not clean"; exit 1; }
[[ -d "$PAGES/.git" ]] || git clone -q -b gh-pages https://github.com/henriok/PlanetGen.git "$PAGES"
git -C "$PAGES" pull -q

ENV="$(mktemp -t planetgen-gh).env"
trap 'rm -f "$ENV"' EXIT
print 'GH_TOKEN="op://Private/GitHub henriok PlanetGen/credential"' > "$ENV"
FLAGS=()
[[ "${PRERELEASE:-0}" == 1 ]] && FLAGS=(--prerelease)
TITLE="PlanetGen $VERSION"
[[ "${PRERELEASE:-0}" == 1 ]] && TITLE="$TITLE (beta)"

op run --account my.1password.com --env-file="$ENV" -- zsh -c '
set -euo pipefail
git rev-parse -q --verify "refs/tags/v$1" >/dev/null || git tag "v$1"
git push -q origin "v$1"
gh release view "v$1" -R henriok/PlanetGen >/dev/null 2>&1 \
  || gh release create "v$1" -R henriok/PlanetGen --title "$4" ${=5} --notes-file "$3" "$2"
curl -sfIL "https://github.com/henriok/PlanetGen/releases/download/v$1/PlanetGen-$1.zip" >/dev/null
DERIVED_DATA="$7" zsh "$6/make-appcast.sh" "$2" "$8"
zsh "$6/publish.sh" "$8" "$9"
' _ "$VERSION" "$ZIP" "$NOTES" "$TITLE" "${FLAGS[*]:-}" "$UK" "$DEST/DerivedData" "$PAGES" "$BUILD"
print "Published PlanetGen $VERSION ($BUILD)"
