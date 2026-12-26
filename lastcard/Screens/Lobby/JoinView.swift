import Foundation
import SwiftUI

struct JoinView: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var game: GameController

    var body: some View {
        ZStack {
            TableBackground()
            VStack(spacing: 24) {
                HStack {
                    BackButton { model.leaveGame() }
                    Spacer()
                }
                switch game.joinState {
                case .browsing:
                    browsing
                case let .connecting(name):
                    VStack(spacing: 16) {
                        ProgressView().controlSize(.large)
                        Text("Joining \(name)…").font(Theme.rounded(26, .heavy)).foregroundStyle(.white)
                        Text("If macOS asks about Local Network, tap Allow.").foregroundStyle(.white.opacity(0.7))
                    }
                    .frame(maxHeight: .infinity)
                case .joined:
                    joined
                }
                Spacer()
            }
            .padding(.horizontal, 60)
            .padding(.vertical, 36)
        }
    }

    private var browsing: some View {
        VStack(spacing: 20) {
            Text("Find a table")
                .font(.system(size: 44, weight: .black, design: .rounded))
                .foregroundStyle(.white)
            Text("Looking for Macs nearby that tapped **Host a table**…")
                .font(Theme.rounded(16, .medium))
                .foregroundStyle(.white.opacity(0.8))
            if game.foundTables.isEmpty {
                VStack(spacing: 14) {
                    ProgressView().controlSize(.large)
                    Text("No tables yet. Make sure Wi-Fi is on and allow Local Network if macOS asks.")
                        .font(Theme.rounded(14, .medium))
                        .foregroundStyle(.white.opacity(0.65))
                        .multilineTextAlignment(.center)
                }
                .frame(width: 480, height: 200)
                .panel()
            } else {
                VStack(spacing: 12) {
                    ForEach(game.foundTables) { table in
                        Button { game.join(table) } label: {
                            HStack {
                                Text("🃏").font(.system(size: 30))
                                Text(table.name).font(Theme.rounded(20, .heavy))
                                Spacer()
                                Text("Join").font(Theme.rounded(16, .heavy))
                                Image(systemName: "arrow.right.circle.fill").font(.system(size: 22))
                            }
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 14)
                            .frame(width: 520)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.cream))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var joined: some View {
        let seats = game.lobby?.seats ?? []
        return VStack(spacing: 24) {
            Text(game.lobby?.tableName ?? "At the table")
                .font(.system(size: 40, weight: .black, design: .rounded))
                .foregroundStyle(.white)
            HStack(spacing: 18) {
                ForEach(0..<4, id: \.self) { i in
                    let seat = i < seats.count ? seats[i] : nil
                    SeatSlot(seat: seat, isHost: seat?.id == game.lobby?.hostId, isMe: seat?.id == game.me.id)
                }
            }
            if let l = game.lobby {
                Text("\(l.settings.mode.emoji) \(l.settings.mode.title) · \(l.settings.summary)")
                    .font(Theme.rounded(14, .semibold))
                    .foregroundStyle(.white.opacity(0.75))
            }
            HStack(spacing: 12) {
                ProgressView().controlSize(.small)
                Text("Waiting for the host to deal…").font(Theme.rounded(18, .bold)).foregroundStyle(.white)
            }
        }
    }
}
