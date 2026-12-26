import Foundation
import SwiftUI

struct SeatBadge: View {
    let seat: SeatView
    let isTurn: Bool
    let bubble: ReactionBubble?
    @State private var pulse = false

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle().fill(Color.black.opacity(0.3)).frame(width: 66, height: 66)
                Text(seat.avatar).font(.system(size: 36))
                Circle()
                    .strokeBorder(isTurn ? Theme.gold : Color.white.opacity(0.15), lineWidth: isTurn ? 4 : 2)
                    .frame(width: 74, height: 74)
                    .scaleEffect(isTurn && pulse ? 1.1 : 1)
                    .opacity(isTurn && pulse ? 0.6 : 1)
            }
            .overlay(alignment: .topTrailing) {
                Text("\(seat.cardCount)")
                    .font(Theme.rounded(14, .black))
                    .foregroundStyle(Theme.ink)
                    .frame(minWidth: 26, minHeight: 26)
                    .background(Circle().fill(seat.cardCount <= 1 ? Theme.coral : Color.white))
                    .offset(x: 6, y: -4)
            }
            .overlay(alignment: .top) {
                if let bubble {
                    BubbleView(text: bubble.text).offset(y: -42).transition(.scale.combined(with: .opacity))
                }
            }
            HStack(spacing: 4) {
                Text(seat.name).font(Theme.rounded(15, .heavy)).foregroundStyle(.white).lineLimit(1)
                if seat.isBot { Image(systemName: "cpu").font(.system(size: 11)).foregroundStyle(.white.opacity(0.6)) }
            }
            MiniFan(count: seat.cardCount)
            ZStack {
                if seat.calledLastCard {
                    Text("LAST CARD").font(Theme.rounded(11, .black)).foregroundStyle(.white)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(Theme.coral))
                } else if isTurn {
                    Text(seat.isBot ? "thinking…" : "their turn").font(Theme.rounded(11, .heavy)).foregroundStyle(Theme.gold)
                } else if seat.roundWins > 0 {
                    Text(String(repeating: "★", count: min(seat.roundWins, 5))).font(.system(size: 12)).foregroundStyle(Theme.gold)
                }
            }
            .frame(height: 18)
        }
        .frame(width: 170)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { pulse = true }
        }
    }
}
