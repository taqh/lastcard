import Foundation
import SwiftUI

struct BannerView: View {
    let banner: Banner
    @State private var appear = false

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 14) {
                if let suit = banner.suit {
                    SuitGlyph(suit: suit, color: banner.textColor).frame(width: 54, height: 54)
                }
                Text(banner.title)
                    .font(.system(size: 64, weight: .black, design: .rounded))
                    .foregroundStyle(banner.textColor)
                    .shadow(color: .black.opacity(0.3), radius: 0, y: 4)
            }
            if let sub = banner.subtitle {
                Text(sub).font(Theme.rounded(20, .bold)).foregroundStyle(banner.textColor.opacity(0.92))
            }
        }
        .padding(.horizontal, 42)
        .padding(.vertical, 22)
        .background(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(banner.color.gradient)
                .shadow(color: .black.opacity(0.45), radius: 24, y: 10)
        )
        .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(Color.white.opacity(0.35), lineWidth: 3))
        .rotationEffect(.degrees(appear ? -3 : -10))
        .scaleEffect(appear ? 1 : 0.5)
        .onAppear {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.5)) { appear = true }
        }
    }
}

struct SuitPicker: View {
    let hand: [Card]
    let onPick: (Suit) -> Void
    let onCancel: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea().onTapGesture(perform: onCancel)
            VStack(spacing: 24) {
                Text("WHOT! What do you need?")
                    .font(.system(size: 38, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                HStack(spacing: 16) {
                    ForEach(Array(Suit.callable.enumerated()), id: \.element) { i, suit in
                        let count = hand.filter { $0.suit == suit }.count
                        Button { onPick(suit) } label: {
                            VStack(spacing: 10) {
                                SuitGlyph(suit: suit).frame(width: 70, height: 70)
                                Text(suit.name).font(Theme.rounded(18, .heavy))
                                Text(count == 0 ? "none in hand" : "\(count) in hand").font(Theme.rounded(12, .bold)).opacity(0.6)
                            }
                            .foregroundStyle(Theme.ink)
                            .frame(width: 128, height: 160)
                            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.cream))
                            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Theme.color(for: suit), lineWidth: count > 0 ? 4 : 0))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: [])
                    }
                }
                Button("Cancel", action: onCancel)
                    .buttonStyle(ChunkyButtonStyle(color: .white.opacity(0.14), textColor: .white))
                    .keyboardShortcut(.cancelAction)
                Text("Shortcut: press 1 to 5").font(Theme.rounded(12, .bold)).foregroundStyle(.white.opacity(0.5))
            }
        }
    }
}

struct ResultsOverlay: View {
    let snapshot: TableSnapshot
    let result: RoundResult
    let canDeal: Bool
    let onDeal: () -> Void
    let onLeave: () -> Void

    var body: some View {
        let matchOver = snapshot.phase == .matchOver
        let winner = snapshot.seat(result.winnerId)
        let matchWinner = snapshot.seat(result.matchWinnerId)
        let iWonRound = result.winnerId == snapshot.viewerId
        let iWonMatch = matchOver && result.matchWinnerId == snapshot.viewerId
        ZStack {
            Color.black.opacity(0.62).ignoresSafeArea()
            if iWonRound || iWonMatch {
                ConfettiView().ignoresSafeArea().allowsHitTesting(false)
            }
            VStack(spacing: 18) {
                Text(result.reason == .checkUp ? "CHECK UP!" : "TENDER!")
                    .font(.system(size: 60, weight: .black, design: .rounded))
                    .foregroundStyle(Theme.gold)
                    .shadow(color: .black.opacity(0.4), radius: 0, y: 4)
                Text(iWonRound ? "You win round \(result.round)! 🎉" : "\(winner?.avatar ?? "") \(winner?.name ?? "Someone") wins round \(result.round)")
                    .font(Theme.rounded(24, .heavy))
                    .foregroundStyle(.white)

                VStack(spacing: 0) {
                    HStack {
                        Text("PLAYER").frame(maxWidth: .infinity, alignment: .leading)
                        Text("CARDS").frame(width: 70)
                        Text("POINTS").frame(width: 70)
                        Text("WINS").frame(width: 70)
                        Text("TOTAL").frame(width: 70)
                    }
                    .font(Theme.rounded(11, .heavy))
                    .foregroundStyle(.white.opacity(0.55))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    ForEach(result.standings) { row in
                        HStack {
                            HStack(spacing: 8) {
                                Text(row.avatar).font(.system(size: 22))
                                Text(row.name).font(Theme.rounded(16, .heavy))
                                if row.id == result.winnerId { Image(systemName: "crown.fill").foregroundStyle(Theme.gold) }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Text("\(row.cardsLeft)").frame(width: 70)
                            Text("\(row.points)").frame(width: 70)
                            Text("\(row.roundWins)").frame(width: 70)
                            Text("\(row.totalPoints)").frame(width: 70)
                        }
                        .font(Theme.rounded(16, .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(row.id == snapshot.viewerId ? Color.white.opacity(0.08) : Color.clear)
                    }
                }
                .panel(opacity: 0.3, radius: 16)

                if matchOver, let mw = matchWinner {
                    Text(iWonMatch ? "🏆 You win the match!" : "🏆 \(mw.avatar) \(mw.name) wins the match!")
                        .font(Theme.rounded(22, .black))
                        .foregroundStyle(Theme.gold)
                } else if !matchOver {
                    Text("First to \(snapshot.settings.rounds / 2 + 1) round wins takes the match")
                        .font(Theme.rounded(14, .semibold))
                        .foregroundStyle(.white.opacity(0.7))
                }

                HStack(spacing: 14) {
                    if canDeal {
                        Button(matchOver ? "Play again" : "Next round", action: onDeal)
                            .buttonStyle(ChunkyButtonStyle(big: true))
                            .keyboardShortcut(.defaultAction)
                    } else {
                        HStack(spacing: 10) {
                            ProgressView().controlSize(.small)
                            Text("Waiting for the host to deal…").font(Theme.rounded(16, .bold)).foregroundStyle(.white)
                        }
                    }
                    Button("Leave table", action: onLeave)
                        .buttonStyle(ChunkyButtonStyle(color: .white.opacity(0.14), textColor: .white, big: true))
                }
            }
            .padding(34)
            .frame(width: 680)
            .background(
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(Theme.feltDark.opacity(0.97))
                    .shadow(color: .black.opacity(0.5), radius: 30, y: 10)
            )
            .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(Theme.gold.opacity(0.4), lineWidth: 2))
        }
    }
}
