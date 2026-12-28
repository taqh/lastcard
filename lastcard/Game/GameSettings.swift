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

/// What happens when someone answers a Pick Two (or Pick Three) with their own.
nonisolated enum DefendRule: String, Codable, CaseIterable, Identifiable, Hashable {
    /// No defending: you pick.
    case off
    /// Your card cancels the pick, and the next player plays normally.
    case block
    /// Your card passes the pick on, bigger: the next player faces Pick Four, and so on.
    case stack

    var id: String { rawValue }

    var title: String {
        switch self {
        case .off: return "Off"
        case .block: return "Block"
        case .stack: return "Stack"
        }
    }
}

nonisolated struct GameSettings: Codable, Hashable {
    var mode: GameMode
    /// Cards dealt to each player.
    var handSize: Int
    /// Whether a Pick Two (or Pick Three) can be answered with another of the same number, and what that does.
    var defend: DefendRule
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

    init(mode: GameMode, handSize: Int, defend: DefendRule, pickThree: Bool, lastCardRule: Bool, tenderWhenMarketEmpty: Bool, playMultiple: Bool = true, rounds: Int) {
        self.mode = mode
        self.handSize = handSize
        self.defend = defend
        self.pickThree = pickThree
        self.lastCardRule = lastCardRule
        self.tenderWhenMarketEmpty = tenderWhenMarketEmpty
        self.playMultiple = playMultiple
        self.rounds = rounds
    }

    /// Defending of either kind is on.
    var defendPicks: Bool { defend != .off }

    static let classic = GameSettings(mode: .classic, handSize: 6, defend: .stack, pickThree: false, lastCardRule: true, tenderWhenMarketEmpty: true, rounds: 1)
    static let quickFire = GameSettings(mode: .quickFire, handSize: 4, defend: .off, pickThree: false, lastCardRule: false, tenderWhenMarketEmpty: true, rounds: 1)
    static let owambe = GameSettings(mode: .owambe, handSize: 7, defend: .stack, pickThree: true, lastCardRule: true, tenderWhenMarketEmpty: false, rounds: 3)

    /// Clamp values that could come from an older or hand-edited save.
    var sanitized: GameSettings {
        var s = self
        s.handSize = min(max(s.handSize, 3), 8)
        if ![1, 3, 5].contains(s.rounds) { s.rounds = 1 }
        return s
    }

    var summary: String {
        var parts = ["\(handSize) cards"]
        switch defend {
        case .off: break
        case .block: parts.append("defend: block")
        case .stack: parts.append("defend: stack")
        }
        if pickThree { parts.append("5 = Pick Three") }
        if lastCardRule { parts.append("Last Card rule") }
        if playMultiple { parts.append("combos") }
        parts.append(tenderWhenMarketEmpty ? "Tender" : "reshuffle market")
        parts.append(rounds == 1 ? "1 round" : "best of \(rounds)")
        return parts.joined(separator: " · ")
    }
}

nonisolated extension GameSettings {
    private enum CodingKeys: String, CodingKey {
        case mode, handSize, defend, defendPicks, pickThree, lastCardRule, tenderWhenMarketEmpty, playMultiple, rounds
    }

    /// House rules saved by 1.0 have no `playMultiple`, and 1.0 and 1.1 have only `defendPicks` (on meant Stack).
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let defend: DefendRule
        if let saved = try c.decodeIfPresent(DefendRule.self, forKey: .defend) {
            defend = saved
        } else {
            defend = try c.decode(Bool.self, forKey: .defendPicks) ? .stack : .off
        }
        self.init(
            mode: try c.decode(GameMode.self, forKey: .mode),
            handSize: try c.decode(Int.self, forKey: .handSize),
            defend: defend,
            pickThree: try c.decode(Bool.self, forKey: .pickThree),
            lastCardRule: try c.decode(Bool.self, forKey: .lastCardRule),
            tenderWhenMarketEmpty: try c.decode(Bool.self, forKey: .tenderWhenMarketEmpty),
            playMultiple: try c.decodeIfPresent(Bool.self, forKey: .playMultiple) ?? true,
            rounds: try c.decode(Int.self, forKey: .rounds)
        )
    }

    /// Also writes `defendPicks`, so a 1.1 Mac at the same table can still read the rules.
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(mode, forKey: .mode)
        try c.encode(handSize, forKey: .handSize)
        try c.encode(defend, forKey: .defend)
        try c.encode(defendPicks, forKey: .defendPicks)
        try c.encode(pickThree, forKey: .pickThree)
        try c.encode(lastCardRule, forKey: .lastCardRule)
        try c.encode(tenderWhenMarketEmpty, forKey: .tenderWhenMarketEmpty)
        try c.encode(playMultiple, forKey: .playMultiple)
        try c.encode(rounds, forKey: .rounds)
    }
}
