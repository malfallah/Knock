import CoachCore
import SwiftUI

/// The outline of the gatekeeper: a keyhole, as in the icon.
struct Keyhole: Shape {
    static let size = CGSize(width: 240, height: 280)
    /// The middle of the head, where the way in opens.
    static let center = CGPoint(x: 120, y: 102)

    /// 1 fills the frame. Larger values grow out of it.
    var zoom = 1.0
    nonisolated var animatableData: Double {
        get { zoom }
        set { zoom = newValue }
    }

    nonisolated func path(in rect: CGRect) -> Path {
        let outline = Path { path in
            path.move(to: CGPoint(x: 120, y: 22))
            path.addArc(
                center: Self.center, radius: 80, startAngle: .degrees(-90), endAngle: .degrees(54.7), clockwise: false
            )
            path.addLine(to: CGPoint(x: 192, y: 233))
            path.addQuadCurve(to: CGPoint(x: 182, y: 246), control: CGPoint(x: 196, y: 246))
            path.addLine(to: CGPoint(x: 58, y: 246))
            path.addQuadCurve(to: CGPoint(x: 48, y: 233), control: CGPoint(x: 44, y: 246))
            path.addLine(to: CGPoint(x: 74, y: 167))
            path.addArc(
                center: Self.center, radius: 80, startAngle: .degrees(125.3), endAngle: .degrees(270), clockwise: false
            )
            path.closeSubpath()
        }
        let scale = min(rect.width / Self.size.width, rect.height / Self.size.height)
        return outline.applying(
            CGAffineTransform(translationX: -Self.center.x, y: -Self.center.y)
                .concatenating(CGAffineTransform(scaleX: scale * zoom, y: scale * zoom))
                .concatenating(CGAffineTransform(
                    translationX: rect.midX + (Self.center.x - Self.size.width / 2) * scale,
                    y: rect.midY + (Self.center.y - Self.size.height / 2) * scale
                ))
        )
    }
}

/// The gatekeeper. Floats, blinks and shows what it thinks.
struct Knox: View {
    enum Mood: Equatable { case listening, reading, thinking, yes, no, doubt, asleep }
    enum Badge { case wrong, unsure }

    var mood = Mood.listening
    var badge: Badge?
    var showsLock = false
    enum Outfit: Equatable { case chosen, none, only(Costume) }

    var tint = Color.forest
    var outfit = Outfit.chosen
    var eyes = Color.field
    var pupils = Color.ink
    var isStill = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isUp = false
    @State private var isBlinking = false
    @State private var look = 0.0

    private var costume: Costume? {
        switch outfit {
        case .chosen: CoachStore.shared.state.costume
        case .none: nil
        case .only(let costume): costume
        }
    }
    private var shake: Double { mood == .no || mood == .doubt ? 1 : 0 }
    private var moves: Bool { !reduceMotion && !isStill }

