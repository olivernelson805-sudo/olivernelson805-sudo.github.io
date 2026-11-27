import AVFoundation
import Foundation

/// Confines audio-player creation and playback to one background queue so taps stay responsive.
final class TapSoundPlayer: @unchecked Sendable {
    static let shared = TapSoundPlayer()
    private let queue = DispatchQueue(label: "com.colorbloom.tap-sound")
    private var player: AVAudioPlayer?

    private init() {}

    func play() {
        queue.async { [self] in
            #if SWIFT_PACKAGE
            let resourceBundle = Bundle.module
            #else
            let resourceBundle = Bundle.main
            #endif
            if player == nil, let soundURL = resourceBundle.url(forResource: "color", withExtension: "mp3") {
                player = try? AVAudioPlayer(contentsOf: soundURL)
            }
            player?.currentTime = 0
            player?.play()
        }
    }
}
