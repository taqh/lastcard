import Foundation

/// The five Whot shapes, plus the wild WHOT card.
nonisolated enum Suit: String, Codable, CaseIterable, Hashable {
    case circle, triangle, cross, square, star, whot

    /// Shapes a player can call after playing a WHOT.
    static let callable: [Suit] = [.circle, .triangle, .cross, .square, .star]

    var name: String {
        switch self {
        case .circle: return "Circle"
        case .triangle: return "Triangle"
        case .cross: return "Cross"
        case .square: return "Square"
        case .star: return "Star"
        case .whot: return "Whot"
        }
    }

    var symbol: String {
        switch self {
        case .circle: return "●"
        case .triangle: return "▲"
        case .cross: return "✚"
        case .square: return "■"
        case .star: return "★"
        case .whot: return "W"
        }
    }

    var sortIndex: Int { Suit.allCases.firstIndex(of: self) ?? 0 }
}

/// What a card does when it lands on the pile.
nonisolated enum CardPower: String, Codable, Hashable {
    case none, holdOn, pickTwo, pickThree, suspension, generalMarket, whot

    var title: String {
        switch self {
        case .none: return ""
        case .holdOn: return "Hold On"
        case .pickTwo: return "Pick Two"
        case .pickThree: return "Pick Three"
        case .suspension: return "Suspension"
        case .generalMarket: return "General Market"
        case .whot: return "Whot"
        }
    }
}

nonisolated struct Card: Codable, Hashable, Identifiable {
    let id: Int
    let suit: Suit
    let number: Int

    init(id: Int, suit: Suit, number: Int) {
        self.id = id
        self.suit = suit
        self.number = number
    }

    var isWhot: Bool { suit == .whot }

    /// Points counted against you when you're caught holding this card. Stars count double.
    var points: Int { suit == .star ? number * 2 : number }

    var label: String { isWhot ? "WHOT 20" : "\(number) \(suit.name)" }

    func power(pickThree: Bool) -> CardPower {
        if isWhot { return .whot }
        switch number {
        case 1: return .holdOn
        case 2: return .pickTwo
        case 5: return pickThree ? .pickThree : .none
        case 8: return .suspension
        case 14: return .generalMarket
        default: return .none
        }
    }
}

nonisolated enum Deck {
    /// The standard 54-card Nigerian Whot deck.
    static func standard() -> [Card] {
        let layout: [(Suit, [Int])] = [
            (.circle, [1, 2, 3, 4, 5, 7, 8, 10, 11, 12, 13, 14]),
            (.triangle, [1, 2, 3, 4, 5, 7, 8, 10, 11, 12, 13, 14]),
            (.cross, [1, 2, 3, 5, 7, 10, 11, 13, 14]),
            (.square, [1, 2, 3, 5, 7, 10, 11, 13, 14]),
            (.star, [1, 2, 3, 4, 5, 7, 8]),
            (.whot, [20, 20, 20, 20, 20]),
        ]
        var cards: [Card] = []
        var nextId = 0
        for (suit, numbers) in layout {
            for n in numbers {
                cards.append(Card(id: nextId, suit: suit, number: n))
                nextId += 1
            }
        }
        return cards
    }
}

/// Small seedable RNG so games and tests can be replayed.
nonisolated struct SplitMix64: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
