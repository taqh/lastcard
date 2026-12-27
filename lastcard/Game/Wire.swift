import Foundation

/// What the host's lobby looks like before the cards are dealt.
nonisolated struct LobbyState: Codable, Hashable {
    var tableName: String
    var hostId: String
    var seats: [Seat]
    var settings: GameSettings

    init(tableName: String, hostId: String, seats: [Seat], settings: GameSettings) {
        self.tableName = tableName
        self.hostId = hostId
        self.seats = seats
        self.settings = settings
    }
}

/// Messages a joining player sends to the host.
nonisolated enum ClientMessage: Codable, Hashable {
    case hello(Seat)
    case play(cardId: Int, suit: Suit?)
    case market
    case lastCard
    case finishCombo
    case react(String)
    /// Poke the player whose turn it is.
    case nudge
    case leave
}

/// Messages the host sends to players. The host is the only source of truth.
nonisolated enum HostMessage: Codable, Hashable {
    case lobby(LobbyState)
    case table(TableSnapshot)
    case reaction(playerId: String, text: String)
    case nudge(fromId: String, toId: String)
    case tableFull
    case closed(String)
}

nonisolated enum Wire {
    static func encode<T: Encodable>(_ value: T) -> Data? {
        try? JSONEncoder().encode(value)
    }

    static func decode<T: Decodable>(_ type: T.Type, from data: Data) -> T? {
        try? JSONDecoder().decode(type, from: data)
    }
}
