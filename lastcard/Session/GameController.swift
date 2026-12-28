import AppKit
import Combine
import Foundation
import MultipeerConnectivity
import SwiftUI

struct Banner: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let subtitle: String?
    let color: Color
    let suit: Suit?
    var textColor: Color = .white
}

struct ReactionBubble: Identifiable, Equatable {
    let id = UUID()
    let playerId: String
    let text: String
}

struct Notice: Identifiable, Equatable {
    let id = UUID()
    let text: String
    /// Fatal notices send you back to the menu.
    let fatal: Bool
}

enum JoinState: Equatable {
    case browsing
    case connecting(String)
    case joined
}

/// Runs one game session: solo vs bots, hosting a table, or sitting at someone else's.
/// The host (or solo player) owns the `WhotEngine`; clients only send intents and render snapshots.
final class GameController: ObservableObject {
    enum Role { case solo, host, client }

    static let reactions = ["😂", "🔥", "😤", "💀", "🙏🏾", "👀", "Wahala!", "Oya!", "Chai!", "Na wa o"]

    @Published private(set) var role: Role = .solo
    @Published private(set) var lobby: LobbyState?
    @Published private(set) var snapshot: TableSnapshot?
    @Published private(set) var banner: Banner?
    @Published private(set) var bubbles: [ReactionBubble] = []
    @Published private(set) var foundTables: [FoundTable] = []
    @Published private(set) var joinState: JoinState = .browsing
    @Published var notice: Notice?
    @Published var toast: String?
    /// True for a few seconds after you nudge someone, so nobody gets spammed.
    @Published private(set) var nudgeCoolingDown = false

    let me: Seat
    private(set) var settings: GameSettings
    private var engine: WhotEngine?
    private var network: PeerNetwork?
    private var peerSeats: [MCPeerID: String] = [:]
    private var hostPeer: MCPeerID?
    private var lastEventId = 0
    private var botWork: Task<Void, Never>?
    private var bannerWork: Task<Void, Never>?
    private var toastWork: Task<Void, Never>?
    private var turnReminder: Task<Void, Never>?
    private var rng = SystemRandomNumberGenerator()
    private var closing = false

    init(me: Seat, settings: GameSettings) {
        self.me = me
        self.settings = settings.sanitized
    }

    var canDeal: Bool { role != .client }

    // MARK: Solo

    func startSolo(bots: Int, seed: UInt64? = nil) {
        role = .solo
        let seats = [me] + Self.makeBots(max(1, min(3, bots)), avoiding: [me.name])
        engine = WhotEngine(seats: seats, settings: settings, seed: seed)
        publish()
    }

    // MARK: Hosting

    func openTable() {
        role = .host
        let net = PeerNetwork(displayName: me.name)
        net.shouldAccept = { [weak self] player, compatible in
            guard let self, self.engine == nil, let l = self.lobby else { return false }
            guard compatible else {
                self.showToast("\(player.displayName) needs the newest Last Card to join")
                return false
            }
            return l.seats.count < 4
        }
        net.onState = { [weak self] peer, state in self?.hostPeerChanged(peer, state) }
        net.onData = { [weak self] data, peer in
            guard let msg = Wire.decode(ClientMessage.self, from: data) else { return }
            self?.hostReceived(msg, from: peer)
        }
        net.onError = { [weak self] text in self?.notice = Notice(text: text, fatal: true) }
        network = net
        let l = LobbyState(tableName: "\(me.name)'s table", hostId: me.id, seats: [me], settings: settings)
        lobby = l
        net.startAdvertising(tableName: l.tableName)
    }

    func addBot() {
        guard role == .host, engine == nil, var l = lobby, l.seats.count < 4 else { return }
        l.seats += Self.makeBots(1, avoiding: l.seats.map(\.name))
        lobby = l
        broadcastLobby()
    }

    func removeSeat(_ id: String) {
        guard role == .host, engine == nil, var l = lobby, id != me.id else { return }
        guard let seat = l.seats.first(where: { $0.id == id }), seat.isBot else { return }
        l.seats.removeAll { $0.id == id }
        lobby = l
        broadcastLobby()
    }

    func updateSettings(_ s: GameSettings) {
        settings = s.sanitized
        guard role == .host, engine == nil, var l = lobby else { return }
        l.settings = settings
        lobby = l
        broadcastLobby()
    }

