import Foundation
import SwiftUI

struct HandView: View {
    let hand: [Card]
    let playable: Set<Int>
    let isMyTurn: Bool
    let pickThree: Bool
    let onTap: (Card) -> Void
    @State private var hovered: Int?

    private var sorted: [Card] {
        hand.sorted { ($0.suit.sortIndex, $0.number, $0.id) < ($1.suit.sortIndex, $1.number, $1.id) }
    }

    var body: some View {
        GeometryReader { geo in
            let width: CGFloat = hand.count > 12 ? 92 : 104
            let n = CGFloat(max(hand.count, 1))
            let spacing = hand.count <= 1 ? 0 : min(14, (geo.size.width - 40 - width * n) / (n - 1))
            HStack(spacing: spacing) {
                ForEach(sorted) { card in
                    let canPlay = isMyTurn && playable.contains(card.id)
                    CardView(card: card, width: width, glow: canPlay, dimmed: isMyTurn && !canPlay, pickThree: pickThree)
                        .offset(y: hovered == card.id ? -28 : (canPlay ? -12 : 0))
                        .zIndex(hovered == card.id ? 10 : 0)
                        .onHover { inside in
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) {
                                if inside { hovered = card.id } else if hovered == card.id { hovered = nil }
                            }
                        }
                        .onTapGesture { onTap(card) }
                        .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .scale(scale: 0.6).combined(with: .opacity)))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
            .animation(.spring(response: 0.42, dampingFraction: 0.75), value: hand)
            .animation(.spring(response: 0.3), value: isMyTurn)
        }
        .frame(height: 178)
    }
}

struct ReactionStrip: View {
    let onReact: (String) -> Void

    var body: some View {
        HStack(spacing: 4) {
            ForEach(GameController.reactions, id: \.self) { r in
                Button { onReact(r) } label: {
                    Text(r)
                        .font(r.count <= 2 ? .system(size: 20) : Theme.rounded(12, .heavy))
                        .foregroundStyle(.white)
                        .padding(.horizontal, r.count <= 2 ? 4 : 8)
                        .frame(height: 34)
                        .background(Capsule().fill(Color.white.opacity(0.1)))
                }
                .buttonStyle(.plain)
            }
        }
    }
}
