#!/bin/bash
# Builds a universal, ad-hoc signed LastCard.app and packs it into dist/LastCard.dmg.
# Ad-hoc signing needs no Apple Developer certificate, so this runs on any Mac and in CI.
# For a notarized build, archive from Xcode with your team instead.
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${VERSION:-}"
BUILD="${BUILD:-}"
derived=build/DerivedData
extra=()
[ -n "$VERSION" ] && extra+=("MARKETING_VERSION=$VERSION")
[ -n "$BUILD" ] && extra+=("CURRENT_PROJECT_VERSION=$BUILD")

xcodebuild build \
  -project lastcard.xcodeproj \
  -scheme LastCard \
  -configuration Release \
  -destination 'generic/platform=macOS' \
  -derivedDataPath "$derived" \
  ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO \
  CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= \
  "${extra[@]+"${extra[@]}"}"

app="$derived/Build/Products/Release/LastCard.app"
codesign --verify --verbose "$app"
lipo -archs "$app/Contents/MacOS/LastCard"

rm -rf dist
mkdir -p dist/dmg
cp -R "$app" dist/dmg/
ln -s /Applications dist/dmg/Applications
hdiutil create -volname "Last Card" -srcfolder dist/dmg -ov -format UDZO dist/LastCard.dmg
rm -rf dist/dmg
ls -lh dist