    func startMatch() {
        guard role == .host, let l = lobby, l.seats.count >= 2 else { return }
        network?.stopAdvertising()
        engine = WhotEngine(seats: l.seats, settings: l.settings)
        publish()
    }

    private func hostPeerChanged(_ peer: MCPeerID, _ state: MCSessionState) {
        guard state == .notConnected, let pid = peerSeats[peer] else { return }
        peerSeats[peer] = nil
        if var e = engine {
            e.handToBot(playerId: pid)
            engine = e
            publish()
        } else if var l = lobby {
            let name = l.seats.first { $0.id == pid }?.name ?? "Someone"
            l.seats.removeAll { $0.id == pid }
            lobby = l
            broadcastLobby()
            showToast("\(name) left the table")
        }
    }

    private func hostReceived(_ msg: ClientMessage, from peer: MCPeerID) {
        if case .hello(var seat) = msg {
            guard engine == nil, var l = lobby else {
                send(.closed("That game already started. Ask the host to open a new table."), to: peer)
                return
            }
            guard l.seats.count < 4 || l.seats.contains(where: { $0.id == seat.id }) else {
                send(.tableFull, to: peer)
                return
            }
            seat.isBot = false
            if l.seats.contains(where: { $0.name == seat.name && $0.id != seat.id }) { seat.name += " \(l.seats.count + 1)" }
            if let i = l.seats.firstIndex(where: { $0.id == seat.id }) { l.seats[i] = seat } else { l.seats.append(seat) }
            peerSeats[peer] = seat.id
            lobby = l
            broadcastLobby()
            SoundBoard.shared.play(.join)
            showToast("\(seat.avatar) \(seat.name) joined")
            return
        }
        guard let pid = peerSeats[peer] else { return }
        switch msg {
        case .hello: break
        case let .play(cardId, suit): apply(by: pid) { try $0.play(playerId: pid, cardId: cardId, calling: suit) }
        case .market: apply(by: pid) { try $0.goMarket(playerId: pid) }
        case .lastCard: apply(by: pid) { try $0.callLastCard(playerId: pid) }
        case .finishCombo: apply(by: pid) { try $0.finishCombo(playerId: pid) }
        case .nudge: relayNudge(from: pid)
        case let .react(text):
            let clean = String(text.prefix(12))
            showReaction(pid, clean)
            broadcast(.reaction(playerId: pid, text: clean))
        case .leave:
            hostPeerChanged(peer, .notConnected)
        }
    }

    private func broadcastLobby() {
        guard let l = lobby else { return }
        broadcast(.lobby(l))
    }

    private func broadcast(_ msg: HostMessage) {
        guard let net = network, let data = Wire.encode(msg) else { return }
        net.send(data, to: Array(peerSeats.keys))
    }

    private func send(_ msg: HostMessage, to peer: MCPeerID) {
        guard let net = network, let data = Wire.encode(msg) else { return }
        net.send(data, to: [peer])
    }

    // MARK: Joining

    func startBrowsing() {
        role = .client
        joinState = .browsing
        let net = PeerNetwork(displayName: me.name)
        net.onFound = { [weak self] table in
            guard let self else { return }
            self.foundTables.removeAll { $0.peer == table.peer }
            self.foundTables.append(table)
        }
        net.onLost = { [weak self] peer in self?.foundTables.removeAll { $0.peer == peer } }
        net.onState = { [weak self] peer, state in self?.clientPeerChanged(peer, state) }
        net.onData = { [weak self] data, _ in
            guard let msg = Wire.decode(HostMessage.self, from: data) else { return }
            self?.clientReceived(msg)
        }
        net.onError = { [weak self] text in self?.notice = Notice(text: text, fatal: true) }
        network = net
        net.startBrowsing()
    }

    func join(_ table: FoundTable) {
        guard role == .client, joinState == .browsing else { return }
        guard table.compatible else {
            notice = Notice(text: "\(table.name) has a different version of Last Card. You both need the newest one to play together.", fatal: false)
            return
        }
        hostPeer = table.peer
        joinState = .connecting(table.name)
        network?.invite(table.peer)
        // If nothing happens, let them try again.
        after(22) { [weak self] in
            guard let self, case .connecting = self.joinState else { return }
            self.joinState = .browsing
            self.notice = Notice(text: "Couldn't reach that table. Make sure you're both nearby with Wi-Fi on, then try again.", fatal: false)
        }
    }

