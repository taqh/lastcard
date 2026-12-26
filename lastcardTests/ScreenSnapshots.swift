import AppKit
import Foundation
import SwiftUI
import Testing
@testable import LastCard

/// Draws the main screens and the app icon to PNGs for review.
/// Off in ordinary test runs; `scripts/snapshot-screens.sh` turns it on.
@Suite("Screen snapshots")
struct ScreenSnapshots {
    @Test("Draw every screen", .enabled(if: ProcessInfo.processInfo.environment["SNAPSHOT_SET"] != nil))
    func drawEveryScreen() throws {
        SoundBoard.shared.soundOn = false
        SoundBoard.shared.voiceOn = false

        let model = AppModel()
        model.playerName = "Taqib"
        model.avatar = "🦁"
        record(HomeView().environmentObject(model), "1-home")
        record(SetupView(kind: .host).environmentObject(model), "2-setup")

        let lobby = GameController(me: model.mySeat, settings: .classic)
        lobby.debugLobby([model.mySeat, Seat(id: "a", name: "Zainab", avatar: "👑", isBot: false)] + GameController.makeBots(1, avoiding: []))
        record(HostLobbyView(game: lobby).environmentObject(model), "3-lobby")

        let game = GameController(me: model.mySeat, settings: .owambe)
        game.startSolo(bots: 3, seed: 11)
        game.debugPlayBotsUntilMyTurn()
        record(GameTableView(game: game).environmentObject(model), "4-table")

        game.debugAutoplayRound()
        record(GameTableView(game: game).environmentObject(model), "5-results")

        record(RulesContent().padding(50).frame(width: 1000).background(TableBackground()), "6-rules", size: nil)
        record(AppIconView(), "icon", size: CGSize(width: 1024, height: 1024))
    }

    private func record<V: View>(_ view: V, _ name: String, size: CGSize? = CGSize(width: 1320, height: 860)) {
        let content: AnyView
        if let size {
            content = AnyView(view.frame(width: size.width, height: size.height).preferredColorScheme(.dark))
        } else {
            content = AnyView(view.preferredColorScheme(.dark))
        }
        let renderer = ImageRenderer(content: content)
        renderer.scale = 1
        guard let image = renderer.cgImage,
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            Issue.record("Couldn't draw \(name)")
            return
        }
        Attachment.record(png, named: "\(name).png")
    }
}
