import Foundation
import SwiftUI

struct GameTableView: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var game: GameController
    @State private var whotCard: Card?
    @State private var showRules = false
    @State private var confirmLeave = false

    var body: some View {
        ZStack {
            TableBackground()
            if let s = game.snapshot {
                VStack(spacing: 8) {
                    topBar(s)
                    opponents(s)
                    Spacer(minLength: 0)
                    centerRow(s)
                    Spacer(minLength: 0)
                    StatusLine(snapshot: s)
                    HandView(
                        hand: s.hand,
                        playable: Set(s.playableIds),
                        isMyTurn: s.isMyTurn,
                        pickThree: s.settings.pickThree,
                        onTap: { tap($0, s) }
                    )
                    controls(s)
                }
                .padding(.horizontal, 28)
                .padding(.top, 12)
                .padding(.bottom, 16)

                TurnGlow(active: s.isMyTurn)

                if let b = game.banner {
                    BannerView(banner: b)
                        .id(b.id)
                        .allowsHitTesting(false)
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
                if let t = game.toast { ToastView(text: t) }
                if let card = whotCard {
                    SuitPicker(hand: s.hand.filter { $0.id != card.id }) { suit in
                        whotCard = nil
                        game.play(card, suit: suit)
                    } onCancel: {
                        whotCard = nil
                    }
                    .transition(.opacity)
                }
                if s.phase != .playing, let r = s.result {
                    ResultsOverlay(snapshot: s, result: r, canDeal: game.canDeal, onDeal: { game.dealAgain() }, onLeave: { model.leaveGame() })
                        .transition(.opacity)
                }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: whotCard)
        .animation(.easeInOut(duration: 0.3), value: game.snapshot?.phase)
        .sheet(isPresented: $showRules) {
            RulesView(asSheet: true).environmentObject(model).frame(width: 820, height: 680)
        }
        .alert("Leave the table?", isPresented: $confirmLeave) {
            Button("Leave", role: .destructive) { model.leaveGame() }
            Button("Stay", role: .cancel) {}
        } message: {
            Text(game.role == .host ? "Everyone at your table will be sent back to the menu." : "A bot will take over your cards.")
        }
    }

    static func handLine(cards: Int, wins: Int, showWins: Bool) -> String {
        var line = cards == 1 ? "1 card" : "\(cards) cards"
        if showWins { line += wins == 1 ? " · 1 win" : " · \(wins) wins" }
        return line
    }

    private func tap(_ card: Card, _ s: TableSnapshot) {
        guard s.isMyTurn else {
            game.showToast("Hold on, it's \(s.currentSeat?.name ?? "someone")'s turn")
            return
        }
        guard s.playableIds.contains(card.id) else {
            if let n = s.comboNumber {
                game.showToast("You're on a combo of \(n)s. Play another \(n) or tap Done")
            } else if s.pendingPick > 0 {
                game.showToast(s.settings.defendPicks ? "Defend with a \(s.defendNumber ?? 2), or go to market" : "Go to market and pick \(s.pendingPick)")
            } else if let need = s.calledSuit {
                game.showToast("The table needs \(need.name). Play one, a WHOT, or go to market")
            } else if let top = s.topCard {
                game.showToast("Match \(top.suit.name) or \(top.number), or go to market")
            }
            SoundBoard.shared.play(.bad, volume: 0.25)
            return
        }
        if card.isWhot { whotCard = card } else { game.play(card) }
    }

    // MARK: Pieces

    private func topBar(_ s: TableSnapshot) -> some View {
        HStack(spacing: 12) {
            Button { confirmLeave = true } label: { Label("Leave", systemImage: "door.left.hand.open") }
                .buttonStyle(ChunkyButtonStyle(color: .white.opacity(0.14), textColor: .white))
                .padding(.leading, 64)
            Spacer()
            VStack(spacing: 0) {
                Text("Last Card").font(Theme.rounded(22, .black)).foregroundStyle(Theme.gold)
                Text("\(s.settings.mode.emoji) \(s.settings.mode.title) · Round \(s.round)\(s.settings.rounds > 1 ? " of \(s.settings.rounds)" : "")")
                    .font(Theme.rounded(12, .bold))
                    .foregroundStyle(.white.opacity(0.7))
            }
            Spacer()
            Button { model.soundOn.toggle() } label: {
                Image(systemName: model.soundOn ? "speaker.wave.2.fill" : "speaker.slash.fill")
            }
            .buttonStyle(ChunkyButtonStyle(color: .white.opacity(0.14), textColor: .white))
            Button { model.voiceOn.toggle() } label: {
                Image(systemName: model.voiceOn ? "megaphone.fill" : "megaphone")
            }
            .buttonStyle(ChunkyButtonStyle(color: .white.opacity(0.14), textColor: .white))
            .help("Hype voice")
            Button { showRules = true } label: { Label("Rules", systemImage: "book.fill") }
                .buttonStyle(ChunkyButtonStyle(color: .white.opacity(0.14), textColor: .white))
        }
    }

    private func others(_ s: TableSnapshot) -> [SeatView] {
        guard let i = s.seats.firstIndex(where: { $0.id == s.viewerId }) else { return s.seats }
        return (1..<s.seats.count).map { s.seats[(i + $0) % s.seats.count] }
    }

    private func opponents(_ s: TableSnapshot) -> some View {
        HStack(spacing: 50) {
            ForEach(others(s)) { seat in
                SeatBadge(
                    seat: seat,
                    isTurn: s.phase == .playing && s.currentPlayerId == seat.id,
                    bubble: game.bubbles.last { $0.playerId == seat.id }
                )
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func centerRow(_ s: TableSnapshot) -> some View {
        HStack(alignment: .center, spacing: 28) {
            TableInfoView(snapshot: s).frame(width: 250, alignment: .leading)
            Spacer(minLength: 0)
            MarketPile(count: s.marketCount, active: s.isMyTurn, urgent: s.isMyTurn && (s.playableIds.isEmpty || s.pendingPick > 0), pending: s.pendingPick) {
                game.goMarket()
            }
            DiscardPile(top: s.topCard, count: s.pileCount, pickThree: s.settings.pickThree)
            Spacer(minLength: 0)
            EventLogView(events: s.events).frame(width: 260)
        }
    }

    private func controls(_ s: TableSnapshot) -> some View {
        let me = s.me
        let canCall = s.phase == .playing && s.settings.lastCardRule && s.hand.count <= 2 && !(me?.calledLastCard ?? true)
        return HStack(spacing: 12) {
            HStack(spacing: 10) {
                Text(me?.avatar ?? "🙂")
                    .font(.system(size: 30))
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(Color.black.opacity(0.3)))
                    .overlay(Circle().strokeBorder(s.isMyTurn ? Theme.gold : Color.white.opacity(0.2), lineWidth: 3))
                    .overlay(alignment: .top) {
                        if let b = game.bubbles.last(where: { $0.playerId == s.viewerId }) {
                            BubbleView(text: b.text).offset(y: -46).transition(.scale.combined(with: .opacity))
                        }
                    }
                VStack(alignment: .leading, spacing: 2) {
                    Text(me?.name ?? "You").font(Theme.rounded(16, .heavy)).foregroundStyle(.white)
                    Text(Self.handLine(cards: s.hand.count, wins: me?.roundWins ?? 0, showWins: s.settings.rounds > 1))
                        .font(Theme.rounded(12, .bold))
                        .foregroundStyle(.white.opacity(0.65))
                }
                if me?.calledLastCard == true {
                    Text("LAST CARD").font(Theme.rounded(11, .black)).foregroundStyle(.white)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(Theme.coral))
                }
            }
            Spacer()
            ReactionStrip { game.react($0) }
            if game.role != .solo, s.phase == .playing, !s.isMyTurn, let current = s.currentSeat, !current.isBot {
                Button { game.nudge() } label: { Label("Nudge \(current.name)", systemImage: "bell.fill") }
                    .buttonStyle(ChunkyButtonStyle(color: .white.opacity(0.14), textColor: .white))
                    .disabled(game.nudgeCoolingDown)
                    .help("Remind them it's their turn")
            }
            Spacer()
            if s.settings.lastCardRule {
                Button { game.callLastCard() } label: { Label("Last card!", systemImage: "megaphone.fill") }
                    .buttonStyle(ChunkyButtonStyle(color: Theme.coral, textColor: .white))
                    .disabled(!canCall)
                    .keyboardShortcut("l", modifiers: [])
                    .help("Shortcut: L")
            }
            if s.isMyTurn, s.comboNumber != nil {
                Button { game.finishCombo() } label: {
                    Label("Done (\(s.comboCount) played)", systemImage: "checkmark.circle.fill")
                }
                .buttonStyle(ChunkyButtonStyle(color: Theme.teal, textColor: .white))
                .keyboardShortcut("d", modifiers: [])
                .help("Shortcut: D")
            } else {
                Button { game.goMarket() } label: {
                    Label(s.pendingPick > 0 && s.isMyTurn ? "Pick \(s.pendingPick)" : "Go to market", systemImage: "cart.fill")
                }
                .buttonStyle(ChunkyButtonStyle())
                .disabled(!s.isMyTurn)
                .keyboardShortcut("m", modifiers: [])
                .help("Shortcut: M")
            }
        }
    }
}

/// A pulsing gold frame around the whole table while it's your turn.
struct TurnGlow: View {
    let active: Bool
    @State private var pulse = false

    var body: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(Theme.gold, lineWidth: pulse ? 10 : 5)
            .shadow(color: Theme.gold.opacity(0.8), radius: pulse ? 24 : 10)
            .opacity(active ? (pulse ? 0.95 : 0.55) : 0)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .animation(.easeInOut(duration: 0.3), value: active)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { pulse = true }
            }
    }
}