    private func clientPeerChanged(_ peer: MCPeerID, _ state: MCSessionState) {
        guard peer == hostPeer, !closing else { return }
        switch state {
        case .connected:
            if let data = Wire.encode(ClientMessage.hello(me)) { network?.send(data, to: [peer]) }
        case .notConnected:
            if joinState == .joined || snapshot != nil {
                notice = Notice(text: "Lost connection to the host. The table has closed.", fatal: true)
            } else if case .connecting = joinState {
                joinState = .browsing
                notice = Notice(text: "The host didn't let us in. Their table may be full or already playing.", fatal: false)
            }
        case .connecting:
            break
        @unknown default:
            break
        }
    }

    private func clientReceived(_ msg: HostMessage) {
        switch msg {
        case let .lobby(l):
            lobby = l
            settings = l.settings
            joinState = .joined
        case let .table(s):
            joinState = .joined
            receive(s)
        case let .nudge(fromId, toId):
            if toId == me.id { showNudge(from: fromId) }
        case let .reaction(pid, text):
            showReaction(pid, text)
        case .tableFull:
            joinState = .browsing
            notice = Notice(text: "That table is full. Whot is for 2 to 4 players.", fatal: false)
        case let .closed(reason):
            closing = true
            notice = Notice(text: reason, fatal: true)
        }
    }

    private func sendToHost(_ msg: ClientMessage) {
        guard let peer = hostPeer, let data = Wire.encode(msg) else { return }
        network?.send(data, to: [peer])
    }

    // MARK: Player intents

    func play(_ card: Card, suit: Suit? = nil) {
        if role == .client {
            sendToHost(.play(cardId: card.id, suit: suit))
        } else {
            apply(by: me.id) { try $0.play(playerId: me.id, cardId: card.id, calling: suit) }
        }
    }

    func goMarket() {
        if role == .client { sendToHost(.market) } else { apply(by: me.id) { try $0.goMarket(playerId: me.id) } }
    }

    /// Stop a combo early and let the cards played so far take effect.
    func finishCombo() {
        if role == .client { sendToHost(.finishCombo) } else { apply(by: me.id) { try $0.finishCombo(playerId: me.id) } }
    }

    /// Poke whoever is taking their time.
    func nudge() {
        guard let s = snapshot, s.phase == .playing, !s.isMyTurn, !nudgeCoolingDown,
              let current = s.currentSeat, !current.isBot else { return }
        nudgeCoolingDown = true
        after(8) { [weak self] in self?.nudgeCoolingDown = false }
        switch role {
        case .client: sendToHost(.nudge)
        case .host: relayNudge(from: me.id)
        case .solo: break
        }
    }

    private func relayNudge(from pid: String) {
        guard let e = engine, e.phase == .playing else { return }
        let target = e.currentSeat.id
        guard target != pid, !e.currentSeat.isBot else { return }
        showReaction(pid, "⏰ Oya!")
        broadcast(.reaction(playerId: pid, text: "⏰ Oya!"))
        if target == me.id {
            showNudge(from: pid)
        } else if let peer = peerSeats.first(where: { $0.value == target })?.key {
            send(.nudge(fromId: pid, toId: target), to: peer)
        }
    }

    func callLastCard() {
        if role == .client { sendToHost(.lastCard) } else { apply(by: me.id) { try $0.callLastCard(playerId: me.id) } }
    }

    func react(_ text: String) {
        switch role {
        case .client: sendToHost(.react(text))
        case .host:
            showReaction(me.id, text)
            broadcast(.reaction(playerId: me.id, text: text))
        case .solo:
            showReaction(me.id, text)
            // The bots have opinions too.
            if let bot = snapshot?.seats.filter({ $0.isBot }).randomElement(), Int.random(in: 0..<3) == 0 {
                after(0.8) { [weak self] in
                    self?.showReaction(bot.id, Self.reactions.randomElement() ?? "😂")
                }
            }
        }
    }

    /// Next round, or a fresh match once the match is over.
    func dealAgain() {
        guard canDeal, var e = engine else { return }
        if e.phase == .roundOver { e.nextRound() } else if e.phase == .matchOver { e.restartMatch() }
        engine = e
        publish()
    }

    func shutdown() {
        closing = true
        botWork?.cancel()
        turnReminder?.cancel()
        switch role {
        case .client: sendToHost(.leave)
        case .host: broadcast(.closed("\(me.name) closed the table."))
        case .solo: break
        }
        let net = network
        network = nil
        after(0.3) { net?.stop() }
    }

    // MARK: Engine plumbing