    var body: some View {
        Drawing(size: Keyhole.size) {
            Ellipse().fill(Color.ink.opacity(0.13))
                .frame(width: isUp ? 84 : 108, height: 13)
                .position(x: 120, y: 268)
            ZStack(alignment: .topLeading) {
                if let costume { layer(costume.back) }
                Keyhole().fill(tint)
                if let costume { layer(costume.suit).mask { Keyhole() } }
                Path { path in
                    path.addArc(center: Keyhole.center, radius: 64, startAngle: .degrees(-88), endAngle: .degrees(56), clockwise: false)
                }
                .stroke(.white.opacity(0.16), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                eye(-1)
                eye(1)
                mouth
                    .stroke(eyes, style: StrokeStyle(lineWidth: 5.5, lineCap: .round))
                if let costume { layer(costume.front) }
                if showsLock { lock.transition(.opacity) }
                if let badge { mark(badge).transition(.scale(scale: 0.2, anchor: .init(x: 0.77, y: 0.16)).combined(with: .opacity)) }
            }
            .frame(width: 240, height: 280)
            .offset(y: isUp ? -12 : 0)
            .rotationEffect(.degrees(mood == .thinking && moves ? look * 3 : 0), anchor: .bottom)
            .keyframeAnimator(initialValue: Pose(), trigger: moves ? mood : .listening) { view, pose in
                view.offset(x: pose.x, y: pose.y)
            } keyframes: { _ in
                KeyframeTrack(\.x) {
                    CubicKeyframe(-11 * shake, duration: 0.08)
                    CubicKeyframe(10 * shake, duration: 0.1)
                    CubicKeyframe(-7 * shake, duration: 0.1)
                    CubicKeyframe(4 * shake, duration: 0.1)
                    CubicKeyframe(0, duration: 0.1)
                }
                KeyframeTrack(\.y) {
                    CubicKeyframe(mood == .yes ? -24 : 0, duration: 0.2)
                    CubicKeyframe(0, duration: 0.24)
                }
            }
            if mood == .asleep { snore }
        }
        .task(id: moves) { await live() }
        .accessibilityElement()
        .accessibilityLabel("\(CoachStore.shared.state.settings.keeperName), \(moodLabel)")
    }

    private struct Pose {
        var x = 0.0
        var y = 0.0
    }

    /// Blinks now and then, and looks around while reading.
    private func live() async {
        guard moves else { return }
        withAnimation(.easeInOut(duration: 1.9).repeatForever(autoreverses: true)) { isUp = true }
        withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { look = 1 }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(.random(in: 2.2...4.2)))
            withAnimation(.easeOut(duration: 0.08)) { isBlinking = true }
            try? await Task.sleep(for: .milliseconds(120))
            withAnimation(.easeIn(duration: 0.1)) { isBlinking = false }
        }
    }

    /// One part of the costume. Hats reach out of the frame.
    private func layer(_ pieces: [Piece]) -> some View {
        Picture(pieces: pieces, box: CGSize(width: 240, height: 360))
            .frame(width: 240, height: 360)
            .offset(y: -80)
            .frame(width: Keyhole.size.width, height: Keyhole.size.height, alignment: .top)
    }

    // MARK: Face

    @ViewBuilder
    private func eye(_ side: Double) -> some View {
        let x = 120 + side * 29
        switch mood {
        case .yes, .asleep:
            Path { path in
                let up = mood == .yes
                path.move(to: point(x - 20, up ? 102 : 96))
                path.addQuadCurve(to: point(x + 20, up ? 102 : 96), control: point(x, up ? 72 : 112))
            }
            .stroke(eyes, style: StrokeStyle(lineWidth: 6.5, lineCap: .round))
        default:
            ZStack {
                Circle().fill(eyes).frame(width: 40, height: 40)
                Circle().fill(pupils).frame(width: 20, height: 20).offset(x: pupil.x, y: pupil.y)
                Circle().fill(.white).frame(width: 6, height: 6).offset(x: pupil.x + 3.5, y: pupil.y - 3)
            }
            .scaleEffect(y: isBlinking && mood != .no ? 0.08 : 1)
            .position(x: x, y: 96)
            if mood == .no || (mood == .doubt && side < 0) {
                // The lid that makes the look strict.
                Path { path in
                    path.move(to: point(x - 23, 72))
                    path.addLine(to: point(x + 23, 72))
                    path.addLine(to: point(x + 23, side < 0 ? 94 : 86))
                    path.addLine(to: point(x - 23, side < 0 ? 86 : 94))
                    path.closeSubpath()
                }
                .fill(costume?.mask ?? tint)
            } else if mood == .doubt {
                Path { path in
                    path.move(to: point(130, 66))
                    path.addQuadCurve(to: point(168, 65), control: point(149, 53))
                }
                .stroke(eyes, style: StrokeStyle(lineWidth: 6, lineCap: .round))
            }
        }
    }

    private var pupil: CGPoint {
        switch mood {
        case .thinking: CGPoint(x: 6, y: -7)
        case .reading: CGPoint(x: -7 + 14 * look, y: 8)
        case .no, .doubt: CGPoint(x: 0, y: 3)
        default: .zero
        }
    }

    private var mouth: Path {
        let (a, control, b) = switch mood {
        case .listening: (point(107, 134), point(120, 143), point(133, 134))
        case .reading, .thinking: (point(111, 137), point(120, 137), point(129, 137))
        case .yes: (point(101, 130), point(120, 155), point(139, 130))
        case .no: (point(105, 141), point(120, 129), point(135, 141))
        case .doubt: (point(108, 139), point(122, 132), point(134, 137))
        case .asleep: (point(114, 136), point(120, 142), point(126, 136))
        }
        return Path { path in
            path.move(to: a)
            path.addQuadCurve(to: b, control: control)
        }
    }

    private var lock: some View {
        ZStack(alignment: .topLeading) {
            Circle().frame(width: 18, height: 18).position(x: 120, y: 192)
            Path { path in
                path.addLines([point(116, 194), point(124, 194), point(128, 218), point(112, 218)])
                path.closeSubpath()
            }
            .fill()
        }
        .foregroundStyle(Color.nightSky)
    }

    private func mark(_ badge: Badge) -> some View {
        Text(badge == .wrong ? "✕" : "?")
            .font(.custom("Outfit-SemiBold", fixedSize: 28))
            .foregroundStyle(badge == .wrong ? .white : Color.ink)
            .frame(width: 48, height: 48)
            .background(badge == .wrong ? Color.alert : .sun, in: .circle)
            .position(x: 184, y: 44)
    }

    private var snore: some View {
        ForEach(0..<2, id: \.self) { i in
            Text("z")
                .font(.custom("Outfit-SemiBold", fixedSize: i == 0 ? 34 : 24))
                .foregroundStyle(Color.sand)
                .position(x: 212 + Double(i) * 20, y: 48 - Double(i) * 24)
                .offset(y: isUp ? -8 : 0)
        }
    }

    private var moodLabel: String {
        switch mood {
        case .listening: "listening"
        case .reading, .thinking: "thinking"
        case .yes: "smiling"
        case .no: "says no"
        case .doubt: "does not believe it"
        case .asleep: "asleep"
        }
    }
}

