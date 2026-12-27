import Foundation

nonisolated enum BotMove: Equatable {
    case play(cardId: Int, suit: Suit?)
    case market
    case lastCard
    case finishCombo
}

/// A street-smart computer player. It only looks at the same snapshot a human would see.
nonisolated enum WhotBot {
    static func move<R: RandomNumberGenerator>(for s: TableSnapshot, rng: inout R) -> BotMove {
        guard s.isMyTurn else { return .market }
        let playable = s.hand.filter { s.playableIds.contains($0.id) }
        if s.comboNumber != nil && playable.isEmpty { return .finishCombo }
        if playable.isEmpty { return .market }

        if s.settings.lastCardRule, s.hand.count == 2, let me = s.me, !me.calledLastCard {
            return .lastCard
        }

        if s.comboNumber != nil {
            // Mid-combo: keep dumping the number, but hold back spare WHOTs.
            if let card = playable.first, !(card.isWhot && s.comboCount >= 1) {
                return .play(cardId: card.id, suit: card.isWhot ? bestSuit(in: s.hand, excluding: card.id, rng: &rng) : nil)
            }
            return .finishCombo
        }

        let myIndex = s.seats.firstIndex { $0.id == s.viewerId } ?? 0
        let next = s.seats[(myIndex + 1) % s.seats.count]
        let danger = next.cardCount <= 2

        var best: Card?
        var bestScore = -Double.infinity
        for card in playable {
            var score = Double(card.points) * 0.6
            switch card.power(pickThree: s.settings.pickThree) {
            case .whot:
                score -= playable.count > 1 ? 60 : 0
            case .pickTwo, .pickThree:
                score += 25 + (danger ? 40 : 0)
            case .suspension:
                score += 18 + (danger ? 30 : 0)
            case .holdOn:
                score += s.hand.count > 2 ? 22 : 4
            case .generalMarket:
                score += s.hand.count > 2 ? 30 : 8
            case .none:
                break
            }
            if s.pendingPick > 0 { score += 100 }
            // Prefer cards whose shape we hold more of, so we keep options open.
            let sameSuit = s.hand.filter { $0.suit == card.suit && $0.id != card.id }.count
            score += Double(sameSuit) * 3
            score += Double.random(in: 0...6, using: &rng)
            if score > bestScore {
                bestScore = score
                best = card
            }
        }

        guard let card = best else { return .market }
        return .play(cardId: card.id, suit: card.isWhot ? bestSuit(in: s.hand, excluding: card.id, rng: &rng) : nil)
    }

    /// The shape the bot holds most of, so a WHOT call helps it next turn.
    private static func bestSuit<R: RandomNumberGenerator>(in hand: [Card], excluding id: Int, rng: inout R) -> Suit {
        let rest = hand.filter { $0.id != id && !$0.isWhot }
        let counts = Dictionary(grouping: rest, by: \.suit).mapValues(\.count)
        if let top = counts.max(by: { $0.value < $1.value })?.key { return top }
        return Suit.callable.randomElement(using: &rng) ?? .circle
    }
}
