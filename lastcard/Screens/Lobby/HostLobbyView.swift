import Foundation
import SwiftUI

struct HostLobbyView: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var game: GameController
    @State private var showRules = false

    var body: some View {
        let seats = game.lobby?.seats ?? []
        ZStack {
            TableBackground()
            VStack(spacing: 26) {
                HStack {
                    BackButton(title: "Close table") { model.leaveGame() }
                    Spacer()
                }
                VStack(spacing: 8) {
                    Text("📡 Your table is open")
                        .font(.system(size: 44, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                    Text("Friends nearby: open Last Card and tap **Join a table**. Same Wi-Fi works best, but nearby Macs can find each other without it.")
                        .font(Theme.rounded(16, .medium))
                        .foregroundStyle(.white.opacity(0.8))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 640)
                }
                HStack(spacing: 18) {
                    ForEach(0..<4, id: \.self) { i in
                        let seat: Seat? = i < seats.count ? seats[i] : nil
                        let remove: (() -> Void)? = (seat?.isBot == true) ? { if let s = seat { game.removeSeat(s.id) } } : nil
                        SeatSlot(
                            seat: seat,
                            isHost: seat?.id == game.me.id,
                            isMe: seat?.id == game.me.id,
                            onRemove: remove
                        )
                    }
                }
                HStack(spacing: 14) {
                    Button { game.addBot() } label: { Label("Add a bot", systemImage: "cpu") }
                        .buttonStyle(ChunkyButtonStyle(color: .white.opacity(0.14), textColor: .white))
                        .disabled(seats.count >= 4)
                    Button { showRules = true } label: { Label("House rules", systemImage: "slider.horizontal.3") }
                        .buttonStyle(ChunkyButtonStyle(color: .white.opacity(0.14), textColor: .white))
                }
                if let l = game.lobby {
                    Text("\(l.settings.mode.emoji) \(l.settings.mode.title) · \(l.settings.summary)")
                        .font(Theme.rounded(14, .semibold))
                        .foregroundStyle(.white.opacity(0.75))
                }
                Button { game.startMatch() } label: {
                    Label(seats.count < 2 ? "Waiting for players…" : "Start the game", systemImage: "play.fill")
                }
                .buttonStyle(ChunkyButtonStyle(big: true))
                .disabled(seats.count < 2)
                .keyboardShortcut(.defaultAction)
                Spacer()
            }
            .padding(.horizontal, 60)
            .padding(.vertical, 36)

            if let t = game.toast { ToastView(text: t) }
        }
        .sheet(isPresented: $showRules) {
            VStack(alignment: .leading, spacing: 18) {
                Text("House rules").font(.system(size: 30, weight: .black, design: .rounded))
                ModePicker(settings: $model.settings)
                HouseRulesEditor(settings: $model.settings)
                HStack {
                    Spacer()
                    Button("Done") { showRules = false }
                        .buttonStyle(ChunkyButtonStyle())
                        .keyboardShortcut(.defaultAction)
                }
            }
            .padding(28)
            .frame(width: 900)
            .background(TableBackground())
        }
    }
}

struct SeatSlot: View {
    let seat: Seat?
    var isHost = false
    var isMe = false
    var onRemove: (() -> Void)?

    var body: some View {
        VStack(spacing: 10) {
            if let seat {
                Text(seat.avatar).font(.system(size: 54))
                Text(seat.name).font(Theme.rounded(18, .heavy)).foregroundStyle(.white).lineLimit(1)
                Text(isHost ? "Host" : (seat.isBot ? "Bot" : (isMe ? "You" : "Player")))
                    .font(Theme.rounded(12, .heavy))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(isHost ? Theme.gold : (seat.isBot ? Color.white.opacity(0.7) : Theme.teal)))
            } else {
                ProgressView().controlSize(.small)
                Text("Waiting…").font(Theme.rounded(15, .bold)).foregroundStyle(.white.opacity(0.6))
            }
        }
        .frame(width: 170, height: 190)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.black.opacity(seat == nil ? 0.12 : 0.3))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Color.white.opacity(0.25), style: StrokeStyle(lineWidth: 2, dash: seat == nil ? [6, 6] : []))
        )
        .overlay(alignment: .topTrailing) {
            if let onRemove {
                Button(action: onRemove) {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 20)).foregroundStyle(.white.opacity(0.7))
                }
                .buttonStyle(.plain)
                .padding(10)
            }
        }
    }
}
