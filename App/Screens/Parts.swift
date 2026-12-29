import CoachCore
import SwiftUI

/// Rows on a light card.
struct Card<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            Group(subviews: content) { rows in
                ForEach(rows) { row in
                    row
                    if row.id != rows.last?.id { Divider().overlay(Color.sand) }
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 3)
        .background(Color.field, in: .rect(cornerRadius: 24))
    }
}

/// A name, its value, and a way to change it.
struct SettingRow: View {
    let title: String
    var note: String?
    let value: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(title)
                    if let note { Text(note).font(.small).foregroundStyle(Color.muted) }
                }
                Spacer(minLength: 8)
                Text(value)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(Color.muted)
                Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(Color.farHill)
            }
            .frame(minHeight: 54)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue([value, note].compactMap(\.self).joined(separator: ", "))
    }
}

struct Chip: View {
    let text: String
    var symbol: String?
    var isOn = false

    var body: some View {
        HStack(spacing: 8) {
            Text(text)
            if let symbol { Image(systemName: symbol).font(.system(size: 11, weight: .bold)).foregroundStyle(Color.muted) }
        }
        .foregroundStyle(isOn ? .white : Color.ink)
        .padding(.horizontal, 15)
        .frame(minHeight: 40)
        .background(isOn ? Color.forest : .soft, in: .rect(cornerRadius: 20))
        .contentShape(.rect)
    }
}

/// Puts views next to each other, and goes on below when the line is full.
struct Flow: Layout {
    private static let space = 8.0

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        place(subviews, width: proposal.width ?? .infinity).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let places = place(subviews, width: bounds.width).places
        for (view, spot) in zip(subviews, places) {
            view.place(
                at: CGPoint(x: bounds.minX + spot.x, y: bounds.minY + spot.y),
                proposal: ProposedViewSize(width: bounds.width, height: nil)
            )
        }
    }

    private func place(_ views: Subviews, width: Double) -> (size: CGSize, places: [CGPoint]) {
        var places: [CGPoint] = []
        var x = 0.0, y = 0.0, line = 0.0, widest = 0.0
        for view in views {
            let size = view.sizeThatFits(ProposedViewSize(width: width.isFinite ? width : nil, height: nil))
            if x > 0, x + size.width > width {
                x = 0
                y += line + Self.space
                line = 0
            }
            places.append(CGPoint(x: x, y: y))
            x += size.width + Self.space
            line = max(line, size.height)
            widest = max(widest, x - Self.space)
        }
        return (CGSize(width: widest, height: y + line), places)
    }
}

/// The view through the open keyhole while time is free.
struct Window: View {
    var sunHeight: Double
    /// Nil for the one that was chosen.
    var place: Place?

    var body: some View {
        Drawing(size: Keyhole.size) {
            Scenery(sunHeight: sunHeight, place: place, standsAt: 0.27)
                .frame(width: 240, height: 280)
                .clipShape(Keyhole())
            Keyhole().stroke(CoachStore.shared.state.coat.color, style: StrokeStyle(lineWidth: 11, lineJoin: .round))
        }
    }
}

/// "45 min", "3 h" or "2 h 45 min".
func hours(_ minutes: Int) -> String {
    let parts = [minutes >= 60 ? "\(minutes / 60) h" : nil, minutes % 60 > 0 || minutes < 60 ? "\(minutes % 60) min" : nil]
    return parts.compactMap(\.self).joined(separator: " ")
}

extension Night {
    static func date(_ minute: Int) -> Date {
        Calendar.current.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: .now) ?? .now
    }

    var text: String { "\(Self.date(start).clock) – \(Self.date(end).clock)" }
}
