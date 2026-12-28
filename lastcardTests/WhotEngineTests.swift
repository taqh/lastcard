import Foundation
import Testing
@testable import LastCard

@Suite("Whot rules")
struct WhotEngineTests {
    private func seats(_ n: Int) -> [Seat] {
        (0..<n).map { Seat(id: "p\($0)", name: "P\($0)", avatar: "🦁", isBot: false) }
    }

    private func c(_ suit: Suit, _ n: Int, _ id: Int) -> Card { Card(id: id, suit: suit, number: n) }

    private func market(_ n: Int) -> [Card] { (0..<n).map { c(.square, 10, 100 + $0) } }

    private func failure(_ body: () throws -> Void) -> WhotError? {
        do {
            try body()
            return nil
        } catch {
            return error as? WhotError
        }
    }

    @Test("The deck has 54 cards and five WHOTs")
    func deckComposition() {
        let deck = Deck.standard()
        #expect(deck.count == 54)
        #expect(deck.filter(\.isWhot).count == 5)
        #expect(Set(deck.map(\.id)).count == 54)
        #expect(deck.filter { $0.suit == .star }.count == 7)
        #expect(Card(id: 0, suit: .star, number: 7).points == 14)
    }

    @Test("Every deal starts on a plain card")
    func dealStartsPlain() {
        for seed in 0..<50 {
            let e = WhotEngine(seats: seats(4), settings: .classic, seed: UInt64(seed))
            #expect(e.totalCards == 54)
            #expect(e.players.allSatisfy { $0.hand.count == 6 })
            #expect(e.pile.last?.power(pickThree: false) == CardPower.none)
        }
    }

    @Test("A card matches by shape or by number")
    func matchShapeOrNumber() throws {
        var e = WhotEngine(seats: seats(2), settings: .classic, seed: 1)
        e.rig(hands: [[c(.circle, 3, 1), c(.star, 7, 2), c(.cross, 11, 3)], [c(.square, 4, 9)]],
              top: c(.circle, 7, 50), market: market(1))
        #expect(e.canPlay(c(.circle, 3, 1), by: 0))
        #expect(e.canPlay(c(.star, 7, 2), by: 0))
        #expect(!e.canPlay(c(.cross, 11, 3), by: 0))
        let mismatch = failure { try e.play(playerId: "p0", cardId: 3) }
        #expect(mismatch == .cannotPlayThat)
        try e.play(playerId: "p0", cardId: 2)
        #expect(e.current == 1)
        let outOfTurn = failure { try e.play(playerId: "p0", cardId: 1) }
        #expect(outOfTurn == .notYourTurn)
    }

    @Test("Pick Two can be defended and stacks")
    func pickTwoStacks() throws {
        var e = WhotEngine(seats: seats(3), settings: .classic, seed: 1)
        e.rig(hands: [[c(.circle, 2, 1), c(.star, 3, 2)], [c(.triangle, 2, 3), c(.cross, 5, 4)], [c(.square, 3, 5), c(.star, 1, 6)]],
              top: c(.circle, 7, 50), market: market(10))
        try e.play(playerId: "p0", cardId: 1)
        #expect(e.pendingPick == 2)
        #expect(!e.canPlay(c(.cross, 5, 4), by: 1))
        try e.play(playerId: "p1", cardId: 3)
        #expect(e.pendingPick == 4)
        #expect(e.current == 2)
        try e.goMarket(playerId: "p2")
        #expect(e.players[2].hand.count == 6)
        #expect(e.pendingPick == 0)
        #expect(e.current == 0)
    }

    @Test("Without Defend, a 2 can't block a Pick Two")
    func noDefendWhenOff() throws {
        var e = WhotEngine(seats: seats(2), settings: .quickFire, seed: 1)
        e.rig(hands: [[c(.circle, 2, 1), c(.star, 3, 2)], [c(.triangle, 2, 3)]], top: c(.circle, 7, 50), market: market(5))
        try e.play(playerId: "p0", cardId: 1)
        #expect(!e.canPlay(c(.triangle, 2, 3), by: 1))
    }

    @Test("A WHOT needs a called shape, and the next player must follow it")
    func whotCallsShape() throws {
        var e = WhotEngine(seats: seats(2), settings: .classic, seed: 1)
        e.rig(hands: [[c(.whot, 20, 1), c(.star, 3, 2), c(.star, 4, 7)], [c(.circle, 4, 3), c(.star, 13, 4)]],
              top: c(.circle, 7, 50), market: market(5))
        let noShape = failure { try e.play(playerId: "p0", cardId: 1) }
        #expect(noShape == .mustCallSuit)
        try e.play(playerId: "p0", cardId: 1, calling: .star)
        #expect(e.calledSuit == .star)
        #expect(!e.canPlay(c(.circle, 4, 3), by: 1))
        #expect(e.canPlay(c(.star, 13, 4), by: 1))
    }

