#!/bin/bash
# Redraws the app icon and the DMG window's art from the SwiftUI in
# lastcard/Design/AppIconView.swift and scripts/art/main.swift.
set -euo pipefail
cd "$(dirname "$0")/.."

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/pile.iconset"

swiftc -swift-version 5 -o "$work/art" \
  scripts/art/main.swift lastcard/Design/{AppIconView,CardViews,Theme}.swift lastcard/Game/Cards.swift
"$work/art" lastcard/Assets.xcassets/AppIcon.appiconset "$work"

iconutil -c icns "$work/pile.iconset" -o scripts/dmg/pile.icns
tiffutil -cathidpicheck "$work/background.png" "$work/background@2x.png" -out scripts/dmg/background.tiff
