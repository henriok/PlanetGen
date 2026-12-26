#!/bin/zsh
# Archive, export with Developer ID (hardened runtime) and verify a release
# build into builds/releases/<version>/. NOTARIZE=1 also notarises, staples
# and produces the distribution zip.
# Usage: [VERSION=0.1.0] [BUILD_NUMBER=1] [NOTARIZE=1] [NOTARY_PROFILE=notary] scripts/build-release.sh
set -euo pipefail
ROOT="${0:A:h:h}"
cd "$ROOT"
plist_version() { awk -v k="$1:" '$1 == k { gsub(/"/, "", $2); print $2 }' project.yml; }
VERSION="${VERSION:-$(plist_version MARKETING_VERSION)}"
MARKETING="${VERSION%%-*}"
BUILD_NUMBER="${BUILD_NUMBER:-$(plist_version CURRENT_PROJECT_VERSION)}"
PROFILE="${NOTARY_PROFILE:-notary}"
TEAM="ZB7365UQBS"
DEST="$ROOT/builds/releases/$VERSION"
ARCHIVE="$DEST/PlanetGen.xcarchive"
APP="$DEST/export/PlanetGen.app"

rm -rf "$DEST"
mkdir -p "$DEST"
xcodegen generate --quiet
# Unit tests first (#48): a release never ships with failing app logic.
xcodebuild -quiet test -project PlanetGen.xcodeproj -scheme PlanetGen \
  -derivedDataPath "$DEST/TestData" CODE_SIGN_IDENTITY=- 2>&1 | grep -E "error:|failed|recorded an issue" && { print -u2 "Unit tests failed"; exit 1; } || true
xcodebuild -quiet -project PlanetGen.xcodeproj -scheme PlanetGen \
  -configuration Release -destination 'generic/platform=macOS' \
  -derivedDataPath "$DEST/DerivedData" -archivePath "$ARCHIVE" \
  MARKETING_VERSION="$MARKETING" CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
  DEVELOPMENT_TEAM="$TEAM" CODE_SIGN_STYLE=Manual \
  CODE_SIGN_IDENTITY="Developer ID Application: Stendahls.net AB ($TEAM)" \
  ENABLE_HARDENED_RUNTIME=YES CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO OTHER_CODE_SIGN_FLAGS='--timestamp' \
  archive
xcodebuild -quiet -exportArchive -archivePath "$ARCHIVE" \
  -exportPath "$DEST/export" -exportOptionsPlist scripts/export-options.plist

# Signature checks: Developer ID on app and every Sparkle helper, hardened
# runtime, no debug entitlement, expected version.
codesign --verify --deep --strict "$APP"
FW="$APP/Contents/Frameworks/Sparkle.framework"
for item in "$APP" "$FW" "$FW/Versions/B/Autoupdate" "$FW/Versions/B/Updater.app" \
            "$FW/Versions/B/XPCServices/Downloader.xpc" "$FW/Versions/B/XPCServices/Installer.xpc"; do
  sig="$(codesign -dv "$item" 2>&1)"
  [[ "$sig" == *"TeamIdentifier=$TEAM"* ]] || { print -u2 "Wrong team: $item"; exit 1; }
done
[[ "$(codesign -dv "$APP" 2>&1)" == *"(runtime)"* ]] || { print -u2 "Hardened runtime missing"; exit 1; }
if codesign -d --entitlements - --xml "$APP" 2>/dev/null | grep -q get-task-allow; then
  print -u2 "get-task-allow present"; exit 1
fi
[[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")" == "$MARKETING" ]]
[[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP/Contents/Info.plist")" == "$BUILD_NUMBER" ]]
# Sparkle: the feed and public key must be baked into the release build.
plist() { /usr/libexec/PlistBuddy -c "Print :$1" "$APP/Contents/Info.plist"; }
[[ "$(plist SUFeedURL)" == "https://henriok.github.io/PlanetGen/updates/appcast.xml" ]] \
  || { print -u2 "Unexpected SUFeedURL"; exit 1; }
[[ "$(plist SUPublicEDKey)" =~ '^[A-Za-z0-9+/]{43}=$' ]] || { print -u2 "SUPublicEDKey missing or invalid"; exit 1; }
UK="$DEST/DerivedData/SourcePackages/checkouts/UpgradeKit/scripts"
zsh "$UK/check-sparkle-signatures.sh" "$APP" "$TEAM"

# Launch check: the self-test renders through the signed binary, so dyld
# library validation and runtime shader compilation are exercised; it also
# compares every view with its golden image (Tests/Golden) and fails on a
# visual regression.
zsh scripts/app-selftest.sh "$APP" "$DEST/selftest"
print "Signed release build: $APP"

[[ "${NOTARIZE:-0}" == 1 ]] || exit 0
ditto -c -k --norsrc --keepParent "$APP" "$DEST/notarization.zip"
xcrun notarytool submit "$DEST/notarization.zip" --keychain-profile "$PROFILE" \
  --wait --output-format json > "$DEST/notarization.json"
python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print("Notarization:",d.get("status"),"Submission:",d.get("id")); assert d.get("status") == "Accepted", "Rejected; run: xcrun notarytool log <id>"' "$DEST/notarization.json"
xcrun stapler staple "$APP"
xcrun stapler validate "$APP"
spctl --assess --type execute --verbose=2 "$APP"
# --norsrc keeps AppleDouble (._*) entries out; they break the signature when unpacked with unzip.
ZIP="$DEST/PlanetGen-$VERSION.zip"
ditto -c -k --norsrc --keepParent "$APP" "$ZIP"
# Unpack and re-check the archive exactly as a user receives it.
CHECK="$DEST/zip-check"
rm -rf "$CHECK" && mkdir -p "$CHECK" && ditto -x -k "$ZIP" "$CHECK"
codesign --verify --deep --strict "$CHECK/PlanetGen.app"
xcrun stapler validate -q "$CHECK/PlanetGen.app"
spctl --assess --type execute "$CHECK/PlanetGen.app"
if unzip -l "$ZIP" | grep -qE '__MACOSX|/\._'; then print -u2 "AppleDouble entries in $ZIP"; exit 1; fi
rm -rf "$CHECK"
shasum -a 256 "$ZIP"
print "Notarised release archive: $ZIP"
