#!/bin/bash
# Builds a universal LastCard.app and packs it into dist/LastCard.dmg.
#
# Default: ad-hoc signed. Needs no certificate, so it runs on any Mac and in CI,
# but macOS asks people to approve the app in Privacy & Security on first launch.
#
# NOTARIZE=1: signed with your Developer ID, notarized by Apple and stapled, so it
# opens with no warning. Needs the "Developer ID Application" certificate in your
# keychain (SIGNING_KEYCHAIN picks another keychain) and notary credentials, either
#   NOTARY_PROFILE=<name>   from `xcrun notarytool store-credentials <name>`, or
#   NOTARY_KEY_PATH, NOTARY_KEY_ID, NOTARY_ISSUER_ID   for an App Store Connect API key.
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${VERSION:-}"
BUILD="${BUILD:-}"
NOTARIZE="${NOTARIZE:-0}"
TEAM_ID="${TEAM_ID:-FHPWA8HM3L}"
IDENTITY="${SIGN_IDENTITY:-Developer ID Application}"
KEYCHAIN="${SIGNING_KEYCHAIN:-}"

derived=build/DerivedData
app="$derived/Build/Products/Release/LastCard.app"
settings=(ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO)
[ -n "$VERSION" ] && settings+=("MARKETING_VERSION=$VERSION")
[ -n "$BUILD" ] && settings+=("CURRENT_PROJECT_VERSION=$BUILD")

keychain_flag=()
[ -n "$KEYCHAIN" ] && keychain_flag=(--keychain "$KEYCHAIN")

if [ "$NOTARIZE" = 1 ]; then
  if [ -n "${NOTARY_PROFILE:-}" ]; then
    notary=(--keychain-profile "$NOTARY_PROFILE")
  else
    notary=(--key "$NOTARY_KEY_PATH" --key-id "$NOTARY_KEY_ID" --issuer "$NOTARY_ISSUER_ID")
  fi
  # Developer ID, hardened runtime, secure timestamp, and no debug entitlement:
  # what notarization asks for.
  settings+=(
    CODE_SIGN_STYLE=Manual
    "CODE_SIGN_IDENTITY=$IDENTITY"
    "DEVELOPMENT_TEAM=$TEAM_ID"
    CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO
    ENABLE_HARDENED_RUNTIME=YES
    "OTHER_CODE_SIGN_FLAGS=--timestamp${KEYCHAIN:+ --keychain $KEYCHAIN}"
  )
else
  settings+=(CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=)
fi

notarize() {
  local file=$1
  echo "Sending $file to Apple's notary service…"
  local out
  out=$(xcrun notarytool submit "$file" "${notary[@]}" --wait --timeout 30m --output-format json)
  echo "$out"
  local status id
  status=$(python3 -c 'import json,sys; print(json.load(sys.stdin).get("status","unknown"))' <<<"$out" || echo unknown)
  id=$(python3 -c 'import json,sys; print(json.load(sys.stdin).get("id",""))' <<<"$out" || echo "")
  if [ "$status" != "Accepted" ]; then
    echo "Notarization finished as: $status"
    [ -n "$id" ] && xcrun notarytool log "$id" "${notary[@]}" || true
    exit 1
  fi
}

xcodebuild build \
  -project lastcard.xcodeproj \
  -scheme LastCard \
  -configuration Release \
  -destination 'generic/platform=macOS' \
  -derivedDataPath "$derived" \
  "${settings[@]}"

codesign --verify --strict --verbose=2 "$app"
codesign -d --entitlements - "$app"
lipo -archs "$app/Contents/MacOS/LastCard"

if [ "$NOTARIZE" = 1 ]; then
  ditto -c -k --keepParent "$app" build/LastCard-notarize.zip
  notarize build/LastCard-notarize.zip
  xcrun stapler staple "$app"
fi

rm -rf dist
mkdir -p dist/dmg
cp -R "$app" dist/dmg/
# Applications looks like a pile of cards. An alias, because a symlink can't have its own icon.
osascript -l JavaScript scripts/dmg/make-alias.js /Applications dist/dmg/Applications
osascript -l JavaScript scripts/dmg/set-icon.js dist/dmg/Applications scripts/dmg/pile.icns
mkdir dist/dmg/.background
cp scripts/dmg/background.tiff dist/dmg/.background/
cp scripts/dmg/DS_Store dist/dmg/.DS_Store
hdiutil create -volname "Last Card" -srcfolder dist/dmg -ov -format UDZO dist/LastCard.dmg
rm -rf dist/dmg

if [ "$NOTARIZE" = 1 ]; then
  codesign --sign "$IDENTITY" --timestamp "${keychain_flag[@]+"${keychain_flag[@]}"}" dist/LastCard.dmg
  notarize dist/LastCard.dmg
  xcrun stapler staple dist/LastCard.dmg
  spctl --assess --type open --context context:primary-signature --verbose=2 dist/LastCard.dmg
  spctl --assess --type execute --verbose=2 "$app"
fi
ls -lh dist
