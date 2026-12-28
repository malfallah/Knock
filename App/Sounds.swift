import AVFoundation

/// Short sounds. Silent mode and the switch in the settings turn them off.
@MainActor
enum Sounds {
    enum Name: String, CaseIterable { case knock, rap, yes, no, key, open, doubt }

    private static var players: [Name: AVAudioPlayer] = [:]

    static func play(_ name: Name) {
        guard CoachStore.shared.state.settings.hasSounds else { return }
        if players.isEmpty {
            // "Ambient" follows the silent switch and lets music play on.
            try? AVAudioSession.sharedInstance().setCategory(.ambient)
            for name in Name.allCases {
                guard let url = Bundle.main.url(forResource: name.rawValue, withExtension: "wav") else { continue }
                players[name] = try? AVAudioPlayer(contentsOf: url)
            }
        }
        players[name]?.currentTime = 0
        players[name]?.play()
    }
}
