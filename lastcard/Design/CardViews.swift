import Foundation
import SwiftUI

struct CardView: View {
    let card: Card?
    var faceUp = true
    var width: CGFloat = 92
    var glow = false
    var dimmed = false
    var pickThree = false

    private var height: CGFloat { width * 1.42 }
    private var radius: CGFloat { width * 0.12 }

    var body: some View {
        ZStack {
            if faceUp, let card {
                CardFace(card: card, width: width, pickThree: pickThree)
            } else {
                CardBack(width: width)
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(glow ? Theme.gold : Color.black.opacity(0.18), lineWidth: glow ? 3 : 1)
        )
        .shadow(color: glow ? Theme.gold.opacity(0.55) : .black.opacity(0.35), radius: glow ? 10 : 4, y: 3)
        .saturation(dimmed ? 0.3 : 1)
        .brightness(dimmed ? -0.15 : 0)
    }
}

struct CardFace: View {
    let card: Card
    let width: CGFloat
    var pickThree = false

    var body: some View {
        let tint = Theme.color(for: card.suit)
        ZStack {
            LinearGradient(colors: [Theme.cream, Theme.creamDeep], startPoint: .topLeading, endPoint: .bottomTrailing)
            RoundedRectangle(cornerRadius: width * 0.07, style: .continuous)
                .strokeBorder(tint.opacity(0.22), lineWidth: max(1, width * 0.012))
                .padding(width * 0.05)
            VStack {
                HStack { corner(tint); Spacer() }
                Spacer()
                HStack { Spacer(); corner(tint).rotationEffect(.degrees(180)) }
            }
            .padding(width * 0.08)

            if card.isWhot {
                VStack(spacing: width * 0.04) {
                    Text("WHOT")
                        .font(.system(size: width * 0.23, weight: .black, design: .rounded))
                        .foregroundStyle(LinearGradient(colors: [Theme.wine, Theme.purple], startPoint: .top, endPoint: .bottom))
                    HStack(spacing: width * 0.025) {
                        ForEach(Suit.callable, id: \.self) { s in
                            SuitGlyph(suit: s).frame(width: width * 0.1, height: width * 0.1)
                        }
                    }
                }
            } else {
                SuitGlyph(suit: card.suit)
                    .frame(width: width * 0.46, height: width * 0.46)
                    .shadow(color: tint.opacity(0.35), radius: 2, y: 1)
            }

            if let tag = powerTag {
                VStack {
                    Spacer()
                    Text(tag)
                        .font(.system(size: max(7, width * 0.085), weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, width * 0.06)
                        .padding(.vertical, width * 0.02)
                        .background(Capsule().fill(tint))
                        .padding(.bottom, width * 0.31)
                }
            }
        }
    }

    private var powerTag: String? {
        switch card.power(pickThree: pickThree) {
        case .holdOn: return "HOLD ON"
        case .pickTwo: return "PICK 2"
        case .pickThree: return "PICK 3"
        case .suspension: return "SUSPEND"
        case .generalMarket: return "G. MARKET"
        default: return nil
        }
    }

    private func corner(_ tint: Color) -> some View {
        VStack(spacing: 0) {
            Text("\(card.number)")
                .font(.system(size: width * 0.19, weight: .heavy, design: .rounded))
                .minimumScaleFactor(0.5)
            SuitGlyph(suit: card.suit).frame(width: width * 0.12, height: width * 0.12)
        }
        .foregroundStyle(tint)
    }
}

struct CardBack: View {
    let width: CGFloat

    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.wine, Theme.purple], startPoint: .topLeading, endPoint: .bottomTrailing)
            AnkaraPattern(tile: max(10, width * 0.3), opacity: 0.25, lineWidth: max(0.6, width * 0.018))
            RoundedRectangle(cornerRadius: width * 0.07, style: .continuous)
                .strokeBorder(Theme.gold.opacity(0.75), lineWidth: max(1, width * 0.025))
                .padding(width * 0.07)
            Text("WHOT")
                .font(.system(size: width * 0.21, weight: .black, design: .rounded))
                .foregroundStyle(Theme.gold)
                .rotationEffect(.degrees(-28))
                .shadow(color: .black.opacity(0.4), radius: 2)
        }
    }
}

/// A tiny fan of face-down cards to show how many someone is holding.
struct MiniFan: View {
    let count: Int
    var cardWidth: CGFloat = 24

    var body: some View {
        let n = min(count, 9)
        ZStack {
            ForEach(0..<n, id: \.self) { i in
                let offset = Double(i) - Double(n - 1) / 2
                CardView(card: nil, faceUp: false, width: cardWidth)
                    .rotationEffect(.degrees(offset * 7), anchor: .bottom)
                    .offset(x: CGFloat(offset) * cardWidth * 0.32)
            }
        }
        .frame(height: cardWidth * 1.6)
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: count)
    }
}

struct BubbleView: View {
    let text: String
    var body: some View {
        Text(text)
            .font(text.count <= 2 ? .system(size: 30) : Theme.rounded(15, .heavy))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Capsule().fill(Color.white))
            .shadow(color: .black.opacity(0.3), radius: 6, y: 3)
            .fixedSize()
    }
}
