import Foundation
import SwiftUI

struct TableInfoView: View {
    let snapshot: TableSnapshot

    var body: some View {
        let s = snapshot
        VStack(alignment: .leading, spacing: 12) {
            if let need = s.calledSuit {
                HStack(spacing: 10) {
                    SuitGlyph(suit: need, color: .white).frame(width: 30, height: 30)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("TABLE NEEDS").font(Theme.rounded(10, .heavy)).tracking(2).opacity(0.8)
                        Text(need.name).font(Theme.rounded(22, .black))
                    }
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.color(for: need)))
            }
            if s.pendingPick > 0 {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                    Text("PICK \(s.pendingPick) incoming").font(Theme.rounded(16, .black))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.wine))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("HOUSE RULES").font(Theme.rounded(10, .heavy)).tracking(2).foregroundStyle(Theme.gold)
                Text(s.settings.summary)
                    .font(Theme.rounded(12, .semibold))
                    .foregroundStyle(.white.opacity(0.7))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .panel(opacity: 0.22, radius: 14)
        }
        .animation(.spring(response: 0.35), value: s.calledSuit)
        .animation(.spring(response: 0.35), value: s.pendingPick)
    }
}

struct MarketPile: View {
    let count: Int
    let active: Bool
    let urgent: Bool
    let pending: Int
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 10) {
                ZStack {
                    ForEach(0..<min(4, max(count, 1)), id: \.self) { i in
                        CardView(card: nil, faceUp: false, width: 112)
                            .offset(x: CGFloat(i) * 2.5, y: CGFloat(-i) * 2.5)
                    }
                }
                .opacity(count == 0 ? 0.3 : 1)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Theme.gold, lineWidth: urgent ? 4 : 0)
                        .padding(-6)
                )
                .scaleEffect(hover && active ? 1.05 : 1)
                VStack(spacing: 0) {
                    Text(pending > 0 && active ? "PICK \(pending)" : "MARKET").font(Theme.rounded(14, .black)).foregroundStyle(.white)
                    Text("\(count) left").font(Theme.rounded(12, .bold)).foregroundStyle(.white.opacity(0.65))
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(!active)
        .onHover { h in withAnimation(.spring(response: 0.25)) { hover = h } }
    }
}

struct DiscardPile: View {
    let top: Card?
    let count: Int
    let pickThree: Bool

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                ForEach(0..<min(3, max(count - 1, 0)), id: \.self) { i in
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Theme.creamDeep)
                        .frame(width: 136, height: 136 * 1.42)
                        .rotationEffect(.degrees(Double((count + i * 7) % 11) - 5))
                        .shadow(color: .black.opacity(0.25), radius: 2)
                }
                if let top {
                    CardView(card: top, width: 136, pickThree: pickThree)
                        .id(top.id)
                        .transition(.asymmetric(insertion: .scale(scale: 1.5).combined(with: .opacity).combined(with: .offset(y: 120)), removal: .opacity))
                }
            }
            .animation(.spring(response: 0.38, dampingFraction: 0.62), value: top?.id)
            Text("ON THE TABLE").font(Theme.rounded(12, .black)).foregroundStyle(.white.opacity(0.7))
        }
    }
}

struct EventLogView: View {
    let events: [GameEvent]

    var body: some View {
        let recent = Array(events.suffix(8))
        VStack(alignment: .leading, spacing: 6) {
            Text("TABLE TALK").font(Theme.rounded(11, .heavy)).tracking(2).foregroundStyle(Theme.gold)
            ForEach(Array(recent.enumerated()), id: \.element.id) { i, ev in
                Text(ev.text)
                    .font(Theme.rounded(12.5, .medium))
                    .foregroundStyle(.white.opacity(0.4 + 0.6 * Double(i + 1) / Double(max(recent.count, 1))))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .frame(width: 260, alignment: .leading)
        .panel(opacity: 0.25, radius: 16)
    }
}

struct StatusLine: View {
    let snapshot: TableSnapshot

    var body: some View {
        Text(text)
            .font(Theme.rounded(18, .heavy))
            .foregroundStyle(snapshot.isMyTurn ? Theme.gold : .white.opacity(0.8))
            .shadow(color: .black.opacity(0.4), radius: 2, y: 1)
            .animation(.easeInOut(duration: 0.2), value: text)
    }

    private var text: String {
        let s = snapshot
        guard s.phase == .playing else { return " " }
        guard s.isMyTurn else { return "\(s.currentSeat?.name ?? "Someone") is playing…" }
        if let n = s.comboNumber {
            return "Combo! Play another \(n), or tap Done (\(s.comboCount) down so far)"
        }
        if s.pendingPick > 0 {
            if !s.playableIds.isEmpty { return "Pick \(s.pendingPick) is coming for you! Defend with a \(s.defendNumber ?? 2) or go to market" }
            return "Ouch. Go to market and pick \(s.pendingPick)"
        }
        if s.playableIds.isEmpty { return "Nothing to play. Go to market (M)" }
        if let need = s.calledSuit { return "Your turn! The table needs \(need.name) \(need.symbol)" }
        if let top = s.topCard { return "Your turn! Match \(top.suit.name) or \(top.number)" }
        return "Your turn!"
    }
}
