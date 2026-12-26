# Last Card

A macOS Naija Whot card game with local multiplayer. SwiftUI, macOS 14.0 or later, one Xcode project (`lastcard.xcodeproj`, scheme `LastCard`).

```bash
xcodebuild -project lastcard.xcodeproj -scheme LastCard -destination 'platform=macOS' test
```

## Project format

The project uses the classic `project.pbxproj` format with synchronized folders, like Hamza. GitHub's macOS runners have Xcode 26 at newest, which can't read Xcode 27's newer project format, so don't convert it.

## Layout

- `lastcard/Game/` is the rules engine, bots and wire messages. Every type there is `nonisolated` and UI-free; the app target defaults to `MainActor`.
- The host (or the solo game) owns the only `WhotEngine`. Clients send intents (`ClientMessage`) and render `TableSnapshot`s (`HostMessage`); never send another player's hand.
- MultipeerConnectivity calls its delegates off the main thread; `PeerNetwork` hops every callback to the main actor in order.
- `lastcard/Info.plist` only adds the Bonjour service and the local network prompt; the rest of Info.plist is generated from build settings. It is excluded from the target's resources.
- Change a rule in the engine together with `lastcardTests/WhotEngineTests.swift` and the Rules screen.

## Releases

`scripts/make-dmg.sh` builds an ad-hoc signed DMG by default. With `NOTARIZE=1` it signs with the team's Developer ID (hardened runtime, timestamp, no `get-task-allow`), notarizes the app and the DMG, and staples both. CI does this when the signing secrets listed in the README exist.
