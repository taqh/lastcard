import Foundation
import SwiftUI

struct ConfettiPiece {
    var x: Double
    var y: Double
    var speed: Double
    var wobble: Double
    var phase: Double
    var spin: Double
    var size: CGFloat
    var color: Color

    static func random() -> ConfettiPiece {
        let colors = [Theme.gold, Theme.coral, Theme.teal, .white, Theme.color(for: .triangle), Theme.color(for: .cross)]
        return ConfettiPiece(
            x: Double.random(in: 0...1), y: Double.random(in: -1.2...0),
            speed: Double.random(in: 0.12...0.3), wobble: Double.random(in: 1...3), phase: Double.random(in: 0...6),
            spin: Double.random(in: 2...7), size: CGFloat.random(in: 8...15), color: colors.randomElement()!
        )
    }
}

struct ConfettiView: View {
    @State private var start = Date()
    @State private var pieces = (0..<160).map { _ in ConfettiPiece.random() }

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { ctx, size in
                let t = timeline.date.timeIntervalSince(start)
                for p in pieces {
                    let y = (p.y + p.speed * t).truncatingRemainder(dividingBy: 1.3)
                    let x = p.x + sin(t * p.wobble + p.phase) * 0.02
                    var c = ctx
                    c.translateBy(x: x * size.width, y: y * size.height)
                    c.rotate(by: .radians(t * p.spin))
                    c.fill(Path(CGRect(x: -p.size / 2, y: -p.size / 4, width: p.size, height: p.size / 2)), with: .color(p.color))
                }
            }
        }
    }
}
