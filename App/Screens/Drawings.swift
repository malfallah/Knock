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

private func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

/// Two waves, closed at the bottom.
private func hill(
    from start: Double, _ c1: CGPoint, _ p1: CGPoint, _ c2: CGPoint, _ p2: CGPoint, bottom: Double
) -> Path {
    Path { path in
        path.move(to: point(0, start))
        path.addQuadCurve(to: p1, control: c1)
        path.addQuadCurve(to: p2, control: c2)
        path.addLine(to: point(p2.x, bottom))
        path.addLine(to: point(0, bottom))
        path.closeSubpath()
    }
}

private func arch(center: CGPoint, radius: Double, bottom: Double) -> Path {
    Path { path in
        path.move(to: point(center.x - radius, bottom))
        path.addArc(center: center, radius: radius, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        path.addLine(to: point(center.x + radius, bottom))
        path.closeSubpath()
    }
}

// MARK: Tree

struct Leaves: Equatable {
    let dark, middle, light: Color

    static let green = Leaves(dark: Color(hex: 0x2F5D46), middle: Color(hex: 0x4C7F58), light: Color(hex: 0x7FA870))
    private static let coral = Leaves(dark: Color(hex: 0xC96A45), middle: Color(hex: 0xE08C5F), light: Color(hex: 0xF4B78C))
    private static let gold = Leaves(dark: Color(hex: 0xD99A2B), middle: Color(hex: 0xEDB84C), light: Color(hex: 0xF8D98A))
    private static let blossom = Leaves(dark: Color(hex: 0xC9548A), middle: Color(hex: 0xE684AC), light: Color(hex: 0xF7BCD0))

    /// The bright colors of a finished tree. Longer challenges grow rarer ones.
    static func finished(goal: Int) -> Leaves {
        goal >= 30 ? blossom : goal >= 14 ? gold : coral
    }
}

/// The tree with seven branches. `growth` fills them one after another.
struct TreeDrawing: View {
    static let size = CGSize(width: 346, height: 378)
    static let clusters: [(x: Double, y: Double, r: Double)] = [
        (112, 236, 36), (236, 230, 36), (92, 184, 34), (254, 176, 34), (142, 172, 42), (205, 160, 42), (172, 112, 46),
    ]
    private static let branches: [(CGPoint, CGPoint, CGPoint)] = [
        (point(173, 300), point(150, 262), point(116, 240)), (point(175, 290), point(205, 258), point(234, 234)),
        (point(171, 268), point(130, 222), point(96, 188)), (point(176, 262), point(222, 214), point(250, 180)),
        (point(172, 250), point(160, 210), point(144, 176)), (point(175, 240), point(192, 196), point(204, 166)),
        (point(173, 240), point(176, 170), point(172, 118)),
    ]

    var growth: Double
    var leaves = Leaves.green
    var showsGhosts = false

    /// How far one branch is grown, from 0 to 1.
    private func part(_ i: Int) -> Double {
        // The small number makes up for rounding, as in 3 / 7 * 7.
        min(1, max(0, growth * Double(Self.clusters.count) - Double(i) + 0.0001))
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Path { path in
                path.move(to: point(158, 378))
                path.addQuadCurve(to: point(167, 288), control: point(168, 328))
                path.addQuadCurve(to: point(173, 236), control: point(168, 254))
                path.addQuadCurve(to: point(179, 288), control: point(178, 254))
                path.addQuadCurve(to: point(190, 378), control: point(178, 328))
                path.closeSubpath()
            }
            .fill(Color.trunk)
            ForEach(Self.clusters.indices, id: \.self) { i in
                if part(i) > 0.01 {
                    let (from, control, to) = Self.branches[i]
                    Path { path in
                        path.move(to: from)
                        path.addQuadCurve(to: to, control: control)
                    }
                    .trim(from: 0, to: part(i))
                    .stroke(Color.trunk, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                }
            }
            ForEach(Self.clusters.indices, id: \.self) { i in
                let (x, y, r) = Self.clusters[i]
                if part(i) > 0.01 {
                    let s = 0.35 + 0.65 * part(i)
                    disc(x, y, r * s, leaves.dark)
                    disc(x - r * 0.12 * s, y - r * 0.16 * s, r * 0.76 * s, leaves.middle)
                    disc(x - r * 0.26 * s, y - r * 0.34 * s, r * 0.4 * s, leaves.light)
                } else if showsGhosts {
                    Circle()
                        .stroke(Color.ink.opacity(0.45), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [3, 7]))
                        .frame(width: 2 * (r - 3), height: 2 * (r - 3))
                        .position(x: x, y: y)
                }
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }

    private func disc(_ x: Double, _ y: Double, _ r: Double, _ color: Color) -> some View {
        Circle().fill(color).frame(width: 2 * r, height: 2 * r).position(x: x, y: y)
    }
}

extension TreeDrawing: Animatable {
    nonisolated var animatableData: Double {
        get { growth }
        set { growth = newValue }
    }
}

/// The wide view of the hills on the tree and grove screens.
struct Landscape<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        Drawing(size: CGSize(width: 346, height: 399)) {
            Rectangle().fill(Color.sky).frame(width: 346, height: 399)
            Circle().fill(Color.sun).frame(width: 60, height: 60).position(x: 286, y: 66)
            hill(from: 306, point(90, 260), point(190, 292), point(290, 324), point(350, 270), bottom: 399)
                .fill(Color.farHill)
            hill(from: 358, point(110, 332), point(200, 354), point(290, 376), point(350, 346), bottom: 399)
                .fill(Color.nearHill)
            content
        }
        .clipped()
    }
}

// MARK: Door

/// The door. `openness` goes from 0, closed, to 1.
struct DoorDrawing: View {
    enum View { case day(sunHeight: Double), night }

