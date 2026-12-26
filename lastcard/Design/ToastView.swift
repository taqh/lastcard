import Foundation
import SwiftUI

struct ToastView: View {
    let text: String
    var body: some View {
        VStack {
            Spacer()
            Text(text)
                .font(Theme.rounded(15, .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(Capsule().fill(Color.black.opacity(0.75)))
                .padding(.bottom, 250)
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .allowsHitTesting(false)
    }
}
