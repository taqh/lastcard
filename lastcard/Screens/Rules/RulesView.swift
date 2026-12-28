import Foundation
import SwiftUI

struct RulesView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    var asSheet = false

    var body: some View {
        ZStack {
            TableBackground()
            VStack(spacing: 0) {
                HStack {
                    if asSheet {
                        Spacer()
                        Button("Done") { dismiss() }
                            .buttonStyle(ChunkyButtonStyle())
                            .keyboardShortcut(.defaultAction)
                    } else {
                        BackButton { model.screen = .home }
                        Spacer()
                    }
                }
                .padding(.horizontal, 40)
                .padding(.top, asSheet ? 20 : 30)
                ScrollView {
                    RulesContent()
                        .padding(.horizontal, 60)
                        .padding(.vertical, 30)
                        .frame(maxWidth: 940, alignment: .leading)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }
}

struct RulesContent: View {
    private func card(_ suit: Suit, _ n: Int) -> Card { Card(id: -(suit.sortIndex * 100 + n), suit: suit, number: n) }

    var body: some View {
        VStack(alignment: .leading, spacing: 34) {
            VStack(alignment: .leading, spacing: 8) {
                Text("HOW TO PLAY").font(Theme.rounded(13, .heavy)).tracking(4).foregroundStyle(Theme.gold)
                Text("Naija Whot, the short version")
                    .font(.system(size: 44, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                Text("Get rid of all your cards first and shout Check Up! Everything else is how you make life hard for the person next to you.")
                    .font(Theme.rounded(17, .medium))
                    .foregroundStyle(.white.opacity(0.85))
            }

            RuleSection(title: "The deck", icon: "rectangle.stack.fill") {
                Text("54 cards in five shapes: **Circle, Triangle, Cross, Square and Star**, numbered 1 to 14 (not every number exists in every shape), plus five wild **WHOT 20** cards.")
                HStack(spacing: 14) {
                    ForEach([card(.circle, 7), card(.triangle, 4), card(.cross, 11), card(.square, 13), card(.star, 3), card(.whot, 20)]) {
                        CardView(card: $0, width: 82)
                    }
                }
                .padding(.top, 6)
            }

            RuleSection(title: "Your turn", icon: "hand.tap.fill") {
                Text("Play **one** card that matches the card on the table by **shape** or by **number**. A 7 Circle can go on any Circle, or on any 7.")
                Text("Can't play, or don't want to? **Go to market**: pick one card and your turn ends.")
            }

            RuleSection(title: "Special cards", icon: "sparkles") {
                SpecialRow(card: card(.circle, 1), title: "1 · Hold On", text: "You play again straight away. No follow-up? Go to market.")
                SpecialRow(card: card(.triangle, 2), title: "2 · Pick Two", text: "The next player picks two cards and loses their turn. With **Defend** set to **Block**, they can play their own 2 to cancel it. With **Stack**, their 2 passes it on and the next person faces Pick Four, and so on.")
                SpecialRow(card: card(.star, 5), title: "5 · Pick Three (house rule)", text: "Same idea with three cards, and Defend works the same way with a 5. Turn it on in House Rules or play Owambe mode.", pickThree: true)
                SpecialRow(card: card(.cross, 8), title: "8 · Suspension", text: "The next player is skipped. With two players, that means you go again.")
                SpecialRow(card: card(.square, 14), title: "14 · General Market", text: "Everybody else picks one card from the market, and you play again.")
                SpecialRow(card: card(.whot, 20), title: "20 · WHOT", text: "Wild. Play it on anything (except an incoming Pick Two) and call the shape you need. The next player must play that shape or another WHOT.")
            }

            RuleSection(title: "Combos (house rule, on by default)", icon: "square.stack.3d.up.fill") {
                Text("Holding more than one card of the same number? Play them **one after the other in the same turn**, in any shape: a 12 Star, then a 12 Square, then a 12 Circle. Stop whenever you like with **Done** (or press D).")
                Text("Specials add up and land together when you finish: two Pick Twos make Pick Four, two Suspensions skip two players, two General Markets make everybody pick two. A combo of 2s can also defend a Pick Two.")
            }

            RuleSection(title: "Last card and Check Up", icon: "megaphone.fill") {
                Text("When you're down to **two cards**, tap **Last card!** (or press L) before you play. Get down to one card without calling it and you **pick two** as punishment.")
                Text("Play your final card and it's **Check Up!** You win the round.")
            }

            RuleSection(title: "Market finished? Tender!", icon: "cart.fill") {
                Text("If someone needs to go to market and it's empty, it's **Tender**: everybody counts the cards in their hand and the **lowest total wins** the round.")
                Text("Cards count their number. **Stars count double** and a **WHOT counts 20**, so don't sit on them. Prefer to keep playing? Turn Tender off and the pile gets shuffled back into the market.")
            }

            RuleSection(title: "Matches and scoring", icon: "trophy.fill") {
                Text("A match is 1 round, or best of 3 or 5. Whatever's left in the losers' hands is added to their total. Most round wins takes the match, and the lowest total breaks a tie.")
            }

            RuleSection(title: "Modes", icon: "dial.medium.fill") {
                ForEach(GameMode.allCases) { mode in
                    HStack(alignment: .top, spacing: 12) {
                        Text(mode.emoji).font(.system(size: 26))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(mode.title).font(Theme.rounded(17, .heavy))
                            Text(mode.tagline).opacity(0.85)
                        }
                    }
                }
                Text("Every rule can be switched on or off in **House Rules** before you deal.").opacity(0.85)
            }

            RuleSection(title: "Playing together", icon: "dot.radiowaves.left.and.right") {
                Text("One Mac taps **Host a table**, everyone else taps **Join a table**. Same Wi-Fi works best, but Macs sitting next to each other can find each other without it. When macOS asks to find devices on your local network, tap **Allow**.")
                Text("Empty seats can be filled with bots. If someone's laptop dies mid-game, a bot keeps their seat warm.")
            }

            RuleSection(title: "Shortcuts", icon: "keyboard") {
                Text("**M** go to market · **D** done with a combo · **L** last card · **1 to 5** pick a shape after a WHOT · **Esc** cancel")
            }
        }
        .foregroundStyle(.white)
    }
}

struct RuleSection<Content: View>: View {
    let title: String
    let icon: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: icon)
                .font(Theme.rounded(24, .black))
                .foregroundStyle(Theme.gold)
            VStack(alignment: .leading, spacing: 10) {
                content
            }
            .font(Theme.rounded(16, .medium))
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel(opacity: 0.25, radius: 22)
    }
}

struct SpecialRow: View {
    let card: Card
    let title: String
    let text: String
    var pickThree = false

    var body: some View {
        HStack(alignment: .center, spacing: 18) {
            CardView(card: card, width: 70, pickThree: pickThree)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(Theme.rounded(18, .heavy))
                Text(LocalizedStringKey(text)).opacity(0.88)
            }
        }
    }
}
