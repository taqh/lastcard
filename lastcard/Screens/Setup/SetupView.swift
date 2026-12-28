import Foundation
import SwiftUI

struct SetupView: View {
    @EnvironmentObject var model: AppModel
    let kind: AppModel.SetupKind

    var body: some View {
        ZStack {
            TableBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    HStack {
                        BackButton { model.screen = .home }
                        Spacer()
                    }
                    Text(kind == .solo ? "Play vs Computer" : "Host a table")
                        .font(.system(size: 46, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                    Text(kind == .solo
                         ? "Warm up against the street-smart bots before the real wahala starts."
                         : "Your Mac holds the deck. Friends nearby open Last Card and tap Join a table.")
                        .font(Theme.rounded(17, .medium))
                        .foregroundStyle(.white.opacity(0.8))

                    ModePicker(settings: $model.settings)
                    HouseRulesEditor(settings: $model.settings)

                    if kind == .solo {
                        HStack(spacing: 16) {
                            Text("Opponents").font(Theme.rounded(17, .bold)).foregroundStyle(.white)
                            ForEach(1...3, id: \.self) { n in
                                Button { model.botCount = n } label: {
                                    Text("\(n) bot\(n == 1 ? "" : "s")")
                                }
                                .buttonStyle(ChunkyButtonStyle(color: model.botCount == n ? Theme.gold : .white.opacity(0.14),
                                                               textColor: model.botCount == n ? Theme.ink : .white))
                            }
                        }
                    }

                    Button {
                        if kind == .solo { model.startSolo() } else { model.openTable() }
                    } label: {
                        Label(kind == .solo ? "Deal the cards" : "Open my table", systemImage: kind == .solo ? "suit.spade.fill" : "dot.radiowaves.left.and.right")
                    }
                    .buttonStyle(ChunkyButtonStyle(big: true))
                    .keyboardShortcut(.defaultAction)
                }
                .padding(.horizontal, 70)
                .padding(.vertical, 40)
                .frame(maxWidth: 980, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
        }
    }
}

struct ModePicker: View {
    @Binding var settings: GameSettings

    var body: some View {
        HStack(spacing: 16) {
            ForEach(GameMode.allCases) { mode in
                let selected = settings.mode == mode
                Button { settings = mode.preset } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(mode.emoji).font(.system(size: 34))
                        Text(mode.title).font(Theme.rounded(22, .black))
                        Text(mode.tagline).font(Theme.rounded(13, .medium)).opacity(0.8)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(selected ? Theme.ink : .white)
                    .padding(18)
                    .frame(maxWidth: .infinity, minHeight: 170, alignment: .topLeading)
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(selected ? Theme.gold : Color.black.opacity(0.28))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(selected ? Color.white.opacity(0.6) : Color.white.opacity(0.1), lineWidth: 2)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct HouseRulesEditor: View {
    @Binding var settings: GameSettings

    static func defendHint(_ rule: DefendRule) -> String {
        switch rule {
        case .off: return "No defending. A Pick Two means you pick."
        case .block: return "Your 2 cancels it, and the next player plays on."
        case .stack: return "Your 2 passes it on: the next player faces Pick Four."
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("HOUSE RULES").font(Theme.rounded(12, .heavy)).tracking(3).foregroundStyle(Theme.gold)
            HStack(alignment: .top, spacing: 40) {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle("5 is Pick Three", isOn: $settings.pickThree)
                    Toggle("Must call Last Card or pick two", isOn: $settings.lastCardRule)
                    Toggle("Tender when the market finishes", isOn: $settings.tenderWhenMarketEmpty)
                    Toggle("Combos: play all your cards of one number in a turn", isOn: $settings.playMultiple)
                }
                .toggleStyle(.switch)
                VStack(alignment: .leading, spacing: 14) {
                    Stepper("Cards each: \(settings.handSize)", value: $settings.handSize, in: 3...8)
                    VStack(alignment: .leading, spacing: 6) {
                        Picker("Defend Pick Two with a 2", selection: $settings.defend) {
                            ForEach(DefendRule.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 300)
                        Text(Self.defendHint(settings.defend))
                            .font(Theme.rounded(12, .medium))
                            .foregroundStyle(.white.opacity(0.65))
                    }
                    Picker("Rounds", selection: $settings.rounds) {
                        Text("1 round").tag(1)
                        Text("Best of 3").tag(3)
                        Text("Best of 5").tag(5)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 300)
                }
            }
            .font(Theme.rounded(15, .semibold))
            .foregroundStyle(.white)
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
    }
}
