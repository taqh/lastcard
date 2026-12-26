import Foundation
import SwiftUI

enum Theme {
    static let felt = Color(red: 0.05, green: 0.38, blue: 0.24)
    static let feltLight = Color(red: 0.09, green: 0.50, blue: 0.31)
    static let feltDark = Color(red: 0.02, green: 0.17, blue: 0.11)
    static let gold = Color(red: 0.99, green: 0.77, blue: 0.20)
    static let coral = Color(red: 0.96, green: 0.38, blue: 0.29)
    static let teal = Color(red: 0.10, green: 0.70, blue: 0.68)
    static let wine = Color(red: 0.62, green: 0.08, blue: 0.20)
    static let purple = Color(red: 0.36, green: 0.13, blue: 0.52)
    static let cream = Color(red: 1.00, green: 0.97, blue: 0.90)
    static let creamDeep = Color(red: 0.96, green: 0.90, blue: 0.78)
    static let ink = Color(red: 0.11, green: 0.08, blue: 0.10)

    static func color(for suit: Suit) -> Color {
        switch suit {
        case .circle: return Color(red: 0.80, green: 0.10, blue: 0.22)
        case .triangle: return Color(red: 0.12, green: 0.34, blue: 0.78)
        case .cross: return Color(red: 0.04, green: 0.55, blue: 0.33)
        case .square: return Color(red: 0.47, green: 0.20, blue: 0.68)
        case .star: return Color(red: 0.94, green: 0.50, blue: 0.05)
        case .whot: return Color(red: 0.12, green: 0.09, blue: 0.11)
        }
    }

    static func rounded(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

// MARK: Shapes

nonisolated struct TriangleShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY + r.height * 0.05))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - r.height * 0.07))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY - r.height * 0.07))
        p.closeSubpath()
        return p
    }
}

nonisolated struct CrossShape: Shape {
    func path(in r: CGRect) -> Path {
        let t = min(r.width, r.height) * 0.34
        var p = Path()
        p.addRoundedRect(in: CGRect(x: r.midX - t / 2, y: r.minY, width: t, height: r.height), cornerSize: CGSize(width: t * 0.2, height: t * 0.2))
        p.addRoundedRect(in: CGRect(x: r.minX, y: r.midY - t / 2, width: r.width, height: t), cornerSize: CGSize(width: t * 0.2, height: t * 0.2))
        return p
    }
}