    @Test("Hold On and General Market keep the turn")
    func holdOnAndGeneralMarket() throws {
        var e = WhotEngine(seats: seats(3), settings: .classic, seed: 1)
        e.rig(hands: [[c(.circle, 1, 1), c(.circle, 14, 2), c(.circle, 3, 8), c(.star, 4, 9)], [c(.square, 4, 3)], [c(.square, 5, 4)]],
              top: c(.circle, 7, 50), market: market(10))
        try e.play(playerId: "p0", cardId: 1)
        #expect(e.current == 0)
        try e.play(playerId: "p0", cardId: 2)
        #expect(e.current == 0)
        #expect(e.players[1].hand.count == 2)
        #expect(e.players[2].hand.count == 2)
    }

    @Test("Suspension skips the next player")
    func suspensionSkips() throws {
        var e = WhotEngine(seats: seats(3), settings: .classic, seed: 1)
        e.rig(hands: [[c(.circle, 8, 1), c(.star, 3, 2)], [c(.square, 4, 3)], [c(.square, 5, 4)]],
              top: c(.circle, 7, 50), market: market(10))
        try e.play(playerId: "p0", cardId: 1)
        #expect(e.current == 2)
    }

    @Test("Forgetting Last Card costs two cards")
    func forgottenLastCard() throws {
        var e = WhotEngine(seats: seats(2), settings: .classic, seed: 1)
        // Two different numbers, so this is never a combo.
        e.rig(hands: [[c(.circle, 3, 1), c(.star, 4, 2)], [c(.square, 4, 3)]], top: c(.circle, 7, 50), market: market(10))
        try e.play(playerId: "p0", cardId: 1)
        #expect(e.players[0].hand.count == 3)

        var f = WhotEngine(seats: seats(2), settings: .classic, seed: 1)
        f.rig(hands: [[c(.circle, 3, 1), c(.star, 4, 2)], [c(.square, 4, 3)]], top: c(.circle, 7, 50), market: market(10))
        try f.callLastCard(playerId: "p0")
        try f.play(playerId: "p0", cardId: 1)
        #expect(f.players[0].hand.count == 1)
    }

    @Test("Playing your last card is Check Up")
    func checkUpEndsRound() throws {
        var e = WhotEngine(seats: seats(2), settings: .classic, seed: 1)
        e.rig(hands: [[c(.circle, 3, 1)], [c(.star, 4, 3), c(.whot, 20, 4)]], top: c(.circle, 7, 50), market: market(10))
        try e.play(playerId: "p0", cardId: 1)
        #expect(e.phase == .matchOver)
        #expect(e.result?.winnerId == "p0")
        #expect(e.result?.reason == .checkUp)
        #expect(e.players[1].totalPoints == 28)
    }

    @Test("An empty market means Tender, and the lowest count wins")
    func tenderWhenMarketEmpty() throws {
        var e = WhotEngine(seats: seats(2), settings: .classic, seed: 1)
        e.rig(hands: [[c(.cross, 13, 1)], [c(.star, 4, 3), c(.whot, 20, 4)]], top: c(.circle, 7, 50), market: [])
        try e.goMarket(playerId: "p0")
        #expect(e.phase == .matchOver)
        #expect(e.result?.reason == .tender)
        #expect(e.result?.winnerId == "p0")
    }