    private func apply(by playerId: String, _ change: (inout WhotEngine) throws -> Void) {
        guard var e = engine else { return }
        do {
            try change(&e)
            engine = e
        } catch {
            if playerId == me.id { explain(error) }
        }
        publish()
    }

    private func explain(_ error: Error) {
        guard let err = error as? WhotError else { return }
        switch err {
        case .notYourTurn: showToast("Easy! It's not your turn yet")
        case .cannotPlayThat: showToast("That card doesn't match. Play a match or go to market")
        case .mustCallSuit: showToast("Pick a shape for your WHOT")
        case .finishComboFirst: showToast("Finish your combo first: play another or tap Done")
        default: break
        }
    }

    private func publish() {
        guard let e = engine else { return }
        receive(e.snapshot(for: me.id))
        if role == .host {
            for (peer, pid) in peerSeats {
                send(.table(e.snapshot(for: pid)), to: peer)
            }
        }
        scheduleBot()
    }

    private func scheduleBot() {
        botWork?.cancel()
        guard role != .client, let e = engine, e.phase == .playing, e.currentSeat.isBot else { return }
        let botId = e.currentSeat.id
        botWork = after(Double.random(in: 0.9...1.5)) { [weak self] in self?.runBot(botId) }
    }

    private func runBot(_ id: String) {
        guard var e = engine, e.phase == .playing, e.currentSeat.id == id else { return }
        let move = WhotBot.move(for: e.snapshot(for: id), rng: &rng)
        do {
            switch move {
            case let .play(cardId, suit): try e.play(playerId: id, cardId: cardId, calling: suit)
            case .market: try e.goMarket(playerId: id)
            case .lastCard: try e.callLastCard(playerId: id)
            case .finishCombo: try e.finishCombo(playerId: id)
            }
        } catch {
            try? e.goMarket(playerId: id)
        }
        engine = e
        publish()
    }

