import Foundation
import AppKit
import AVFoundation

/// Built-in macOS sounds plus a hype-man voice for the big moments.
final class SoundBoard {
    static let shared = SoundBoard()

    var soundOn = true
    var voiceOn = true

    private let synth = AVSpeechSynthesizer()
    private lazy var voice: AVSpeechSynthesisVoice? = {
        for lang in ["en-NG", "en-ZA", "en-GB", "en-US"] {
            if let v = AVSpeechSynthesisVoice(language: lang) { return v }
        }
        return nil
    }()

    enum Cue: String {
        case card = "Pop"
        case draw = "Tink"
        case special = "Hero"
        case bad = "Basso"
        case win = "Glass"
        case lose = "Funk"
        case turn = "Ping"
        case reaction = "Purr"
        case join = "Submarine"
    }

    func play(_ cue: Cue, volume: Float = 0.55) {
        guard soundOn, let base = NSSound(named: NSSound.Name(cue.rawValue)), let s = base.copy() as? NSSound else { return }
        s.volume = volume
        s.play()
    }

    func say(_ text: String) {
        guard voiceOn else { return }
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
        let u = AVSpeechUtterance(string: text)
        u.rate = 0.52
        u.pitchMultiplier = 1.15
        u.voice = voice
        synth.speak(u)
    }
}
