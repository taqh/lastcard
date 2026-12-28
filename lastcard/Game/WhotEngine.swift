import Foundation

nonisolated struct Seat: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    var avatar: String
    var isBot: Bool

    init(id: String, name: String, avatar: String, isBot: Bool) {
        self.id = id
        self.name = name
        self.avatar = avatar
        self.isBot = isBot
    }
}

nonisolated struct PlayerState: Hashable {
    var seat: Seat
    var hand: [Card] = []
    var calledLastCard = false
    var roundWins = 0
    var totalPoints = 0

    var handPoints: Int { hand.reduce(0) { $0 + $1.points } }
}

nonisolated enum EventKind: String, Codable, Hashable {
    case roundStart, played, holdOn, pickTwo, pickThree, defended, suspension, generalMarket, whot
    case market, picked, lastCard, forgotLastCard, checkUp, tender, reshuffle, botTookSeat
    case combo
}

/// Cards of one number played in a single turn. Their powers add up and land together
/// when the player finishes (or runs out of that number).
nonisolated struct Combo: Codable, Hashable {
    var number: Int
    var cards: [Card] = []
    var calledSuit: Suit?
    /// The combo started as a defence against a Pick Two or Pick Three.
    var defending = false
}

nonisolated struct GameEvent: Codable, Hashable, Identifiable {
    var id: Int
    var kind: EventKind
    var playerId: String?
    var text: String
    var card: Card?
    var suit: Suit?
    var amount: Int?
}

nonisolated enum GamePhase: String, Codable, Hashable {
    case playing, roundOver, matchOver
}

nonisolated enum RoundEnd: String, Codable, Hashable {
    case checkUp, tender
}

nonisolated struct Standing: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    var avatar: String
    var cardsLeft: Int
    var points: Int
    var roundWins: Int
    var totalPoints: Int
}

nonisolated struct RoundResult: Codable, Hashable {
    var round: Int
    var winnerId: String?
    var reason: RoundEnd
    var standings: [Standing]
    var matchWinnerId: String?
}

nonisolated struct SeatView: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    var avatar: String
    var isBot: Bool
    var cardCount: Int
    var calledLastCard: Bool
    var roundWins: Int
    var totalPoints: Int
}

/// Everything one player is allowed to see about the table.
nonisolated struct TableSnapshot: Codable, Hashable {
    var viewerId: String
    var seats: [SeatView]
    var hand: [Card]
    var playableIds: [Int]
    var topCard: Card?
    var pileCount: Int
    var marketCount: Int
    var calledSuit: Suit?
    var pendingPick: Int
    var defendNumber: Int?
    /// While the current player is playing several cards of one number, that number.
    var comboNumber: Int?
    var comboCount: Int
    var currentPlayerId: String
    var phase: GamePhase
    var round: Int
    var settings: GameSettings
    var events: [GameEvent]
    var result: RoundResult?

    var isMyTurn: Bool { currentPlayerId == viewerId && phase == .playing }
    var me: SeatView? { seats.first { $0.id == viewerId } }
    var currentSeat: SeatView? { seats.first { $0.id == currentPlayerId } }
    func seat(_ id: String?) -> SeatView? { seats.first { $0.id == id } }
}

nonisolated enum WhotError: Error, Equatable {
    case notPlaying, notYourTurn, cardNotInHand, cannotPlayThat, mustCallSuit, unknownPlayer, finishComboFirst
}

