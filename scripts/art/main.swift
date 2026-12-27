import AppKit
import SwiftUI

// Draws the app icon and the DMG window's art. Run it through scripts/make-art.sh.

struct PlayedCard: View {
    let suit: Suit
    let width: CGFloat

    var body: some View {
        ZStack {
            CardSlab(width: width)
            SuitGlyph(suit: suit).frame(width: width * 0.5)
            VStack {
                HStack { corner; Spacer() }
                Spacer()
                HStack { Spacer(); corner.rotationEffect(.degrees(180)) }
            }
            .padding(width * 0.09)
            .frame(width: width, height: width * 1.36)
        }
    }

    private var corner: some View { SuitGlyph(suit: suit).frame(width: width * 0.15) }
}

/// The Applications shortcut's icon: the pile you play your last card onto.
struct CardPileIcon: View {
    var body: some View {
        ZStack {
            PlayedCard(suit: .triangle, width: 500).rotationEffect(.degrees(-30)).offset(x: -95, y: 5)
            PlayedCard(suit: .cross, width: 500).scaleEffect(x: -1).rotationEffect(.degrees(31)).offset(x: 95, y: 5)
            PlayedCard(suit: .square, width: 500).rotationEffect(.degrees(-12)).offset(x: -25, y: -10)
            PlayedCard(suit: .star, width: 500).rotationEffect(.degrees(7)).offset(x: 12, y: 0)
        }
        .frame(width: 1024, height: 1024)
    }
}

/// Positions here match the icon positions in scripts/dmg/save-layout.sh.
struct DMGBackground: View {
    static let size = CGSize(width: 860, height: 560)

    var body: some View {
        ZStack {
            RadialGradient(colors: [Theme.feltLight, Theme.felt, Color(red: 0.03, green: 0.25, blue: 0.16)], center: .center, startRadius: 20, endRadius: 560)
            AnkaraPattern(tile: 78, opacity: 0.2, lineWidth: 2.5)
                .mask(RadialGradient(colors: [.black.opacity(0.15), .black], center: UnitPoint(x: 0.5, y: 0.42), startRadius: 120, endRadius: 430))

            VStack(spacing: 5) {
                Text("Play your last card").font(Theme.rounded(44, .black)).foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.35), radius: 0, y: 4)
                Text("Drag it onto the pile to install").font(Theme.rounded(17, .semibold)).foregroundStyle(.white.opacity(0.88))
            }
            .position(x: 430, y: 98)

            Arrow()
                .stroke(Theme.gold, style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round))
                .frame(width: 124, height: 70)
                .shadow(color: .black.opacity(0.35), radius: 0, y: 3)
                .position(x: 430, y: 300)

            NamePlate(width: 92).position(x: 240, y: 442)
            NamePlate(width: 112).position(x: 620, y: 442)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .clipped()
    }
}

/// Finder writes icon names in black over a picture background, even in Dark Mode.
struct NamePlate: View {
    let width: CGFloat
    var body: some View {
        Capsule().fill(Theme.cream).frame(width: width, height: 24)
            .shadow(color: .black.opacity(0.35), radius: 0, y: 2)
    }
}

struct Arrow: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.maxY * 0.72))
        p.addQuadCurve(to: CGPoint(x: r.maxX - 4, y: r.maxY * 0.6), control: CGPoint(x: r.midX, y: r.minY - r.height * 0.35))
        p.move(to: CGPoint(x: r.maxX - 30, y: r.maxY * 0.52))
        p.addLine(to: CGPoint(x: r.maxX - 3, y: r.maxY * 0.62))
        p.addLine(to: CGPoint(x: r.maxX - 1, y: r.maxY * 0.22))
        return p
    }
}

@MainActor
func draw(_ view: some View, pixels: Int, points: CGFloat, to path: String) throws {
    let renderer = ImageRenderer(content: view)
    renderer.scale = CGFloat(pixels) / points
    guard let image = renderer.cgImage,
          let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
        fatalError("Couldn't draw \(path)")
    }
    try png.write(to: URL(fileURLWithPath: path))
}

@MainActor
func drawIconSet(_ icon: some View, in folder: String) throws {
    for size in [16, 32, 128, 256, 512] {
        try draw(icon, pixels: size, points: 1024, to: "\(folder)/icon_\(size)x\(size).png")
        try draw(icon, pixels: size * 2, points: 1024, to: "\(folder)/icon_\(size)x\(size)@2x.png")
    }
}

try MainActor.assumeIsolated {
    let args = CommandLine.arguments
    try drawIconSet(AppIconView(), in: args[1])
    try drawIconSet(CardPileIcon(), in: args[2] + "/pile.iconset")
    let width = DMGBackground.size.width
    try draw(DMGBackground(), pixels: Int(width), points: width, to: "\(args[2])/background.png")
    try draw(DMGBackground(), pixels: Int(width) * 2, points: width, to: "\(args[2])/background@2x.png")
}
