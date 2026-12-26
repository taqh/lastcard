import Foundation
import SwiftUI

struct RootView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        ZStack {
            switch model.screen {
            case .home:
                HomeView().transition(.opacity)
            case let .setup(kind):
                SetupView(kind: kind).transition(.move(edge: .trailing).combined(with: .opacity))
            case .rules:
                RulesView().transition(.move(edge: .bottom).combined(with: .opacity))
            case .join, .session:
                if let game = model.game {
                    SessionView(game: game).transition(.opacity)
                } else {
                    HomeView()
                }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: model.screen)
    }
}