    let view: DoorDrawing.View
    var openness: Double
    var growth = 0.0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var breathes = false

    private static let opening = arch(center: point(150, 130), radius: 100, bottom: 330)

    var body: some SwiftUI.View {
        Drawing(size: CGSize(width: 300, height: 340)) {
            arch(center: point(150, 130), radius: 118, bottom: 330).fill(isNight ? Color.nightFrame : .soft)
            ZStack(alignment: .topLeading) {
                switch view {
                case .day(let sunHeight): day(sunHeight)
                case .night: NightSky()
                }
            }
            .frame(width: 300, height: 340)
            .clipShape(Fixed(path: Self.opening))
            if !isNight {
                ZStack(alignment: .topLeading) {
                    Self.opening.fill(Color.forest)
                    arch(center: point(150, 140), radius: 72, bottom: 300).stroke(.white.opacity(0.2), lineWidth: 3)
                    Circle().fill(Color.sun).frame(width: 14, height: 14).position(x: 228, y: 214)
                }
                .frame(width: 300, height: 340)
                .scaleEffect(x: 1 - 0.8 * openness - (breathes ? 0.08 : 0.03), anchor: UnitPoint(x: 50.0 / 300, y: 1))
            }
            RoundedRectangle(cornerRadius: 2).fill(isNight ? Color.sand : .ink)
                .frame(width: 272, height: 4).position(x: 150, y: 330)
        }
        .frame(maxWidth: 300)
        .onAppear {
            guard !reduceMotion, !isNight, openness == 0 else { return }
            withAnimation(.easeInOut(duration: 2.5).repeatForever(autoreverses: true)) { breathes = true }
        }
    }

    private var isNight: Bool {
        if case .night = view { true } else { false }
    }

    @ViewBuilder
    private func day(_ sunHeight: Double) -> some SwiftUI.View {
        Rectangle().fill(Color.sky).frame(width: 300, height: 340)
        Circle().fill(Color.sun).frame(width: 60, height: 60).position(x: 206, y: 262 - 160 * sunHeight)
        hill(from: 236, point(80, 192), point(160, 224), point(240, 256), point(310, 204), bottom: 344)
            .fill(Color.farHill)
        hill(from: 276, point(100, 242), point(180, 270), point(260, 298), point(310, 262), bottom: 344)
            .fill(Color.nearHill)
        // A trunk without a single leaf would look like a mistake.
        if growth > 0 {
            TreeDrawing(growth: growth)
                .scaleEffect(0.37, anchor: .topLeading)
                .offset(x: 88, y: 166)
        }
    }
}

private struct NightSky: View {
    private static let stars: [(Double, Double, Double)] = [
        (90, 60, 2), (212, 62, 2.5), (120, 74, 3), (152, 58, 2), (80, 110, 2.5), (108, 98, 2), (140, 104, 2.5),
        (128, 140, 2), (88, 158, 2.5), (112, 182, 3), (166, 170, 2), (206, 180, 2.5), (228, 152, 2), (74, 200, 2),
    ]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDim = false

    var body: some View {
        Rectangle().fill(Color.nightSky).frame(width: 300, height: 340)
        ForEach(Self.stars.indices, id: \.self) { i in
            let (x, y, r) = Self.stars[i]
            Circle().fill(Color.sand)
                .frame(width: 2 * r, height: 2 * r)
                .position(x: x, y: y)
                .opacity(isDim == (i % 2 == 0) ? 0.35 : 1)
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: true)) { isDim = true }
        }
        Path(ellipseIn: CGRect(x: 160, y: 83.5, width: 60, height: 60))
            .subtracting(Path(ellipseIn: CGRect(x: 190.5, y: 74, width: 52, height: 52)))
            .fill(Color.sun)
        hill(from: 256, point(80, 216), point(160, 244), point(240, 272), point(310, 228), bottom: 344)
            .fill(Color.nightFarHill)
        hill(from: 292, point(100, 262), point(180, 286), point(260, 310), point(310, 278), bottom: 344)
            .fill(Color.nightNearHill)
    }
}

/// A path that stays where it is, for clipping.
private struct Fixed: Shape {
    let path: Path
    nonisolated func path(in rect: CGRect) -> Path { path }
}

/// The sprout on the planting screen.
struct Sprout: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isUp = false

    var body: some View {
        Drawing(size: CGSize(width: 334, height: 230)) {
            ZStack(alignment: .topLeading) {
                Path { path in
                    path.move(to: point(167, 176))
                    path.addLine(to: point(167, 104))
                }
                .stroke(Leaves.green.dark, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                Path { path in
                    path.move(to: point(167, 118))
                    path.addQuadCurve(to: point(111, 72), control: point(161, 72))
                    path.addQuadCurve(to: point(167, 118), control: point(115, 120))
                }
                .fill(Leaves.green.middle)
                Path { path in
                    path.move(to: point(167, 106))
                    path.addQuadCurve(to: point(217, 60), control: point(171, 64))
                    path.addQuadCurve(to: point(167, 106), control: point(215, 106))
                }
                .fill(Leaves.green.dark)
            }
            .frame(width: 334, height: 230)
            .scaleEffect(isUp ? 1 : 0.01, anchor: UnitPoint(x: 0.5, y: 172.0 / 230))
            Path { path in
                path.move(to: point(20, 190))
                path.addQuadCurve(to: point(314, 190), control: point(167, 146))
                path.addLine(to: point(314, 230))
                path.addLine(to: point(20, 230))
                path.closeSubpath()
            }
            .fill(Color.trunk)
        }
        .onAppear {
            withAnimation(reduceMotion ? nil : .spring(duration: 0.9, bounce: 0.4)) { isUp = true }
        }
        .accessibilityHidden(true)
    }
}
