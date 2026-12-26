import Combine
import Foundation
import AppKit
import SwiftUI

final class AppModel: ObservableObject {
    enum SetupKind: Equatable { case solo, host }
    enum Screen: Equatable { case home, setup(SetupKind), join, session, rules }

    static let avatars = ["🦁", "🐐", "🌶️", "👑", "🥁", "🍲", "🦅", "🐢", "🔥", "😎", "🎸", "⚽️", "🦚", "🪘"]

    @Published var screen: Screen = .home
    @Published private(set) var game: GameController?

    @Published var playerName: String { didSet { defaults.set(playerName, forKey: "playerName") } }
    @Published var avatar: String { didSet { defaults.set(avatar, forKey: "avatar") } }
    @Published var soundOn: Bool { didSet { defaults.set(soundOn, forKey: "soundOn"); SoundBoard.shared.soundOn = soundOn } }
    @Published var voiceOn: Bool { didSet { defaults.set(voiceOn, forKey: "voiceOn"); SoundBoard.shared.voiceOn = voiceOn } }
    @Published var botCount: Int { didSet { defaults.set(botCount, forKey: "botCount") } }
    @Published var settings: GameSettings {
        didSet {
            if let data = Wire.encode(settings) { defaults.set(data, forKey: "settings") }
            game?.updateSettings(settings)
        }
    }

    /// A fresh id each launch, so two Macs never clash.
    let playerId = UUID().uuidString
    private let defaults = UserDefaults.standard

    init() {
        let d = UserDefaults.standard
        let first = NSFullUserName().split(separator: " ").first.map(String.init) ?? ""
        playerName = d.string(forKey: "playerName") ?? (first.isEmpty ? "Player" : first)
        avatar = d.string(forKey: "avatar") ?? AppModel.avatars.randomElement()!
        soundOn = d.object(forKey: "soundOn") as? Bool ?? true
        voiceOn = d.object(forKey: "voiceOn") as? Bool ?? true
        botCount = d.object(forKey: "botCount") as? Int ?? 2
        if let data = d.data(forKey: "settings"), let s = Wire.decode(GameSettings.self, from: data) {
            settings = s.sanitized
        } else {
            settings = .classic
        }
        SoundBoard.shared.soundOn = soundOn
        SoundBoard.shared.voiceOn = voiceOn
    }

    var displayName: String {
        let t = playerName.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? "Player" : String(t.prefix(16))
    }

    var mySeat: Seat { Seat(id: playerId, name: displayName, avatar: avatar, isBot: false) }

    func startSolo() {
        let g = GameController(me: mySeat, settings: settings)
        g.startSolo(bots: botCount)
        game = g
        screen = .session
    }

    func openTable() {
        let g = GameController(me: mySeat, settings: settings)
        g.openTable()
        game = g
        screen = .session
    }

    func browse() {
        let g = GameController(me: mySeat, settings: settings)
        g.startBrowsing()
        game = g
        screen = .session
    }

    func leaveGame() {
        game?.shutdown()
        game = nil
        screen = .home
    }
}