    @Test("A player's view hides everyone else's hand and survives the wire")
    func snapshotHidesHands() {
        let e = WhotEngine(seats: seats(3), settings: .classic, seed: 3)
        let s = e.snapshot(for: "p1")
        #expect(s.hand == e.players[1].hand)
        #expect(s.seats.map(\.cardCount) == [6, 6, 6])
        if s.currentPlayerId != "p1" { #expect(s.playableIds.isEmpty) }
        let data = Wire.encode(HostMessage.table(s))
        #expect(data.flatMap { Wire.decode(HostMessage.self, from: $0) } == .table(s))
    }

    @Test("Bots finish 600 games under every rule set without losing a card")
    func botsFinishGames() throws {
        var rng = SplitMix64(seed: 42)
        let configs: [GameSettings] = [.classic, .quickFire, .owambe]
        for game in 0..<600 {
            var settings = configs[game % configs.count]
            settings.tenderWhenMarketEmpty = game % 2 == 0
            settings.playMultiple = game % 4 != 1
            if game % 5 == 2 { settings.defend = .block }
            let players = seats(2 + game % 3).map { seat -> Seat in
                var s = seat
                s.isBot = true
                return s
            }
            var e = WhotEngine(seats: players, settings: settings, seed: UInt64(game))
            var moves = 0
            while e.phase != .matchOver {
                if e.phase == .roundOver { e.nextRound(); continue }
                let id = e.currentSeat.id
                switch WhotBot.move(for: e.snapshot(for: id), rng: &rng) {
                case let .play(cardId, suit): try e.play(playerId: id, cardId: cardId, calling: suit)
                case .market: try e.goMarket(playerId: id)
                case .lastCard: try e.callLastCard(playerId: id)
                case .finishCombo: try e.finishCombo(playerId: id)
                }
                #expect(e.totalCards == 54)
                moves += 1
                if moves > 20_000 { Issue.record("Game \(game) never ended"); break }
            }
            #expect(e.result?.matchWinnerId != nil)
        }
    }

    // MARK: Combos

    private var noLastCard: GameSettings {
        var s = GameSettings.classic
        s.lastCardRule = false
        return s
    }

    @Test("Cards of one number can all go down in one turn")
    func comboOfOneNumber() throws {
        var e = WhotEngine(seats: seats(2), settings: noLastCard, seed: 1)
        e.rig(hands: [[c(.star, 12, 1), c(.square, 13, 9), c(.circle, 12, 2), c(.triangle, 12, 3), c(.cross, 3, 4)], [c(.square, 4, 5)]],
              top: c(.triangle, 12, 50), market: market(5))
        try e.play(playerId: "p0", cardId: 1)
        #expect(e.current == 0)
        #expect(e.combo?.number == 12)
        #expect(!e.canPlay(c(.square, 13, 9), by: 0))
        #expect(e.canPlay(c(.circle, 12, 2), by: 0))
        try e.play(playerId: "p0", cardId: 2)
        try e.play(playerId: "p0", cardId: 3)
        #expect(e.combo == nil)
        #expect(e.current == 1)
        #expect(e.pile.count == 4)
        #expect(e.events.last(where: { $0.kind == .combo })?.amount == 3)
    }

    @Test("A combo can stop early with Done")
    func comboStopsEarly() throws {
        var e = WhotEngine(seats: seats(2), settings: noLastCard, seed: 1)
        e.rig(hands: [[c(.star, 12, 1), c(.circle, 12, 2), c(.cross, 3, 4)], [c(.square, 4, 5)]],
              top: c(.triangle, 12, 50), market: market(5))
        try e.play(playerId: "p0", cardId: 1)
        let early = failure { try e.goMarket(playerId: "p0") }
        #expect(early == .finishComboFirst)
        try e.finishCombo(playerId: "p0")
        #expect(e.current == 1)
        #expect(e.players[0].hand.contains { $0.id == 2 })
    }

    @Test("Two Pick Twos together make Pick Four")
    func pickTwoCombo() throws {
        var e = WhotEngine(seats: seats(2), settings: noLastCard, seed: 1)
        e.rig(hands: [[c(.circle, 2, 1), c(.star, 2, 2), c(.cross, 5, 3)], [c(.square, 4, 5)]],
              top: c(.circle, 7, 50), market: market(10))
        try e.play(playerId: "p0", cardId: 1)
        try e.play(playerId: "p0", cardId: 2)
        #expect(e.pendingPick == 4)
        #expect(e.current == 1)
        try e.goMarket(playerId: "p1")
        #expect(e.players[1].hand.count == 5)
    }

    @Test("Two Suspensions skip two players")
    func suspensionCombo() throws {
        var e = WhotEngine(seats: seats(4), settings: noLastCard, seed: 1)
        e.rig(hands: [[c(.circle, 8, 1), c(.triangle, 8, 2), c(.cross, 5, 3)], [c(.square, 4, 5)], [c(.square, 5, 6)], [c(.square, 7, 7)]],
              top: c(.circle, 7, 50), market: market(10))
        try e.play(playerId: "p0", cardId: 1)
        try e.play(playerId: "p0", cardId: 2)
        #expect(e.current == 3)
    }

    @Test("Two Suspensions with two players come back round to you")
    func suspensionComboWithTwoPlayers() throws {
        var e = WhotEngine(seats: seats(2), settings: noLastCard, seed: 1)
        e.rig(hands: [[c(.circle, 8, 1), c(.triangle, 8, 2), c(.cross, 5, 3)], [c(.square, 4, 5)]],
              top: c(.circle, 7, 50), market: market(10))
        try e.play(playerId: "p0", cardId: 1)
        try e.play(playerId: "p0", cardId: 2)
        #expect(e.current == 0)
    }

    @Test("House rules saved by 1.0 survive the update")
    func settingsFromFirstRelease() throws {
        let saved = #"{"mode":"classic","handSize":7,"defendPicks":false,"pickThree":true,"lastCardRule":false,"tenderWhenMarketEmpty":false,"rounds":5}"#
        let settings = try JSONDecoder().decode(GameSettings.self, from: Data(saved.utf8))
        #expect(settings.handSize == 7)
        #expect(settings.rounds == 5)
        #expect(!settings.lastCardRule)
        #expect(settings.playMultiple)
        #expect(settings.defend == .off)
    }

    @Test("Defend saved as on by 1.1 loads as Stack, and both keys are written")
    func defendFromOlderRelease() throws {
        let saved = #"{"mode":"classic","handSize":6,"defendPicks":true,"pickThree":false,"lastCardRule":true,"tenderWhenMarketEmpty":true,"playMultiple":true,"rounds":1}"#
        let settings = try JSONDecoder().decode(GameSettings.self, from: Data(saved.utf8))
        #expect(settings.defend == .stack)

        var block = GameSettings.classic
        block.defend = .block
        let json = try #require(String(data: JSONEncoder().encode(block), encoding: .utf8))
        #expect(json.contains(#""defend":"block""#))
        #expect(json.contains(#""defendPicks":true"#))
        #expect(try JSONDecoder().decode(GameSettings.self, from: Data(json.utf8)) == block)
    }

    @Test("With combos off, one card ends the turn")
    func combosOff() throws {
        var settings = noLastCard
        settings.playMultiple = false
        var e = WhotEngine(seats: seats(2), settings: settings, seed: 1)
        e.rig(hands: [[c(.star, 12, 1), c(.circle, 12, 2), c(.cross, 3, 4)], [c(.square, 4, 5)]],
              top: c(.triangle, 12, 50), market: market(5))
        try e.play(playerId: "p0", cardId: 1)
        #expect(e.combo == nil)
        #expect(e.current == 1)
    }

    @Test("Emptying your hand mid-combo is Check Up")
    func comboCheckUp() throws {
        var e = WhotEngine(seats: seats(2), settings: .classic, seed: 1)
        e.rig(hands: [[c(.star, 12, 1), c(.circle, 12, 2)], [c(.square, 4, 5)]], top: c(.triangle, 12, 50), market: market(5))
        try e.callLastCard(playerId: "p0")
        try e.play(playerId: "p0", cardId: 1)
        try e.play(playerId: "p0", cardId: 2)
        #expect(e.result?.winnerId == "p0")
        #expect(e.result?.reason == .checkUp)
    }

    // MARK: Block

    private var blocking: GameSettings {
        var s = GameSettings.classic
        s.defend = .block
        s.lastCardRule = false
        return s
    }

    @Test("With Block, a 2 cancels a Pick Two and the next player plays on")
    func blockCancelsPick() throws {
        var e = WhotEngine(seats: seats(3), settings: blocking, seed: 1)
        e.rig(hands: [[c(.circle, 2, 1), c(.star, 3, 2)], [c(.triangle, 2, 3), c(.cross, 5, 4)], [c(.triangle, 9, 5), c(.star, 1, 6)]],
              top: c(.circle, 7, 50), market: market(10))
        try e.play(playerId: "p0", cardId: 1)
        #expect(e.pendingPick == 2)
        try e.play(playerId: "p1", cardId: 3)
        #expect(e.pendingPick == 0)
        #expect(e.current == 2)
        #expect(e.events.last?.kind == .defended)
        #expect(e.events.last?.amount == 0)
        // No pick waiting: the next player just matches the 2 of Triangles.
        #expect(e.canPlay(c(.triangle, 9, 5), by: 2))
        try e.play(playerId: "p2", cardId: 5)
        #expect(e.players[2].hand.count == 1)
    }

    @Test("With Block, extra 2s in a combo are a fresh Pick Two")
    func blockComboAddsFreshPick() throws {
        var e = WhotEngine(seats: seats(3), settings: blocking, seed: 1)
        e.rig(hands: [[c(.circle, 2, 1), c(.star, 3, 2)], [c(.triangle, 2, 3), c(.square, 2, 4), c(.cross, 5, 7)], [c(.triangle, 9, 5), c(.star, 1, 6)]],
              top: c(.circle, 7, 50), market: market(10))
        try e.play(playerId: "p0", cardId: 1)
        try e.play(playerId: "p1", cardId: 3)
        try e.play(playerId: "p1", cardId: 4)
        #expect(e.pendingPick == 2)
        #expect(e.current == 2)
        try e.goMarket(playerId: "p2")
        #expect(e.players[2].hand.count == 4)
    }
}