nonisolated struct StarShape: Shape {
    var points = 5
    var inner: CGFloat = 0.45

    func path(in r: CGRect) -> Path {
        let c = CGPoint(x: r.midX, y: r.midY + r.height * 0.04)
        let radius = min(r.width, r.height) / 2
        var p = Path()
        for i in 0..<(points * 2) {
            let angle = Double(i) * Double.pi / Double(points) - Double.pi / 2
            let len = i % 2 == 0 ? radius : radius * inner
            let pt = CGPoint(x: c.x + CGFloat(cos(angle)) * len, y: c.y + CGFloat(sin(angle)) * len)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

struct WhotMark: View {
    var color: Color
    var body: some View {
        GeometryReader { g in
            Text("W")
                .font(.system(size: g.size.height * 0.85, weight: .black, design: .rounded))
                .foregroundStyle(color)
                .frame(width: g.size.width, height: g.size.height)
        }
    }
}

struct SuitGlyph: View {
    let suit: Suit
    var color: Color?

    var body: some View {
        let c = color ?? Theme.color(for: suit)
        Group {
            switch suit {
            case .circle: Circle().fill(c)
            case .triangle: TriangleShape().fill(c)
            case .cross: CrossShape().fill(c)
            case .square: RoundedRectangle(cornerRadius: 2, style: .continuous).fill(c).scaleEffect(0.84)
            case .star: StarShape().fill(c)
            case .whot: WhotMark(color: c)
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

// MARK: Backgrounds

/// A loose, original Ankara-inspired geometric print.
struct AnkaraPattern: View {
    var tile: CGFloat = 72
    var opacity: Double = 0.09
    var lineWidth: CGFloat = 3
    var colors: [Color] = [Theme.gold, Theme.coral, Theme.teal, .white]

    var body: some View {
        Canvas { ctx, size in
            let cols = Int(size.width / tile) + 2
            let rows = Int(size.height / (tile * 0.86)) + 2
            for r in 0..<rows {
                for c in 0..<cols {
                    let x = CGFloat(c) * tile + (r % 2 == 0 ? 0 : tile / 2)
                    let y = CGFloat(r) * tile * 0.86
                    let s = tile * 0.30
                    var path = Path()
                    switch (r * 3 + c) % 4 {
                    case 0:
                        path.move(to: CGPoint(x: x, y: y - s))
                        path.addLine(to: CGPoint(x: x + s, y: y))
                        path.addLine(to: CGPoint(x: x, y: y + s))
                        path.addLine(to: CGPoint(x: x - s, y: y))
                        path.closeSubpath()
                        path.addEllipse(in: CGRect(x: x - s * 0.25, y: y - s * 0.25, width: s * 0.5, height: s * 0.5))
                    case 1:
                        path.addEllipse(in: CGRect(x: x - s * 0.8, y: y - s * 0.8, width: s * 1.6, height: s * 1.6))
                        path.addEllipse(in: CGRect(x: x - s * 0.4, y: y - s * 0.4, width: s * 0.8, height: s * 0.8))
                    case 2:
                        path.move(to: CGPoint(x: x, y: y - s))
                        path.addLine(to: CGPoint(x: x + s, y: y + s * 0.7))
                        path.addLine(to: CGPoint(x: x - s, y: y + s * 0.7))
                        path.closeSubpath()
                    default:
                        path.move(to: CGPoint(x: x - s, y: y))
                        path.addLine(to: CGPoint(x: x - s / 2, y: y - s / 2))
                        path.addLine(to: CGPoint(x: x, y: y))
                        path.addLine(to: CGPoint(x: x + s / 2, y: y - s / 2))
                        path.addLine(to: CGPoint(x: x + s, y: y))
                    }
                    let color = colors[(r + c * 2) % colors.count]
                    ctx.stroke(path, with: .color(color.opacity(opacity)), lineWidth: lineWidth)
                }
            }
        }
        .allowsHitTesting(false)
    }
}

struct TableBackground: View {
    var body: some View {
        ZStack {
            RadialGradient(colors: [Theme.feltLight, Theme.felt, Theme.feltDark], center: .center, startRadius: 40, endRadius: 900)
            AnkaraPattern()
        }
        .ignoresSafeArea()
    }
}

// MARK: Buttons

struct ChunkyButtonStyle: ButtonStyle {
    var color: Color = Theme.gold
    var textColor: Color = Theme.ink
    var big = false

    func makeBody(configuration: Configuration) -> some View {
        ChunkyButtonLabel(configuration: configuration, color: color, textColor: textColor, big: big)
    }
}

private struct ChunkyButtonLabel: View {
    let configuration: ButtonStyleConfiguration
    let color: Color
    let textColor: Color
    let big: Bool
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .font(Theme.rounded(big ? 20 : 15, .heavy))
            .foregroundStyle(textColor)
            .padding(.horizontal, big ? 26 : 16)
            .padding(.vertical, big ? 14 : 9)
            .background(
                RoundedRectangle(cornerRadius: big ? 16 : 12, style: .continuous)
                    .fill(color)
                    .shadow(color: .black.opacity(0.35), radius: 0, y: configuration.isPressed ? 1 : 4)
            )
            .offset(y: configuration.isPressed ? 3 : 0)
            .opacity(isEnabled ? 1 : 0.4)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: configuration.isPressed)
            .contentShape(Rectangle())
    }
}

struct Panel: ViewModifier {
    var opacity: Double = 0.28
    var radius: CGFloat = 20
    func body(content: Content) -> some View {
        content.background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Color.black.opacity(opacity)))
    }
}

extension View {
    func panel(opacity: Double = 0.28, radius: CGFloat = 20) -> some View { modifier(Panel(opacity: opacity, radius: radius)) }
}

struct BackButton: View {
    var title = "Back"
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Label(title, systemImage: "chevron.left")
        }
        .buttonStyle(ChunkyButtonStyle(color: .white.opacity(0.14), textColor: .white))
    }
}
