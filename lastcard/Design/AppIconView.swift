import SwiftUI

/// The app icon: a card shouting "Last card!". `scripts/make-art.sh` draws it into
/// Assets.xcassets/AppIcon.appiconset, so run that after changing anything here.
struct AppIconView: View {
    var body: some View {
        let tile = RoundedRectangle(cornerRadius: 186, style: .continuous)
        ZStack {
            tile.fill(LinearGradient(colors: [Color(red: 1, green: 0.83, blue: 0.32), Color(red: 0.97, green: 0.62, blue: 0.10)], startPoint: .top, endPoint: .bottom))
            SunRays().fill(.white.opacity(0.2)).clipShape(tile)
            ZStack {
                CardSlab(width: 446)
                ShoutMark(color: Theme.color(for: .circle)).frame(width: 186, height: 452)
            }
            .rotationEffect(.degrees(-9))
            tile.strokeBorder(LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom), lineWidth: 5)
        }
        .frame(width: 824, height: 824)
        .compositingGroup()
        .shadow(color: .black.opacity(0.3), radius: 18, y: 10)
        .frame(width: 1024, height: 1024)
    }
}

/// A blank cream card with a chunky edge, like the app's buttons.
struct CardSlab: View {
    let width: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: width * 0.15, style: .continuous)
        ZStack {
            shape.fill(Color(red: 0.80, green: 0.68, blue: 0.50)).offset(y: width * 0.05)
            shape.fill(LinearGradient(colors: [Color(red: 1, green: 0.985, blue: 0.94), Theme.creamDeep], startPoint: .top, endPoint: .bottom))
        }
        .frame(width: width, height: width * 1.36)
        .compositingGroup()
        .shadow(color: .black.opacity(0.38), radius: width * 0.07, y: width * 0.07)
    }
}

/// An exclamation mark built from a wedge and Whot's circle.
struct ShoutMark: View {
    let color: Color

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let corner = w * 0.24
            VStack(spacing: 0) {
                ZStack {
                    Wedge().fill(color)
                    Wedge().stroke(color, style: StrokeStyle(lineWidth: corner, lineJoin: .round))
                }
                .padding(corner / 2)
                Spacer(minLength: w * 0.14)
                Circle().fill(color).frame(width: w * 0.73, height: w * 0.73)
            }
        }
    }
}

private nonisolated struct Wedge: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.midX + r.width * 0.13, y: r.maxY))
        p.addLine(to: CGPoint(x: r.midX - r.width * 0.13, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

private nonisolated struct SunRays: Shape {
    func path(in r: CGRect) -> Path {
        let center = CGPoint(x: r.midX, y: r.midY)
        var p = Path()
        for ray in 0..<12 {
            let start = Angle.degrees(Double(ray) * 30)
            p.move(to: center)
            p.addArc(center: center, radius: r.width, startAngle: start, endAngle: start + .degrees(15), clockwise: false)
            p.closeSubpath()
        }
        return p
    }
}
