import Foundation
import SwiftUI

struct HomeView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        ZStack {
            TableBackground()
            HStack(spacing: 40) {
                VStack(alignment: .leading, spacing: 20) {
                    Text("NAIJA WHOT · FOR THE SQUAD")
                        .font(Theme.rounded(13, .heavy))
                        .tracking(4)
                        .foregroundStyle(Theme.gold)
                    Text("Last Card")
                        .font(.system(size: 84, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.4), radius: 0, x: 0, y: 5)
                    Text("Match the shape or the number. Hold on, pick two, general market, and the first person to empty their hand shouts **Check Up!**")
                        .font(Theme.rounded(18, .medium))
                        .foregroundStyle(.white.opacity(0.82))
                        .frame(maxWidth: 480, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)

                    ProfileEditor()
                        .padding(.vertical, 6)

                    VStack(alignment: .leading, spacing: 14) {
                        Button { model.screen = .setup(.solo) } label: {
                            Label("Play vs Computer", systemImage: "cpu")
                        }
                        .buttonStyle(ChunkyButtonStyle(big: true))

                        HStack(spacing: 14) {
                            Button { model.screen = .setup(.host) } label: {
                                Label("Host a table", systemImage: "dot.radiowaves.left.and.right")
                            }
                            .buttonStyle(ChunkyButtonStyle(color: Theme.coral, textColor: .white, big: true))

                            Button { model.browse() } label: {
                                Label("Join a table", systemImage: "person.3.fill")
                            }
                            .buttonStyle(ChunkyButtonStyle(color: Theme.teal, textColor: .white, big: true))
                        }

                        HStack(spacing: 14) {
                            Button { model.screen = .rules } label: {
                                Label("How to play", systemImage: "book.fill")
                            }
                            .buttonStyle(ChunkyButtonStyle(color: .white.opacity(0.14), textColor: .white))

                            Toggle(isOn: $model.soundOn) { Text("Sounds").foregroundStyle(.white) }
                                .toggleStyle(.switch)
                            Toggle(isOn: $model.voiceOn) { Text("Hype voice").foregroundStyle(.white) }
                                .toggleStyle(.switch)
                        }
                    }
                }
                .frame(maxWidth: 560, alignment: .leading)

                FannedCardsHero()
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 70)
            .padding(.vertical, 50)
        }
    }
}

struct ProfileEditor: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Text(model.avatar)
                    .font(.system(size: 40))
                    .frame(width: 62, height: 62)
                    .background(Circle().fill(Color.black.opacity(0.3)))
                    .overlay(Circle().strokeBorder(Theme.gold, lineWidth: 3))
                VStack(alignment: .leading, spacing: 4) {
                    Text("YOUR NAME").font(Theme.rounded(11, .heavy)).tracking(2).foregroundStyle(.white.opacity(0.6))
                    TextField("Your name", text: $model.playerName)
                        .textFieldStyle(.plain)
                        .font(Theme.rounded(22, .bold))
                        .foregroundStyle(.white)
                        .frame(width: 240)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.25)))
                }
            }
            HStack(spacing: 6) {
                ForEach(AppModel.avatars, id: \.self) { a in
                    Button { model.avatar = a } label: {
                        Text(a)
                            .font(.system(size: 22))
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(model.avatar == a ? Theme.gold.opacity(0.5) : Color.white.opacity(0.08)))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct FannedCardsHero: View {
    @State private var float = false

    private let cards: [Card] = [
        Card(id: -1, suit: .star, number: 7),
        Card(id: -2, suit: .circle, number: 2),
        Card(id: -3, suit: .whot, number: 20),
        Card(id: -4, suit: .triangle, number: 14),
        Card(id: -5, suit: .cross, number: 1),
    ]

    var body: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [Theme.gold.opacity(0.35), .clear], center: .center, startRadius: 10, endRadius: 260))
                .frame(width: 520, height: 520)
            ForEach(Array(cards.enumerated()), id: \.element.id) { i, card in
                let offset = Double(i) - 2
                let bob: CGFloat = (float ? -8 : 8) * (i % 2 == 0 ? 1 : -1)
                let dx = CGFloat(offset) * 46
                let dy = CGFloat(abs(offset)) * 14 + bob
                CardView(card: card, width: 150)
                    .rotationEffect(.degrees(offset * 13), anchor: .bottom)
                    .offset(x: dx, y: dy)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) { float = true }
        }
    }
}
