// Nick Conant-Hiley
// Designed by Nick in Burlington

import AppKit
import Combine

/// Routes movement sounds separately from stable confirmation.
@MainActor
final class AlignmentFeedback: ObservableObject {
    @Published var soundEnabled: Bool {
        didSet {
            cancelPreview()
            defaults.set(soundEnabled, forKey: "alignmentSoundEnabled")
        }
    }
    @Published var risingTicks: Bool {
        didSet {
            cancelPreview()
            defaults.set(risingTicks, forKey: "alignmentRisingTicks")
        }
    }
    @Published var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: "alignmentHapticsEnabled") }
    }

    @Published var freddieMode: Bool {
        didSet {
            cancelPreview()
            defaults.set(freddieMode, forKey: "alignmentFreddieMode")
            restoreClip()
        }
    }
    /// Only an explicit file selection persists. Resolve built-in files from
    /// the running app so moving or replacing the demo needs no migration.
    @Published private(set) var clipURL: URL?
    let bundledClipURL: URL?
    @Published private var activeClip: (url: URL, player: any AlignmentClip)?
    private let loadClip: @MainActor (URL) throws -> any AlignmentClip
    private var clip: (any AlignmentClip)? { activeClip?.player }
    var usesClip: Bool { freddieMode && clip != nil }
    var usesBundledClip: Bool { usesClip && activeClip?.url == bundledClipURL }

    private let defaults: UserDefaults
    private let playSound: () -> Void
    private let playApproach: (Int) -> Void
    private var previewTask: Task<Void, Never>?
    private let performHaptic: () -> Void

    init(
        defaults: UserDefaults = .standard,
        playSound: (() -> Void)? = nil,
        playApproach: ((Int) -> Void)? = nil,
        performHaptic: (() -> Void)? = nil,
        bundledClipURL: URL? = Bundle.main.url(forResource: "FreddieAyOh", withExtension: "wav"),
        loadClip: (@MainActor (URL) throws -> any AlignmentClip)? = nil
    ) {
        self.defaults = defaults
        self.bundledClipURL = bundledClipURL
        self.loadClip = loadClip ?? { url in
            if url == bundledClipURL { return try LocalAlignmentClip.bundled(at: url) }
            // Prepared cues are opt-in and scoped to one local recording.
            let sets = defaults.object(forKey: "alignmentClipExcerpts") as? [String: [String]]
            let excerpts = (sets?[url.path] ?? []).map { URL(fileURLWithPath: $0) }
            return try LocalAlignmentClip(url: url, excerptURLs: excerpts)
        }
        freddieMode = defaults.object(forKey: "alignmentFreddieMode") as? Bool ?? false
        if let path = defaults.object(forKey: "alignmentClipPath") as? String {
            clipURL = URL(fileURLWithPath: path)
        }
        soundEnabled = defaults.object(forKey: "alignmentSoundEnabled") as? Bool ?? true
        risingTicks = defaults.object(forKey: "alignmentRisingTicks") as? Bool ?? true
        hapticsEnabled = defaults.object(forKey: "alignmentHapticsEnabled") as? Bool ?? true

        if let playSound {
            self.playSound = playSound
        } else {
            // Load the small original sound once; playback itself is asynchronous.
            let sound = Bundle.main.url(forResource: "AlignmentTick", withExtension: "wav")
                .flatMap { NSSound(contentsOf: $0, byReference: false) }
            sound?.volume = 0.45
            self.playSound = {
                guard let sound, !sound.isPlaying else { return }
                sound.currentTime = 0
                sound.play()
            }
        }
        if let playApproach {
            self.playApproach = playApproach
        } else {
            let ticks = (0...5).map { index in
                Bundle.main.url(forResource: "Approach\(index)", withExtension: "wav")
                    .flatMap { NSSound(contentsOf: $0, byReference: false) }
            }
            self.playApproach = { index in
                guard ticks.indices.contains(index), let tick = ticks[index], !tick.isPlaying else { return }
                tick.volume = 0.22
                tick.currentTime = 0
                tick.play()
            }
        }
        self.performHaptic = performHaptic ?? {
            // The current input device and settings can change between requests.
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
        restoreClip()
    }

    private func restoreClip() {
        guard freddieMode else { activeClip = nil; return }
        for url in [clipURL, bundledClipURL].compactMap({ $0 }) {
            if let player = try? loadClip(url) {
                activeClip = (url, player)
                return
            }
        }
        activeClip = nil
    }

    func chooseClip(_ url: URL) throws {
        // An unreadable replacement must leave a working selection intact.
        let replacement = try loadClip(url)
        cancelPreview()
        clipURL = url
        activeClip = (url, replacement)
        defaults.set(url.path, forKey: "alignmentClipPath")
    }

    func forgetClip() {
        cancelPreview()
        clipURL = nil
        defaults.removeObject(forKey: "alignmentClipPath")
        restoreClip()
    }

    var isAnyEnabled: Bool { soundEnabled || hapticsEnabled }

    func approach(_ pitch: Int) {
        guard soundEnabled, risingTicks else { return }
        if usesClip, clip?.play(level: pitch) == true { return }
        playApproach(pitch)
    }

    func confirmAlignment() {
        if soundEnabled {
            let playedClip = usesClip && clip?.play(level: nil) == true
            if !playedClip { playSound() }
        }
        if hapticsEnabled { performHaptic() }
    }

    /// An explicit Settings button press tests exactly the enabled outputs.
    func preview() {
        cancelPreview()
        guard soundEnabled && risingTicks else { return confirmAlignment() }
        previewTask = Task { [weak self] in
            for pitch in [0, 2, 4, 5] {
                guard !Task.isCancelled, let self, self.soundEnabled, self.risingTicks else { return }
                self.approach(pitch)
                do { try await Task.sleep(for: .milliseconds(210)) } catch { return }
            }
            guard !Task.isCancelled else { return }
            self?.confirmAlignment()
        }
    }

    func cancelPreview() {
        clip?.stop()
        previewTask?.cancel()
        previewTask = nil
    }
}
