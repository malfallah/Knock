import AVFoundation

/// Short sounds. Silent mode and the switch in the settings turn them off.
@MainActor
enum Sounds {
    enum Name: String, CaseIterable { case knock, rap, yes, no, key, open, doubt }

    private static let player = Player()

    /// Gets everything ready, so the first sound comes at once.
    static func prepare() {
        guard CoachStore.shared.state.settings.hasSounds else { return }
        Task(priority: .userInitiated) { await player.prepare() }
    }

    static func play(_ name: Name) {
        guard CoachStore.shared.state.settings.hasSounds else { return }
        Task(priority: .userInitiated) { await player.play(name) }
    }

    /// Starting a sound can take iPhone a moment, so all of it happens here,
    /// away from the screen.
    private actor Player {
        private var players: [Name: AVAudioPlayer] = [:]

        func prepare() {
            guard players.isEmpty else { return }
            // "Ambient" follows the silent switch and lets music play on.
            try? AVAudioSession.sharedInstance().setCategory(.ambient)
            for name in Name.allCases {
                guard let url = Bundle.main.url(forResource: name.rawValue, withExtension: "wav") else { continue }
                players[name] = try? AVAudioPlayer(contentsOf: url)
                players[name]?.prepareToPlay()
            }
        }

        func play(_ name: Name) {
            prepare()
            players[name]?.currentTime = 0
            players[name]?.play()
        }
    }
}