/// The pass, as a gold key. Its tip is at the point (124, 30).
struct Key: View {
    static let size = CGSize(width: 130, height: 60)
    static let dark = Color(hex: 0xE0AE55)

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 5).fill(Self.dark).frame(width: 74, height: 12).position(x: 87, y: 30)
            Rectangle().fill(Self.dark).frame(width: 9, height: 17).position(x: 102, y: 42)
            Rectangle().fill(Self.dark).frame(width: 9, height: 13).position(x: 116, y: 40)
            Circle().strokeBorder(Color.sun, lineWidth: 13).frame(width: 50, height: 50).position(x: 28, y: 30)
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }
}

/// The key turns, and the keyhole grows until the way is open.
struct Opening: View {
    let whenDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isIn = false
    @State private var isTurned = false
    @State private var isLit = false
    @State private var zoom = 1.0

    var body: some View {
        GeometryReader { space in
            let width = min(space.size.width * 0.62, 260)
            let height = width * Keyhole.size.height / Keyhole.size.width
            let center = CGPoint(x: space.size.width / 2, y: space.size.height * 0.4)
            let scale = width / Keyhole.size.width
            ZStack {
                Color.sand
                Knox(mood: isTurned ? .yes : .listening, showsLock: true, isStill: true)
                    .frame(width: width, height: height)
                    .position(center)
                    .opacity(isLit ? 0 : 1)
                Key()
                    .scaleEffect(x: scale, y: scale * (isTurned ? -1 : 1))
                    .rotationEffect(.degrees(isIn ? 0 : -30))
                    .position(
                        x: isIn ? center.x - (Key.size.width / 2 - 6) * scale : -90,
                        y: center.y + (isIn ? 60 : 190) * scale
                    )
                    .opacity(isLit ? 0 : 1)
                Scenery(sunHeight: 1, lift: 0.15)
                    .mask { Keyhole(zoom: zoom).frame(width: width, height: height).position(center) }
                    .opacity(isLit ? 1 : 0)
            }
        }
        .ignoresSafeArea()
        .accessibilityElement()
        .accessibilityLabel("The key turns and the door opens")
        .task { await play() }
    }

    private func play() async {
        guard !reduceMotion else {
            Sounds.play(.open)
            isLit = true
            zoom = 14
            try? await Task.sleep(for: .seconds(0.6))
            if !Task.isCancelled { whenDone() }
            return
        }
        try? await Task.sleep(for: .seconds(0.15))
        withAnimation(.smooth(duration: 0.75)) { isIn = true }
        try? await Task.sleep(for: .seconds(0.85))
        guard !Task.isCancelled else { return }
        Sounds.play(.key)
        withAnimation(.smooth(duration: 0.35)) { isTurned = true }
        try? await Task.sleep(for: .seconds(0.5))
        guard !Task.isCancelled else { return }
        Sounds.play(.open)
        withAnimation(.easeInOut(duration: 0.3)) { isLit = true }
        try? await Task.sleep(for: .seconds(0.2))
        withAnimation(.easeIn(duration: 0.75)) { zoom = 14 }
        try? await Task.sleep(for: .seconds(0.9))
        // The screen may be gone, because the gate closed.
        if !Task.isCancelled { whenDone() }
    }
}