    private func receive(_ s: TableSnapshot) {
        let wasMyTurn = snapshot?.isMyTurn ?? false
        let fresh = s.events.filter { $0.id > lastEventId }
        lastEventId = max(lastEventId, s.events.map(\.id).max() ?? 0)
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            snapshot = s
        }
        let hadBanner = react(to: fresh, in: s)
        if s.isMyTurn && !wasMyTurn {
            promptTurn(afterBanner: hadBanner)
        }
        scheduleTurnReminder(s)
    }

    // MARK: Whose turn

    /// Make it impossible to miss that it's your turn: sound, voice, the Dock, and in
    /// multiplayer a banner (the table also glows, see GameTableView).
    private func promptTurn(afterBanner: Bool, reminder: Bool = false) {
        let delay = afterBanner ? 1.6 : 0
        after(delay) { [weak self] in
            guard let self, let s = self.snapshot, s.isMyTurn else { return }
            SoundBoard.shared.play(.turn, volume: reminder ? 0.8 : 0.65)
            if self.role != .solo || reminder {
                self.flash(Banner(title: reminder ? "STILL YOUR TURN!" : "YOUR TURN!",
                                  subtitle: Self.turnHint(s), color: Theme.gold, suit: nil),
                           for: 1.3, textColor: Theme.ink)
                SoundBoard.shared.say(reminder ? "Still your turn" : "Your turn, \(self.me.name)")
            }
            if !NSApp.isActive { NSApp.requestUserAttention(reminder ? .criticalRequest : .informationalRequest) }
        }
    }

    /// A gentle reminder if you sit on your turn, twice at most.
    private func scheduleTurnReminder(_ s: TableSnapshot, attempt: Int = 0) {
        turnReminder?.cancel()
        guard s.isMyTurn, attempt < 2 else { return }
        let key = s.events.last?.id
        turnReminder = after(20) { [weak self] in
            guard let self, let now = self.snapshot, now.isMyTurn, now.events.last?.id == key else { return }
            self.promptTurn(afterBanner: false, reminder: true)
            self.scheduleTurnReminder(now, attempt: attempt + 1)
        }
    }

    private func showNudge(from pid: String) {
        guard let s = snapshot, s.isMyTurn else { return }
        let name = s.seat(pid)?.name ?? "Someone"
        flash(Banner(title: "OYA, PLAY! ⏰", subtitle: "\(name) is waiting on you", color: Theme.coral, suit: nil), for: 1.8)
        SoundBoard.shared.play(.turn, volume: 0.9)
        SoundBoard.shared.say("Oya, play!")
        if !NSApp.isActive { NSApp.requestUserAttention(.criticalRequest) }
    }

    static func turnHint(_ s: TableSnapshot) -> String {
        if let n = s.comboNumber { return "Play another \(n), or tap Done" }
        if s.pendingPick > 0 {
            return s.playableIds.isEmpty ? "Go to market and pick \(s.pendingPick)" : "Defend with a \(s.defendNumber ?? 2), or pick \(s.pendingPick)"
        }
        if s.playableIds.isEmpty { return "Nothing matches, go to market" }
        if let need = s.calledSuit { return "The table needs \(need.name)" }
        if let top = s.topCard { return "Match \(top.suit.name) or \(top.number)" }
        return "Play a card"
    }

    /// Sounds, voice and the big banner for whatever just happened. Returns true if a banner fired.
    @discardableResult
    private func react(to events: [GameEvent], in s: TableSnapshot) -> Bool {
        guard !events.isEmpty else { return false }
        let big = events.filter { Self.priority($0.kind) > 0 }.max { Self.priority($0.kind) < Self.priority($1.kind) }
        if let ev = big { showBanner(for: ev, in: s) }

        let kinds = Set(events.map(\.kind))
        if kinds.contains(.checkUp) || kinds.contains(.tender) {
            SoundBoard.shared.play(s.result?.winnerId == me.id ? .win : .lose, volume: 0.7)
        } else if kinds.contains(.forgotLastCard) {
            SoundBoard.shared.play(.bad)
        } else if big != nil {
            SoundBoard.shared.play(.special)
        } else if kinds.contains(.market) || kinds.contains(.picked) {
            SoundBoard.shared.play(.draw, volume: 0.4)
        } else if kinds.contains(.played) {
            SoundBoard.shared.play(.card, volume: 0.45)
        }
        return big != nil
    }

    private static func priority(_ kind: EventKind) -> Int {
        switch kind {
        case .checkUp, .tender: return 10
        case .forgotLastCard: return 8
        case .whot: return 7
        case .defended, .pickTwo, .pickThree: return 6
        case .generalMarket, .suspension: return 5
        case .holdOn, .combo: return 4
        case .lastCard: return 3
        case .botTookSeat: return 2
        default: return 0
        }
    }

    private func showBanner(for ev: GameEvent, in s: TableSnapshot) {
        let name = s.seat(ev.playerId)?.name ?? ""
        let isMe = ev.playerId == me.id
        let b: Banner
        switch ev.kind {
        case .checkUp:
            b = Banner(title: "CHECK UP!", subtitle: isMe ? "You cleared your hand! 🎉" : "\(name) cleared their hand", color: Theme.gold, suit: nil)
            SoundBoard.shared.say("Check up!")
        case .tender:
            b = Banner(title: "TENDER!", subtitle: "Market finished. Lowest count wins", color: Theme.teal, suit: nil)
            SoundBoard.shared.say("Tender!")
        case .forgotLastCard:
            b = Banner(title: "AHN AHN!", subtitle: "\(isMe ? "You" : name) forgot Last Card. Pick two!", color: Theme.coral, suit: nil)
            SoundBoard.shared.say("Ahn ahn! Pick two!")
        case .whot:
            let suit = ev.suit ?? .circle
            b = Banner(title: "I NEED \(suit.name.uppercased())!", subtitle: "\(name) played WHOT", color: Theme.color(for: suit), suit: suit)
            SoundBoard.shared.say("I need \(suit.name)!")
        case .defended where ev.amount == 0:
            b = Banner(title: "BLOCKED!", subtitle: ev.text, color: Theme.purple, suit: nil)
            SoundBoard.shared.say("Blocked!")
        case .defended:
            b = Banner(title: ev.text.contains("blocked") ? "BLOCKED!" : "DEFENDED!", subtitle: ev.text, color: Theme.purple, suit: nil)
            SoundBoard.shared.say(ev.text.contains("blocked") ? "Blocked! Pick \(Self.spelled(ev.amount ?? 2))!" : "Defended! Pick \(ev.amount ?? 4)!")
        case .pickTwo, .pickThree:
            let n = ev.amount ?? (ev.kind == .pickTwo ? 2 : 3)
            b = Banner(title: "PICK \(Self.spelled(n).uppercased())!", subtitle: ev.text, color: Theme.wine, suit: nil)
            SoundBoard.shared.say("Pick \(Self.spelled(n))!")
        case .generalMarket:
            let n = ev.amount ?? 1
            b = Banner(title: n > 1 ? "GENERAL MARKET ×\(n)!" : "GENERAL MARKET!", subtitle: n > 1 ? "Everybody picks \(n)" : "Everybody picks one", color: Theme.teal, suit: nil)
            SoundBoard.shared.say("General market!")
        case .combo:
            b = Banner(title: "COMBO ×\(ev.amount ?? 2)!", subtitle: ev.text, color: Theme.teal, suit: nil)
            SoundBoard.shared.say("Combo!")
        case .suspension:
            b = Banner(title: "SUSPENSION!", subtitle: ev.text, color: Theme.purple, suit: nil)
            SoundBoard.shared.say("Suspension!")
        case .holdOn:
            b = Banner(title: "HOLD ON!", subtitle: "\(name) goes again", color: Theme.coral, suit: nil)
            SoundBoard.shared.say("Hold on!")
        case .lastCard:
            b = Banner(title: "LAST CARD!", subtitle: "\(name) is one card away", color: Theme.coral, suit: nil)
            SoundBoard.shared.say("Last card!")
        case .botTookSeat:
            b = Banner(title: "SEAT SAVED", subtitle: ev.text, color: Color.gray, suit: nil)
        default:
            return
        }
        flash(b, for: ev.kind == .checkUp ? 2.2 : 1.5)
    }

    private func flash(_ b: Banner, for seconds: Double, textColor: Color = .white) {
        var b = b
        b.textColor = textColor
        bannerWork?.cancel()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { banner = b }
        bannerWork = after(seconds) { [weak self] in
            withAnimation(.easeOut(duration: 0.3)) { self?.banner = nil }
        }
    }

    private static func spelled(_ n: Int) -> String {
        switch n {
        case 2: return "two"
        case 3: return "three"
        case 4: return "four"
        case 6: return "six"
        default: return "\(n)"
        }
    }

    private func showReaction(_ playerId: String, _ text: String) {
        let b = ReactionBubble(playerId: playerId, text: text)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
            bubbles.removeAll { $0.playerId == playerId }
            bubbles.append(b)
        }
        SoundBoard.shared.play(.reaction, volume: 0.3)
        after(2.4) { [weak self] in
            withAnimation(.easeOut(duration: 0.25)) { self?.bubbles.removeAll { $0.id == b.id } }
        }
    }

    func showToast(_ text: String) {
        toastWork?.cancel()
        withAnimation { toast = text }
        toastWork = after(2.2) { [weak self] in withAnimation { self?.toast = nil } }
    }

    // MARK: Timing

    /// Runs `action` on the main actor after a delay. Cancel the returned task to skip it.
    @discardableResult
    private func after(_ seconds: Double, _ action: @escaping @MainActor () -> Void) -> Task<Void, Never> {
        Task {
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            if Task.isCancelled { return }
            action()
        }
    }

    // MARK: Bots

    static let botRoster: [(String, String)] = [
        ("Mama Put", "🍲"), ("Oga Landlord", "🏠"), ("Aunty Nkechi", "👑"), ("Uncle Tunde", "🥁"),
        ("Chairman", "🎩"), ("Small Madam", "💅🏾"), ("Danfo Driver", "🚌"), ("Mallam Musa", "🐪"),
        ("DJ Spinall-ish", "🎧"), ("Baba Ijebu", "🎲"),
    ]

    static func makeBots(_ n: Int, avoiding names: [String]) -> [Seat] {
        let pool = botRoster.filter { !names.contains($0.0) }.shuffled()
        return pool.prefix(n).map { Seat(id: "bot-\(UUID().uuidString)", name: $0.0, avatar: $0.1, isBot: true) }
    }

    // MARK: Snapshot helpers (used by the screen snapshot tests)

    func debugPlayBotsUntilMyTurn(maxSteps: Int = 300) {
        for _ in 0..<maxSteps {
            guard let e = engine, e.phase == .playing, e.currentSeat.isBot else { break }
            runBot(e.currentSeat.id)
        }
        botWork?.cancel()
    }

    func debugAutoplayRound(maxSteps: Int = 3000) {
        for _ in 0..<maxSteps {
            guard let e = engine, e.phase == .playing else { break }
            runBot(e.currentSeat.id)
        }
        botWork?.cancel()
    }

    func debugLobby(_ seats: [Seat]) {
        role = .host
        lobby = LobbyState(tableName: "\(me.name)'s table", hostId: me.id, seats: seats, settings: settings)
    }
}
