import Foundation
import SwiftUI

/// The app icon, drawn in SwiftUI. ScreenSnapshots renders it to icon.png when the
/// icon needs regenerating; the PNGs live in Assets.xcassets/AppIcon.appiconset.
struct AppIconView: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 186, style: .continuous)
                .fill(RadialGradient(colors: [Theme.feltLight, Theme.felt, Theme.feltDark], center: .center, startRadius: 20, endRadius: 560))
                .overlay(
                    AnkaraPattern(tile: 120, opacity: 0.16, lineWidth: 9)
                        .clipShape(RoundedRectangle(cornerRadius: 186, style: .continuous))
                )
                .overlay(RoundedRectangle(cornerRadius: 186, style: .continuous).strokeBorder(Theme.gold.opacity(0.5), lineWidth: 10))
                .frame(width: 824, height: 824)
                .shadow(color: .black.opacity(0.35), radius: 20, y: 10)
            CardView(card: nil, faceUp: false, width: 330)
                .rotationEffect(.degrees(-16))
                .offset(x: -110, y: 10)
            CardView(card: Card(id: 0, suit: .whot, number: 20), width: 340)
                .rotationEffect(.degrees(12))
                .offset(x: 100, y: -10)
        }
        .frame(width: 1024, height: 1024)
    }
}