/// The authoritative Whot game. The host (or the solo game) owns one of these;
/// everyone else only ever sees `TableSnapshot`s.
nonisolated struct WhotEngine {
    private(set) var players: [PlayerState]
    private(set) var market: [Card] = []
    private(set) var pile: [Card] = []
    private(set) var current = 0
    private(set) var calledSuit: Suit?
    private(set) var pendingPick = 0
    private(set) var defendNumber: Int?
    private(set) var combo: Combo?
    private(set) var phase: GamePhase = .playing
    private(set) var round = 1
    private(set) var events: [GameEvent] = []
    private(set) var result: RoundResult?
    private(set) var settings: GameSettings

    private var starter = 0
    private var nextEventId: Int
    private var rng: SplitMix64

    init(seats: [Seat], settings: GameSettings, seed: UInt64? = nil) {
        precondition((2...4).contains(seats.count), "Whot needs 2 to 4 players")
        players = seats.map { PlayerState(seat: $0) }
        self.settings = settings.sanitized
        let s = seed ?? UInt64.random(in: 0...UInt64.max)
        rng = SplitMix64(seed: s)
        // Event ids keep growing across matches so clients can tell new events from old ones.
        nextEventId = Int(Date().timeIntervalSince1970) * 10_000
        startRound()
    }

    var currentSeat: Seat { players[current].seat }
    var totalCards: Int { market.count + pile.count + players.reduce(0) { $0 + $1.hand.count } }

    func index(of id: String) -> Int? { players.firstIndex { $0.seat.id == id } }

    // MARK: Rounds

    private mutating func startRound() {
        var deck = Deck.standard()
        deck.shuffle(using: &rng)
        market = deck
        pile = []
        calledSuit = nil
        pendingPick = 0
        defendNumber = nil
        combo = nil
        result = nil
        phase = .playing
        for i in players.indices {
            players[i].hand = []
            players[i].calledLastCard = false
        }
        for _ in 0..<settings.handSize {
            for i in players.indices {
                players[i].hand.append(market.removeLast())
            }
        }
        // The starting card is always a plain one, so nobody gets punished by the deal.
        if let idx = market.lastIndex(where: { $0.power(pickThree: settings.pickThree) == .none }) {
            pile.append(market.remove(at: idx))
        } else {
            pile.append(market.removeLast())
        }
        current = starter % players.count
        log(.roundStart, "Round \(round): \(players[current].seat.name) starts on \(pile.last!.label)", player: current, card: pile.last)
    }

    mutating func nextRound() {
        guard phase == .roundOver else { return }
        round += 1
        starter += 1
        startRound()
    }

    mutating func restartMatch() {
        for i in players.indices {
            players[i].roundWins = 0
            players[i].totalPoints = 0
        }
        round = 1
        starter += 1
        startRound()
    }

    // MARK: Rules

    func canPlay(_ card: Card, by p: Int) -> Bool {
        guard phase == .playing, p == current else { return false }
        if let combo { return card.number == combo.number }
        if pendingPick > 0 {
            return settings.defendPicks && !card.isWhot && card.number == defendNumber
        }
        if card.isWhot { return true }
        if let need = calledSuit { return card.suit == need }
        guard let top = pile.last else { return true }
        return card.suit == top.suit || card.number == top.number
    }

    func playableCards(for p: Int) -> [Card] {
        players[p].hand.filter { canPlay($0, by: p) }
    }

    // MARK: Actions

    mutating func play(playerId: String, cardId: Int, calling suit: Suit? = nil) throws {
        guard phase == .playing else { throw WhotError.notPlaying }
        guard let p = index(of: playerId) else { throw WhotError.unknownPlayer }
        guard p == current else { throw WhotError.notYourTurn }
        guard let h = players[p].hand.firstIndex(where: { $0.id == cardId }) else { throw WhotError.cardNotInHand }
        let card = players[p].hand[h]
        guard canPlay(card, by: p) else { throw WhotError.cannotPlayThat }
        if card.isWhot {
            guard let s = suit, s != .whot else { throw WhotError.mustCallSuit }
        }

        players[p].hand.remove(at: h)
        pile.append(card)
        calledSuit = nil
        let name = players[p].seat.name

        var ongoing = combo ?? Combo(number: card.number, defending: pendingPick > 0)
        ongoing.cards.append(card)
        if card.isWhot { ongoing.calledSuit = suit }
        combo = ongoing

        if players[p].hand.isEmpty {
            log(.played, "\(name) played \(card.label)", player: p, card: card)
            combo = nil
            finishRound(winner: p, reason: .checkUp)
            return
        }

        // Holding more of the same number? With the house rule on, the turn stays open.
        if settings.playMultiple && players[p].hand.contains(where: { $0.number == card.number }) {
            log(.played, "\(name) played \(card.label)", player: p, card: card)
            return
        }
        resolveCombo(by: p)
    }

    /// Ends a combo early: the player has more of the number but chooses to stop.
    mutating func finishCombo(playerId: String) throws {
        guard phase == .playing else { throw WhotError.notPlaying }
        guard let p = index(of: playerId) else { throw WhotError.unknownPlayer }
        guard p == current else { throw WhotError.notYourTurn }
        guard combo != nil else { return }
        resolveCombo(by: p)
    }

    /// Applies the powers of every card played this turn, then passes the turn on.
    private mutating func resolveCombo(by p: Int) {
        guard let played = combo, let card = played.cards.last else { return }
        combo = nil
        let n = played.cards.count
        let name = players[p].seat.name
        let nextName = players[(p + 1) % players.count].seat.name
        let downToOne = players[p].hand.count == 1

        if n > 1 {
            log(.played, "\(name) played \(card.label)", player: p, card: card)
            let what = card.isWhot ? "WHOTs" : "\(card.number)s"
            log(.combo, "\(name) dropped \(n) \(what) in one go!", player: p, card: card, amount: n)
        }

        switch card.power(pickThree: settings.pickThree) {
        case .whot:
            let need = played.calledSuit ?? .circle
            calledSuit = need
            log(.whot, "\(name) played WHOT: I need \(need.name)!", player: p, card: card, suit: need)
            advance(1)
        case .holdOn:
            log(.holdOn, "\(name): Hold on! \(name) plays again", player: p, card: card)
        case .pickTwo, .pickThree:
            let each = card.number == 2 ? 2 : 3
            if played.defending && settings.defend == .block {
                // The first card cancels the pick. Any more in the combo are fresh picks for the next player.
                let fresh = each * (n - 1)
                pendingPick = fresh
                defendNumber = fresh > 0 ? card.number : nil
                let what = each == 2 ? "Pick Two" : "Pick Three"
                let rest = fresh > 0 ? " \(nextName) now faces Pick \(Self.words(fresh))" : " \(nextName) plays on"
                log(.defended, "\(name) blocked the \(what)!" + rest, player: p, card: card, amount: fresh)
                advance(1)
                break
            }
            let total = each * n
            pendingPick += total
            defendNumber = card.number
            if played.defending {
                log(.defended, "\(name) defended! \(nextName) now faces Pick \(pendingPick)", player: p, card: card, amount: pendingPick)
            } else {
                log(each == 2 ? .pickTwo : .pickThree, "\(name): Pick \(Self.words(total))! \(nextName) picks \(total)", player: p, card: card, amount: total)
            }
            advance(1)
        case .suspension:
            let skipped = min(n, players.count - 1)
            let who = skipped == 1 ? "\(nextName) misses a turn" : "the next \(skipped) players miss a turn"
            log(.suspension, "\(name): Suspension! \(who)", player: p, card: card, amount: skipped)
            advance(1 + skipped)
        case .generalMarket:
            log(.generalMarket, n == 1 ? "\(name): General market! Everybody picks one" : "\(name): General market ×\(n)! Everybody picks \(n)", player: p, card: card, amount: n)
            for k in 1..<players.count {
                draw(n, for: (p + k) % players.count)
                if phase != .playing { return }
            }
        case .none:
            if n == 1 { log(.played, "\(name) played \(card.label)", player: p, card: card) }
            advance(1)
        }

        if settings.lastCardRule && downToOne && !players[p].calledLastCard {
            log(.forgotLastCard, "\(name) forgot to call Last Card! Pick two", player: p, amount: 2)
            draw(2, for: p)
            if phase != .playing { return }
        }
        players[p].calledLastCard = false
    }

    private static func words(_ n: Int) -> String {
        switch n {
        case 2: return "two"
        case 3: return "three"
        case 4: return "four"
        case 6: return "six"
        default: return "\(n)"
        }
    }

    /// Go to market: pick one card, or take the pending Pick Two / Pick Three. Either way the turn ends.
    mutating func goMarket(playerId: String) throws {
        guard phase == .playing else { throw WhotError.notPlaying }
        guard let p = index(of: playerId) else { throw WhotError.unknownPlayer }
        guard p == current else { throw WhotError.notYourTurn }
        guard combo == nil else { throw WhotError.finishComboFirst }
        let name = players[p].seat.name
        if pendingPick > 0 {
            let n = pendingPick
            pendingPick = 0
            defendNumber = nil
            log(.picked, "\(name) picks \(n) from market", player: p, amount: n)
            draw(n, for: p)
        } else {
            log(.market, "\(name) went to market", player: p, amount: 1)
            draw(1, for: p)
        }
        guard phase == .playing else { return }
        advance(1)
    }

    mutating func callLastCard(playerId: String) throws {
        guard phase == .playing else { throw WhotError.notPlaying }
        guard let p = index(of: playerId) else { throw WhotError.unknownPlayer }
        guard players[p].hand.count <= 2, !players[p].calledLastCard else { return }
        players[p].calledLastCard = true
        log(.lastCard, "\(players[p].seat.name): Last card!", player: p)
    }

    /// A human left mid-game: a bot keeps their seat (and their cards) warm.
    mutating func handToBot(playerId: String) {
        guard let p = index(of: playerId), !players[p].seat.isBot else { return }
        players[p].seat.isBot = true
        log(.botTookSeat, "\(players[p].seat.name) left. A bot is playing their cards", player: p)
    }

    // MARK: Internals

    private mutating func advance(_ steps: Int) {
        current = (current + steps) % players.count
    }

    private mutating func draw(_ n: Int, for p: Int) {
        for _ in 0..<n {
            if market.isEmpty {
                if settings.tenderWhenMarketEmpty {
                    tender()
                    return
                }
                reshuffle()
                if market.isEmpty {
                    tender()
                    return
                }
            }
            players[p].hand.append(market.removeLast())
        }
        if players[p].hand.count > 2 { players[p].calledLastCard = false }
    }

    private mutating func reshuffle() {
        guard pile.count > 1 else { return }
        let top = pile.removeLast()
        var rest = pile
        rest.shuffle(using: &rng)
        market = rest
        pile = [top]
        log(.reshuffle, "Market ran dry. The pile is shuffled back in")
    }

    private mutating func tender() {
        let order = players.indices.sorted { a, b in
            (players[a].handPoints, players[a].hand.count, a) < (players[b].handPoints, players[b].hand.count, b)
        }
        finishRound(winner: order[0], reason: .tender)
    }

    private mutating func finishRound(winner w: Int, reason: RoundEnd) {
        combo = nil
        pendingPick = 0
        defendNumber = nil
        players[w].roundWins += 1
        for i in players.indices where i != w {
            players[i].totalPoints += players[i].handPoints
        }
        let name = players[w].seat.name
        switch reason {
        case .checkUp:
            log(.checkUp, "\(name): CHECK UP! 🎉", player: w)
        case .tender:
            log(.tender, "Market finished. Tender! \(name) has the lowest count (\(players[w].handPoints))", player: w)
        }

        let matchOver = round >= settings.rounds || players[w].roundWins > settings.rounds / 2
        phase = matchOver ? .matchOver : .roundOver

        let standings = players.indices
            .sorted { a, b in
                if a == w { return true }
                if b == w { return false }
                return (players[a].handPoints, a) < (players[b].handPoints, b)
            }
            .map { i -> Standing in
                let pl = players[i]
                return Standing(id: pl.seat.id, name: pl.seat.name, avatar: pl.seat.avatar, cardsLeft: pl.hand.count,
                                points: pl.handPoints, roundWins: pl.roundWins, totalPoints: pl.totalPoints)
            }
        var matchWinner: String?
        if matchOver {
            let best = players.indices.min { a, b in
                (-players[a].roundWins, players[a].totalPoints, a) < (-players[b].roundWins, players[b].totalPoints, b)
            }
            matchWinner = best.map { players[$0].seat.id }
        }
        result = RoundResult(round: round, winnerId: players[w].seat.id, reason: reason, standings: standings, matchWinnerId: matchWinner)
    }

    private mutating func log(_ kind: EventKind, _ text: String, player: Int? = nil, card: Card? = nil, suit: Suit? = nil, amount: Int? = nil) {
        nextEventId += 1
        let pid = player.map { players[$0].seat.id }
        events.append(GameEvent(id: nextEventId, kind: kind, playerId: pid, text: text, card: card, suit: suit, amount: amount))
        if events.count > 80 { events.removeFirst(events.count - 80) }
    }

    // MARK: Views

    func snapshot(for viewerId: String) -> TableSnapshot {
        let vi = index(of: viewerId)
        let hand = vi.map { players[$0].hand } ?? []
        var playable: [Int] = []
        if let vi, vi == current, phase == .playing {
            playable = hand.filter { canPlay($0, by: vi) }.map(\.id)
        }
        return TableSnapshot(
            viewerId: viewerId,
            seats: players.map {
                SeatView(id: $0.seat.id, name: $0.seat.name, avatar: $0.seat.avatar, isBot: $0.seat.isBot,
                         cardCount: $0.hand.count, calledLastCard: $0.calledLastCard,
                         roundWins: $0.roundWins, totalPoints: $0.totalPoints)
            },
            hand: hand,
            playableIds: playable,
            topCard: pile.last,
            pileCount: pile.count,
            marketCount: market.count,
            calledSuit: calledSuit,
            pendingPick: pendingPick,
            defendNumber: defendNumber,
            comboNumber: combo?.number,
            comboCount: combo?.cards.count ?? 0,
            currentPlayerId: players[current].seat.id,
            phase: phase,
            round: round,
            settings: settings,
            events: Array(events.suffix(30)),
            result: result
        )
    }

    // MARK: Testing

    /// Set up an exact table. Only used by tests.
    mutating func rig(hands: [[Card]], top: Card, market: [Card], current: Int = 0) {
        for i in players.indices {
            players[i].hand = i < hands.count ? hands[i] : []
            players[i].calledLastCard = false
        }
        pile = [top]
        self.market = market
        self.current = current
        calledSuit = nil
        pendingPick = 0
        defendNumber = nil
        combo = nil
        phase = .playing
        result = nil
    }
}
