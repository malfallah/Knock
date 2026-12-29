import CoachCore
import SwiftUI

/// Draws in the coordinates of the design and scales to the space there is.
struct Drawing<Content: View>: View {
    let size: CGSize
    @ViewBuilder let content: Content

    var body: some View {
        GeometryReader { space in
            let scale = min(space.size.width / size.width, space.size.height / size.height)
            ZStack(alignment: .topLeading) { content }
                .frame(width: size.width, height: size.height, alignment: .topLeading)
                .scaleEffect(scale)
                .position(x: space.size.width / 2, y: space.size.height / 2)
        }
        .aspectRatio(size, contentMode: .fit)
    }
}

func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

/// A picture made of areas and discs.
struct Picture: View {
    let pieces: [Piece]
    var box = CGSize(width: 100, height: 100)

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / box.width, y: size.height / box.height)
            for piece in pieces {
                let n = piece.numbers
                var path = Path()
                if n.count == 3 {
                    path.addEllipse(in: CGRect(x: n[0] - n[2], y: n[1] - n[2], width: n[2] * 2, height: n[2] * 2))
                } else {
                    path.addLines(stride(from: 0, to: n.count - 1, by: 2).map { point(n[$0], n[$0 + 1]) })
                    path.closeSubpath()
                }
                context.fill(path, with: .color(Color(hex: piece.color)))
            }
        }
    }
}

/// The place behind the door. The sun goes down with the time.
struct Scenery: View {
    var sunHeight: Double
    /// Nil for the one that was chosen, with its visitors.
    var place: Place?
    /// Where the thing that stands there begins, from 0 to 1.
    var standsAt = 0.08
    /// Moves the land up, to make room for text below it.
    var lift = 0.0

    private let store = CoachStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isUp = false

    private static let stars: [(x: Double, y: Double)] = [
        (0.12, 0.2), (0.3, 0.1), (0.44, 0.25), (0.55, 0.06), (0.72, 0.1), (0.85, 0.24), (0.2, 0.38), (0.8, 0.4), (0.92, 0.12),
    ]

    var body: some View {
        GeometryReader { space in
            let w = space.size.width, h = space.size.height
            let here = place ?? store.state.place, look = here.look
            ZStack(alignment: .topLeading) {
                look.sky
                if look.isNight {
                    ForEach(Self.stars.indices, id: \.self) { i in
                        let size = w * (i % 2 == 0 ? 0.016 : 0.01)
                        Circle().fill(Color(hex: 0xFBE7AE)).frame(width: size, height: size)
                            .position(x: Self.stars[i].x * w, y: Self.stars[i].y * h * (1 - lift * 1.6))
                    }
                }
                sun(look, w)
                    .position(x: w * 0.63, y: h * (0.56 - lift - (0.32 - lift * 0.6) * sunHeight))
                wave(w, h, from: 0.55 - lift, 0.48 - lift, 0.53 - lift, 0.58 - lift, 0.49 - lift).fill(look.far)
                Picture(pieces: here.pieces)
                    .frame(width: w * 0.42, height: w * 0.42)
                    .offset(x: w * standsAt, y: h * (0.665 - lift) - w * 0.42)
                wave(w, h, from: 0.66 - lift, 0.6 - lift, 0.65 - lift, 0.7 - lift, 0.63 - lift).fill(look.near)
                if place == nil {
                    ForEach(store.state.visitors, id: \.self) { visitor in
                        Picture(pieces: visitor.pieces)
                            .frame(width: w * 0.15, height: w * 0.15)
                            .position(x: w * visitor.spot.x, y: h * (visitor.spot.y - lift * 0.75))
                            .offset(y: isUp ? -w * 0.015 : 0)
                    }
                }
                LinearGradient(colors: [look.deep.opacity(0), look.deep], startPoint: .init(x: 0.5, y: 0.66 - lift),
                    endPoint: .init(x: 0.5, y: 1 - lift * 2))
            }
        }
        .onAppear {
            guard !reduceMotion, place == nil else { return }
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) { isUp = true }
        }
    }

    private func sun(_ look: Place.Look, _ w: Double) -> some View {
        ZStack {
            Circle().fill(look.sun).frame(width: w * 0.28, height: w * 0.28)
            if let land = look.land {
                Circle().fill(land).frame(width: w * 0.12, height: w * 0.12).offset(x: -w * 0.04, y: -w * 0.04)
                Circle().fill(land).frame(width: w * 0.07, height: w * 0.07).offset(x: w * 0.06, y: w * 0.05)
            }
        }
    }

    private func wave(_ w: Double, _ h: Double, from a: Double, _ b: Double, _ c: Double, _ d: Double, _ e: Double) -> Path {
        Path { path in
            path.move(to: point(0, a * h))
            path.addQuadCurve(to: point(w * 0.5, c * h), control: point(w * 0.25, b * h))
            path.addQuadCurve(to: point(w, e * h), control: point(w * 0.75, d * h))
            path.addLine(to: point(w, h))
            path.addLine(to: point(0, h))
            path.closeSubpath()
        }
    }
}
