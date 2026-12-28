import CoachCore
import CoreMotion
import SwiftUI
import UIKit.UIGestureRecognizerSubclass

/// Feels knocks on the screen, with the touch and the motion sensor together.
/// iPhone needs no permission for this sensor, and nothing of it is kept.
@MainActor @Observable
final class KnockSensor {
    /// How many knocks of the three were felt.
    private(set) var count = 0

    @ObservationIgnored private lazy var motion = CMMotionManager()
    @ObservationIgnored private var detector: KnockDetector?
    @ObservationIgnored private var strengths: [Double] = []
    @ObservationIgnored private var whenDone: ([Double]) -> Void = { _ in }
    /// Ends the counting after the third knock, or after a long pause.
    @ObservationIgnored private var ending: Task<Void, Never>?

    /// Calls `whenDone` after every third knock, with the strengths of all three.
    func start(limit: Double? = nil, learns: Bool = false, whenDone: @escaping ([Double]) -> Void) {
        stop()
        self.whenDone = whenDone
        #if targetEnvironment(simulator)
        // The tests tap slowly, above all on a busy machine.
        detector = KnockDetector(learns: learns, bounce: 0, pause: 60)
        #else
        detector = KnockDetector(limit: limit ?? KnockDetector.standardLimit, learns: learns)
        #endif
        guard motion.isAccelerometerAvailable else { return }
        motion.accelerometerUpdateInterval = 0.01
        motion.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let data else { return }
            let (x, y, z) = (data.acceleration.x, data.acceleration.y, data.acceleration.z)
            let time = data.timestamp
            MainActor.assumeIsolated { self?.moved(x, y, z, at: time) }
        }
    }

    func stop() {
        if detector != nil { motion.stopAccelerometerUpdates() }
        ending?.cancel()
        detector = nil
        whenDone = { _ in }
        strengths = []
        count = 0
    }

    func touched(at time: TimeInterval) {
        #if targetEnvironment(simulator)
        // A simulator cannot be shaken, so there every tap is a knock.
        moved(0, 0, 0, at: time - 0.02)
        moved(0, 0, 0.4, at: time - 0.01)
        #endif
        felt(detector?.touch(at: time))
        #if targetEnvironment(simulator)
        moved(0, 0, 0.4, at: time + 0.2)
        #endif
    }

    private func moved(_ x: Double, _ y: Double, _ z: Double, at time: TimeInterval) {
        felt(detector?.moved(x: x, y: y, z: z, at: time))
    }

    private func felt(_ strength: Double?) {
        // The third knock was felt already, and its dot is still shown.
        guard let strength, let detector, count < KnockDetector.needed else { return }
        if detector.count == 1 { strengths = [] }
        strengths.append(strength)
        withAnimation(.spring(duration: 0.25, bounce: 0.5)) { count = strengths.count }
        Sounds.play(.rap)
        ending?.cancel()
        let isDone = count == KnockDetector.needed
        ending = Task {
            try? await Task.sleep(for: .seconds(isDone ? 0.35 : detector.pause))
            guard !Task.isCancelled else { return }
            let all = strengths
            strengths = []
            withAnimation(.smooth) { count = 0 }
            if isDone { whenDone(all) }
        }
    }
}

extension View {
    /// Listens for knocks anywhere on this view while `isOn` is true.
    func onKnocks(
        _ sensor: KnockSensor, isOn: Bool = true, learns: Bool = false, limit: Double? = nil,
        perform: @escaping ([Double]) -> Void
    ) -> some View {
        modifier(Listening(sensor: sensor, isOn: isOn, learns: learns, limit: limit, perform: perform))
    }
}

private struct Listening: ViewModifier {
    let sensor: KnockSensor
    let isOn: Bool
    let learns: Bool
    let limit: Double?
    let perform: ([Double]) -> Void

    @Environment(\.scenePhase) private var phase

    func body(content: Content) -> some View {
        // In the background the sensor would only cost battery.
        let listens = isOn && phase == .active
        content
            .contentShape(.rect)
            .gesture(KnockGesture { sensor.touched(at: $0) })
            .onChange(of: listens, initial: true) {
                if listens { sensor.start(limit: limit, learns: learns, whenDone: perform) } else { sensor.stop() }
            }
            .onDisappear { sensor.stop() }
            .sensoryFeedback(.impact(weight: .medium), trigger: sensor.count) { $1 > $0 }
    }
}

/// Reports the moment of every touch, and leaves the touch to everything else.
private struct KnockGesture: UIGestureRecognizerRepresentable {
    let onTouch: (TimeInterval) -> Void

    func makeUIGestureRecognizer(context: Context) -> Recognizer {
        let recognizer = Recognizer()
        recognizer.cancelsTouchesInView = false
        recognizer.onTouch = onTouch
        return recognizer
    }

    func updateUIGestureRecognizer(_ recognizer: Recognizer, context: Context) { recognizer.onTouch = onTouch }

    final class Recognizer: UIGestureRecognizer {
        var onTouch: (TimeInterval) -> Void = { _ in }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            if let touch = touches.first { onTouch(touch.timestamp) }
            state = .failed
        }
    }
}

/// One dot for each knock.
struct KnockDots: View {
    let count: Int

    var body: some View {
        HStack(spacing: 12) {
            ForEach(0..<KnockDetector.needed, id: \.self) { i in
                Circle()
                    .fill(i < count ? Color.forest : .soft)
                    .frame(width: 13, height: 13)
                    .scaleEffect(i < count ? 1.25 : 1)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(count) of \(KnockDetector.needed) knocks")
    }
}

/// A small jump with every knock.
struct Knocked: ViewModifier {
    let count: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: 1.0, trigger: reduceMotion ? 0 : count) { view, scale in
            view.scaleEffect(count > 0 ? scale : 1, anchor: .bottom)
        } keyframes: { _ in
            CubicKeyframe(0.92, duration: 0.07)
            CubicKeyframe(1.05, duration: 0.11)
            CubicKeyframe(1, duration: 0.12)
        }
    }
}
