import AVFAudio
import Foundation

/// The chosen recording stays on the Mac. Only one cue plays at
/// a time, even during a quick reversal.
@MainActor
protocol AlignmentClip: AnyObject {
    func play(level: Int?) -> Bool
    func stop()
}

@MainActor
final class LocalAlignmentClip: AlignmentClip {
    private let confirmation: AVAudioPlayer
    private let excerpts: [AVAudioPlayer]
    private var active: AVAudioPlayer?
    var hasPreparedExcerpts: Bool { !excerpts.isEmpty }
    private var cutoff: Task<Void, Never>?

    static func bundled(at url: URL) throws -> LocalAlignmentClip {
        let directory = url.deletingLastPathComponent()
        let cues = (0..<6).map { directory.appendingPathComponent("FreddieApproach\($0).wav") }
        return try LocalAlignmentClip(url: url, excerptURLs: cues)
    }

    init(url: URL, excerptURLs: [URL] = []) throws {
        confirmation = try Self.makePlayer(url)
        // A partial set would mix unrelated sounds. Use ordinary slicing instead.
        if excerptURLs.count == 6, let players = try? excerptURLs.map(Self.makePlayer),
           players.allSatisfy({ $0.duration <= 0.15 }) {
            excerpts = players
        } else {
            excerpts = []
        }
    }

    private static func makePlayer(_ url: URL) throws -> AVAudioPlayer {
        guard url.isFileURL else { throw CocoaError(.fileReadUnsupportedScheme) }
        let player = try AVAudioPlayer(contentsOf: url)
        guard player.duration.isFinite, player.duration > 0, player.prepareToPlay() else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return player
    }

    /// Preview later parts of the same recording as the lid approaches.
    /// A nil level plays the confirmation from the start.
    static func cue(level: Int?, duration: TimeInterval) -> (start: Double, length: Double, volume: Float) {
        let duration = min(duration, 4)
        guard let level else { return (0, duration, 0.45) }
        let progress = Double(min(5, max(0, level))) / 5
        let length = min(duration, 0.14)
        return ((duration - length) * progress, length, Float(0.15 + 0.17 * progress))
    }

    func play(level: Int?) -> Bool {
        stop()
        let player: AVAudioPlayer
        if let level, excerpts.indices.contains(level) {
            player = excerpts[level]
        } else {
            player = confirmation
        }
        let cue = Self.cue(level: level, duration: player.duration)
        player.currentTime = cue.start
        player.volume = 0
        guard player.play() else { return false }
        active = player
        player.setVolume(cue.volume, fadeDuration: 0.005)
        cutoff = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(max(0, cue.length - 0.02)))
                self?.active?.setVolume(0, fadeDuration: 0.02)
                try await Task.sleep(for: .milliseconds(20))
                self?.active?.pause()
            } catch { return }
        }
        return true
    }

    func stop() {
        cutoff?.cancel()
        cutoff = nil
        active?.pause()
        active = nil
    }
}
