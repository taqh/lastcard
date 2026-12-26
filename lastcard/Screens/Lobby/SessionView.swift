import Foundation
import SwiftUI

struct SessionView: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var game: GameController

    var body: some View {
        ZStack {
            if game.snapshot != nil {
                GameTableView(game: game)
            } else if game.role == .host {
                HostLobbyView(game: game)
            } else {
                JoinView(game: game)
            }
        }
        .alert(
            "Heads up",
            isPresented: Binding(get: { game.notice != nil }, set: { if !$0 { game.notice = nil } }),
            presenting: game.notice
        ) { notice in
            if notice.fatal {
                Button("Back to menu") { model.leaveGame() }
            } else {
                Button("OK") { game.notice = nil }
            }
        } message: { notice in
            Text(notice.text)
        }
    }
}
