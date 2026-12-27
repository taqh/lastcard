import Foundation

nonisolated enum GameMode: String, Codable, CaseIterable, Identifiable, Hashable {
    case classic, quickFire, owambe

    var id: String { rawValue }

    var title: String {
        switch self {
        case .classic: return "Classic"
        case .quickFire: return "Quick Fire"
        case .owambe: return "Owambe"
        }
    }

    var emoji: String {
        switch self {
        case .classic: return "🃏"
        case .quickFire: return "⚡️"
        case .owambe: return "🎉"
        }
    }

    var tagline: String {
        switch self {
        case .classic:
            return "Six cards each, defend Pick Two with a 2, call Last Card or pick two."
        case .quickFire:
            return "Four cards, no defending, no Last Card wahala. Over in minutes."
        case .owambe:
            return "Party mode: seven cards, 5 is Pick Three, stacking on, best of three."
        }
    }

    var preset: GameSettings {
        switch self {
        case .classic: return .classic
        case .quickFire: return .quickFire
        case .owambe: return .owambe
        }
    }
}

nonisolated struct GameSettings: Codable, Hashable {
    var mode: GameMode
    /// Cards dealt to each player.
    var handSize: Int
    /// A Pick Two (or Pick Three) can be blocked by playing another of the same number, passing the pile on.
    var defendPicks: Bool
    /// 5s act as Pick Three.
    var pickThree: Bool
    /// Going down to one card without calling "Last card!" costs you two cards.
    var lastCardRule: Bool
    /// When the market runs out the round ends and the lowest count wins. Off = reshuffle the pile.
    var tenderWhenMarketEmpty: Bool
    /// Play every card of one number in a single turn (three 12s, two Pick Twos…), or stop whenever.
    var playMultiple: Bool
    /// Rounds in a match (1, 3 or 5). The match ends early once someone has a majority of wins.
    var rounds: Int

    init(mode: GameMode, handSize: Int, defendPicks: Bool, pickThree: Bool, lastCardRule: Bool, tenderWhenMarketEmpty: Bool, playMultiple: Bool = true, rounds: Int) {
        self.mode = mode
        self.handSize = handSize
        self.defendPicks = defendPicks
        self.pickThree = pickThree
        self.lastCardRule = lastCardRule
        self.tenderWhenMarketEmpty = tenderWhenMarketEmpty
        self.playMultiple = playMultiple
        self.rounds = rounds
    }

    static let classic = GameSettings(mode: .classic, handSize: 6, defendPicks: true, pickThree: false, lastCardRule: true, tenderWhenMarketEmpty: true, rounds: 1)
    static let quickFire = GameSettings(mode: .quickFire, handSize: 4, defendPicks: false, pickThree: false, lastCardRule: false, tenderWhenMarketEmpty: true, rounds: 1)
    static let owambe = GameSettings(mode: .owambe, handSize: 7, defendPicks: true, pickThree: true, lastCardRule: true, tenderWhenMarketEmpty: false, rounds: 3)

    /// Clamp values that could come from an older or hand-edited save.
    var sanitized: GameSettings {
        var s = self
        s.handSize = min(max(s.handSize, 3), 8)
        if ![1, 3, 5].contains(s.rounds) { s.rounds = 1 }
        return s
    }

    var summary: String {
        var parts = ["\(handSize) cards"]
        if defendPicks { parts.append("defend on") }
        if pickThree { parts.append("5 = Pick Three") }
        if lastCardRule { parts.append("Last Card rule") }
        if playMultiple { parts.append("combos") }
        parts.append(tenderWhenMarketEmpty ? "Tender" : "reshuffle market")
        parts.append(rounds == 1 ? "1 round" : "best of \(rounds)")
        return parts.joined(separator: " · ")
    }
}

nonisolated extension GameSettings {
    /// House rules saved by 1.0 have no `playMultiple`.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            mode: try c.decode(GameMode.self, forKey: .mode),
            handSize: try c.decode(Int.self, forKey: .handSize),
            defendPicks: try c.decode(Bool.self, forKey: .defendPicks),
            pickThree: try c.decode(Bool.self, forKey: .pickThree),
            lastCardRule: try c.decode(Bool.self, forKey: .lastCardRule),
            tenderWhenMarketEmpty: try c.decode(Bool.self, forKey: .tenderWhenMarketEmpty),
            playMultiple: try c.decodeIfPresent(Bool.self, forKey: .playMultiple) ?? true,
            rounds: try c.decode(Int.self, forKey: .rounds)
        )
    }
}
