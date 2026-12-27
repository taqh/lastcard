#!/bin/bash
# Lays out the DMG window in Finder and saves the result as scripts/dmg/DS_Store, which
# make-dmg.sh copies into every build. Run it after moving things in DMGBackground.
# Needs dist/LastCard.dmg from make-dmg.sh, and permission to control Finder.
set -euo pipefail
cd "$(dirname "$0")/../.."

volume="/Volumes/Last Card"
[ -e "$volume" ] && { echo "Eject \"Last Card\" first."; exit 1; }
work=$(mktemp -d)
trap 'hdiutil detach -quiet "$volume" 2>/dev/null || true; rm -rf "$work"' EXIT

hdiutil convert -quiet dist/LastCard.dmg -format UDRW -o "$work/layout.dmg"
hdiutil resize -size 60m "$work/layout.dmg"
hdiutil attach -quiet -readwrite -noautoopen "$work/layout.dmg"
rm -f "$volume/.DS_Store"

osascript <<'APPLESCRIPT'
tell application "Finder"
  tell disk "Last Card"
    open
    set theWindow to container window
    set current view of theWindow to icon view
    set toolbar visible of theWindow to false
    set statusbar visible of theWindow to false
    set bounds of theWindow to {200, 120, 1060, 712}
    set theOptions to icon view options of theWindow
    set arrangement of theOptions to not arranged
    set icon size of theOptions to 200
    set text size of theOptions to 13
    set background picture of theOptions to file ".background:background.tiff"
    set position of item "LastCard.app" to {240, 320}
    set position of item "Applications" to {620, 320}
    update without registering applications
    delay 2
    close
  end tell
end tell
APPLESCRIPT

sync
cp "$volume/.DS_Store" scripts/dmg/DS_Store
echo "Saved scripts/dmg/DS_Store"
