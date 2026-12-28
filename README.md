# Last Card 🃏🇳🇬

**Naija Whot for your Macs.** Match the shape or the number, hit people with Pick Two and General Market, call *Last card!* in time, and be the first to empty your hand and shout *Check Up!*

- **Play vs Computer** against bots with opinions (Mama Put, Oga Landlord, Aunty Nkechi…)
- **Host or join a table**: 2 to 4 Macs over the same Wi-Fi, or just sitting next to each other (MultipeerConnectivity, no server, no accounts)
- **Three modes**: Classic, Quick Fire and Owambe, plus house rules you can toggle (defend: off, block or stack, 5 = Pick Three, Last Card rule, Tender, hand size, best of 3/5)
- **A how-to-play page** in the app
- Big animated call-outs, a hype-man voice, reactions (😂 🔥 Wahala! Oya!) and confetti when you win

![Table](docs/screenshots/4-table.png)

<p><img src="docs/screenshots/3-lobby.png" width="49%"> <img src="docs/screenshots/5-results.png" width="49%"></p>

## Install

1. Download **LastCard.dmg** from [Releases](../../releases/latest), open it and drag **LastCard** into **Applications**.
2. Open it, and click **Open** if macOS says it was downloaded from the internet. Releases are notarized by Apple.
3. Click **Allow** when macOS asks to find devices on your local network.

Needs macOS 14 Sonoma or newer (Apple Silicon or Intel).

## Playing together

One Mac taps **Host a table** and picks the rules. Everyone else taps **Join a table** and picks it from the list. The host can fill empty seats with bots, then taps **Start the game**. The host's Mac holds the deck and referees every move, so nobody can see anyone else's hand. If someone leaves mid-game, a bot takes over their cards. Everyone at a table needs the same version of Last Card.

## Rules (short version)

| Card | Power |
| --- | --- |
| **1** Hold On | Play again |
| **2** Pick Two | Next player picks 2 and misses their turn (with Defend on, your own 2 blocks it or stacks it onto the next player) |
| **5** Pick Three | House rule: same, but 3 |
| **8** Suspension | Next player is skipped |
| **14** General Market | Everyone else picks 1, you play again |
| **20** WHOT | Wild: call the shape you need |

**Combos** (house rule, on by default): holding several cards of one number? Play them all in the same turn, in any shape, and tap **Done** (D) whenever you want to stop. Specials add up: two Pick Twos make Pick Four.

Call **Last Card** (L) when you're down to two cards or pick two. When the market runs out it's **Tender**: lowest count wins (Stars count double, WHOT counts 20). Full rules are in the app.

Shortcuts: **M** market · **D** done with a combo · **L** last card · **1–5** pick a shape after a WHOT.

## Development

One Xcode project (`lastcard.xcodeproj`, scheme `LastCard`), SwiftUI, macOS 14 or later.

```sh
xcodebuild -project lastcard.xcodeproj -scheme LastCard -destination 'platform=macOS' test
./scripts/make-dmg.sh              # universal, ad-hoc signed → dist/LastCard.dmg
./scripts/snapshot-screens.sh out  # every screen and the app icon as PNGs
./scripts/make-art.sh              # redraw the app icon and the DMG window's art
./scripts/dmg/save-layout.sh       # save where Finder puts things in the DMG window
```

```
lastcard/
  App/        app entry, root navigation, settings model
  Game/       the rules engine, bots and network messages (no UI, nonisolated)
  Session/    one game session: solo, hosting or joining; MultipeerConnectivity
  Screens/    Home, Setup, Lobby, Table, Rules
  Design/     theme, cards, shared components, app icon
  Sound/      sounds and the hype-man voice
lastcardTests/  rules tests (bots play 600 full games) and screen snapshots
```

GitHub Actions runs the tests and builds an ad-hoc signed DMG on every push to `main`. Pushing a version tag publishes a release.

### Releasing

```sh
git tag v1.0 && git push origin v1.0
```

CI runs the tests, builds the DMG with that version number, signs it with the team's Developer ID, has Apple notarize it, and publishes a GitHub Release with it attached. To try the signing without releasing, run the **Build** workflow by hand from the Actions tab.

This needs five repository secrets (Settings → Secrets and variables → Actions). A release fails without them:

| Secret | What goes in it |
| --- | --- |
| `MACOS_CERTIFICATE_P12` | Your **Developer ID Application** certificate exported from Keychain Access as a .p12, base64-encoded: `base64 -i DeveloperID.p12 \| pbcopy` |
| `MACOS_CERTIFICATE_PASSWORD` | The password you set when exporting the .p12 |
| `NOTARY_KEY_P8` | An App Store Connect API key (.p8), base64-encoded: `base64 -i AuthKey_XXXXXX.p8 \| pbcopy` |
| `NOTARY_KEY_ID` | That key's Key ID |
| `NOTARY_ISSUER_ID` | The Issuer ID shown above the keys list |

To notarize locally instead: `xcrun notarytool store-credentials lastcard`, then `NOTARIZE=1 NOTARY_PROFILE=lastcard ./scripts/make-dmg.sh`.
