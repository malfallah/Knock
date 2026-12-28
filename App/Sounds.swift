import AVFoundation

/// Short sounds. Silent mode and the switch in the settings turn them off.
@MainActor
enum Sounds {
    enum Name: String, CaseIterable { case knock, rap, yes, no, key, open, doubt }

    private static var players: [Name: AVAudioPlayer] = [:]

    /// Starting the sound takes iPhone a moment, so it happens ahead of time and
    /// away from the screen.
    static func prepare() {
        guard CoachStore.shared.state.settings.hasSounds else { return }
        Task.detached(priority: .userInitiated) {
            // "Ambient" follows the silent switch and lets music play on.
            try? AVAudioSession.sharedInstance().setCategory(.ambient)
            try? AVAudioSession.sharedInstance().setActive(true)
        }
    }

    static func play(_ name: Name) {
        guard CoachStore.shared.state.settings.hasSounds else { return }
        if players.isEmpty {
            for name in Name.allCases {
                guard let url = Bundle.main.url(forResource: name.rawValue, withExtension: "wav") else { continue }
                players[name] = try? AVAudioPlayer(contentsOf: url)
            }
        }
        players[name]?.currentTime = 0
        players[name]?.play()
    }
}
