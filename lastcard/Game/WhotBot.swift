import Foundation

nonisolated enum BotMove: Equatable {
    case play(cardId: Int, suit: Suit?)
    case market
    case lastCard
}

/// A street-smart computer player. It only looks at the same snapshot a human would see.
nonisolated enum WhotBot {
    static func move<R: RandomNumberGenerator>(for s: TableSnapshot, rng: inout R) -> BotMove {
        guard s.isMyTurn else { return .market }
        let playable = s.hand.filter { s.playableIds.contains($0.id) }
        if playable.isEmpty { return .market }

        if s.settings.lastCardRule, s.hand.count == 2, let me = s.me, !me.calledLastCard {
            return .lastCard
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
        var suit: Suit?
        if card.isWhot {
            let rest = s.hand.filter { $0.id != card.id && !$0.isWhot }
            let counts = Dictionary(grouping: rest, by: \.suit).mapValues(\.count)
            if let top = counts.max(by: { $0.value < $1.value })?.key {
                suit = top
            } else {
                suit = Suit.callable.randomElement(using: &rng) ?? .circle
            }
        }
        return .play(cardId: card.id, suit: suit)
    }
}
