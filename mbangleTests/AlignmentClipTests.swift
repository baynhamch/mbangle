import XCTest
@testable import mbangle

@MainActor
final class AlignmentClipTests: XCTestCase {
    private final class TestClip: AlignmentClip {
        var requests: [Int?] = []
        var stops = 0
        var playable = true
        func play(level: Int?) -> Bool {
            requests.append(level)
            return playable
        }
        func stop() { stops += 1 }
    }

    private let suite = "AlignmentClipTests.\(UUID().uuidString)"
    private var defaults: UserDefaults { UserDefaults(suiteName: suite)! }
    private let source = URL(fileURLWithPath: "/example/warmup.wav")
    private let bundled = URL(fileURLWithPath: "/example/Demo.app/Contents/Resources/FreddieAyOh.wav")

    func testDefaultClipOnThisBuildLoadsWithoutPreferencesOrAFilePicker() throws {
        defer { defaults.removePersistentDomain(forName: suite) }
        let feedback = AlignmentFeedback(defaults: defaults)
        XCTAssertFalse(feedback.usesClip)
        feedback.freddieMode = true
        if let url = Bundle.main.url(forResource: "FreddieAyOh", withExtension: "wav") {
            XCTAssertTrue(feedback.usesBundledClip)
            XCTAssertTrue(try LocalAlignmentClip.bundled(at: url).hasPreparedExcerpts)
            XCTAssertTrue(AlignmentFeedback(defaults: defaults).usesBundledClip)
        } else {
            XCTAssertFalse(feedback.usesClip)
        }
        XCTAssertNil(defaults.object(forKey: "alignmentClipPath"))
    }

    func testBundledAudioWorksOnFirstToggleAndReturnsToTicksWhenOff() {
        defer { defaults.removePersistentDomain(forName: suite) }
        let recording = TestClip()
        var ticks = 0
        let feedback = AlignmentFeedback(defaults: defaults, playSound: { ticks += 1 },
            playApproach: { _ in ticks += 1 }, performHaptic: {}, bundledClipURL: bundled,
            loadClip: { [bundled] url in
                XCTAssertEqual(url, bundled)
                return recording
            })
        XCTAssertFalse(feedback.freddieMode)
        XCTAssertFalse(feedback.usesClip)
        feedback.freddieMode = true
        XCTAssertTrue(feedback.usesBundledClip)
        XCTAssertNil(feedback.clipURL)
        XCTAssertNil(defaults.object(forKey: "alignmentClipPath"))
        for level in 0..<6 { feedback.approach(level) }
        feedback.confirmAlignment()
        XCTAssertEqual(recording.requests, [0, 1, 2, 3, 4, 5, nil])
        XCTAssertEqual(ticks, 0)

        feedback.freddieMode = false
        XCTAssertFalse(feedback.usesBundledClip)
        feedback.approach(1)
        feedback.confirmAlignment()
        XCTAssertEqual(ticks, 2)
        XCTAssertEqual(recording.requests.count, 7)
    }

    func testCustomClipWinsAcrossLaunchesAndForgetRestoresBundleImmediately() throws {
        defer { defaults.removePersistentDomain(forName: suite) }
        let custom = TestClip()
        let builtIn = TestClip()
        func makeFeedback() -> AlignmentFeedback {
            AlignmentFeedback(defaults: defaults, playSound: { XCTFail() }, playApproach: { _ in XCTFail() },
                performHaptic: {}, bundledClipURL: bundled, loadClip: { [source] url in
                    url == source ? custom : builtIn
                })
        }
        let feedback = makeFeedback()
        feedback.freddieMode = true
        try feedback.chooseClip(source)
        let restored = makeFeedback()
        XCTAssertEqual(restored.clipURL, source)
        XCTAssertFalse(restored.usesBundledClip)
        restored.confirmAlignment()
        XCTAssertEqual(custom.requests, [nil])
        restored.forgetClip()
        XCTAssertTrue(restored.usesBundledClip)
        XCTAssertNil(restored.clipURL)
        XCTAssertNil(defaults.object(forKey: "alignmentClipPath"))
        restored.confirmAlignment()
        XCTAssertEqual(builtIn.requests, [nil])
        XCTAssertTrue(makeFeedback().usesBundledClip)
    }

    func testMissingCustomClipUsesBundleWithoutDiscardingSavedChoice() {
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(true, forKey: "alignmentFreddieMode")
        defaults.set(source.path, forKey: "alignmentClipPath")
        let builtIn = TestClip()
        let feedback = AlignmentFeedback(defaults: defaults, playSound: { XCTFail() },
            playApproach: { _ in XCTFail() }, performHaptic: {}, bundledClipURL: bundled,
            loadClip: { [bundled] url in
                guard url == bundled else { throw CocoaError(.fileNoSuchFile) }
                return builtIn
            })
        XCTAssertTrue(feedback.usesBundledClip)
        XCTAssertEqual(feedback.clipURL, source)
        XCTAssertEqual(defaults.string(forKey: "alignmentClipPath"), source.path)
        feedback.confirmAlignment()
        XCTAssertEqual(builtIn.requests, [nil])
    }

    func testUnreadableBundledClipFallsBackToRegularTicks() {
        defer { defaults.removePersistentDomain(forName: suite) }
        var ticks = 0
        let feedback = AlignmentFeedback(defaults: defaults, playSound: { ticks += 1 },
            playApproach: { _ in ticks += 1 }, performHaptic: {}, bundledClipURL: bundled,
            loadClip: { _ in throw CocoaError(.fileReadCorruptFile) })
        feedback.freddieMode = true
        XCTAssertFalse(feedback.usesBundledClip)
        XCTAssertFalse(feedback.usesClip)
        feedback.approach(2)
        feedback.confirmAlignment()
        XCTAssertEqual(ticks, 2)
    }

    func testModeFallsBackUntilChosenAndPersistsAnExplicitSelection() throws {
        defer { defaults.removePersistentDomain(forName: suite) }
        let recording = TestClip()
        var ticks = 0
        var taps = 0
        let feedback = AlignmentFeedback(defaults: defaults, playSound: { ticks += 1 },
            playApproach: { _ in ticks += 1 }, performHaptic: { taps += 1 },
            bundledClipURL: nil, loadClip: { _ in recording })
        XCTAssertFalse(feedback.freddieMode)
        feedback.freddieMode = true
        feedback.approach(1)
        feedback.confirmAlignment()
        XCTAssertEqual(ticks, 2)
        try feedback.chooseClip(source)
        XCTAssertTrue(feedback.usesClip)
        feedback.approach(3)
        feedback.confirmAlignment()
        XCTAssertEqual(recording.requests, [3, nil])
        XCTAssertEqual(ticks, 2)
        XCTAssertEqual(taps, 2)

        let restored = AlignmentFeedback(defaults: defaults, bundledClipURL: nil, loadClip: { _ in recording })
        XCTAssertTrue(restored.freddieMode)
        XCTAssertTrue(restored.usesClip)
        XCTAssertEqual(restored.clipURL, source)
        restored.forgetClip()
        XCTAssertFalse(restored.usesClip)
        XCTAssertNil(AlignmentFeedback(defaults: defaults, bundledClipURL: nil).clipURL)
    }

    func testMutedAndConfirmationOnlyModesAndPlaybackFailure() throws {
        defer { defaults.removePersistentDomain(forName: suite) }
        let recording = TestClip()
        var ticks = 0
        var taps = 0
        let feedback = AlignmentFeedback(defaults: defaults, playSound: { ticks += 1 },
            playApproach: { _ in ticks += 1 }, performHaptic: { taps += 1 },
            loadClip: { _ in recording })
        feedback.freddieMode = true
        try feedback.chooseClip(source)
        feedback.risingTicks = false
        feedback.approach(2)
        feedback.confirmAlignment()
        XCTAssertEqual(recording.requests, [nil])
        let stops = recording.stops
        feedback.soundEnabled = false
        XCTAssertGreaterThan(recording.stops, stops)
        feedback.approach(4)
        feedback.confirmAlignment()
        XCTAssertEqual(recording.requests, [nil])
        XCTAssertEqual(taps, 2)
        XCTAssertEqual(ticks, 0)
        recording.playable = false
        feedback.soundEnabled = true
        feedback.risingTicks = true
        feedback.approach(4)
        feedback.confirmAlignment()
        XCTAssertEqual(ticks, 2)
        feedback.freddieMode = false
        recording.playable = true
        feedback.approach(4)
        feedback.confirmAlignment()
        XCTAssertEqual(ticks, 4)
        XCTAssertEqual(recording.requests, [nil, 4, nil])
    }

    func testRealClipDecodesAndBadReplacementPreservesPreviousChoice() throws {
        defer { defaults.removePersistentDomain(forName: suite) }
        let audio = try XCTUnwrap(Bundle.main.url(forResource: "AlignmentTick", withExtension: "wav"))
        let feedback = AlignmentFeedback(defaults: defaults, bundledClipURL: nil)
        feedback.freddieMode = true
        try feedback.chooseClip(audio)
        XCTAssertThrowsError(try feedback.chooseClip(source))
        XCTAssertEqual(feedback.clipURL, audio)
        XCTAssertTrue(feedback.usesClip)
        defaults.set(source.path, forKey: "alignmentClipPath")
        let missing = AlignmentFeedback(defaults: defaults, bundledClipURL: nil)
        XCTAssertTrue(missing.freddieMode)
        XCTAssertFalse(missing.usesClip)
    }

    func testPreviewUsesTheSameRecordingBeforeOneConfirmation() async throws {
        defer { defaults.removePersistentDomain(forName: suite) }
        let finished = expectation(description: "One tap at the end")
        let recording = TestClip()
        let feedback = AlignmentFeedback(defaults: defaults, playSound: { XCTFail() },
            playApproach: { _ in XCTFail() }, performHaptic: { finished.fulfill() },
            loadClip: { _ in recording })
        feedback.freddieMode = true
        try feedback.chooseClip(source)
        feedback.preview()
        await fulfillment(of: [finished], timeout: 3)
        XCTAssertEqual(recording.requests, [0, 2, 4, 5, nil])
    }

    func testPreparedExcerptsMustFormACompletePlayableSet() throws {
        let audio = try XCTUnwrap(Bundle.main.url(forResource: "AlignmentTick", withExtension: "wav"))
        let cues = Array(repeating: audio, count: 6)
        XCTAssertTrue(try LocalAlignmentClip(url: audio, excerptURLs: cues).hasPreparedExcerpts)
        XCTAssertFalse(try LocalAlignmentClip(url: audio, excerptURLs: Array(cues.prefix(5))).hasPreparedExcerpts)
        let missing = Array(cues.dropLast()) + [source]
        XCTAssertFalse(try LocalAlignmentClip(url: audio, excerptURLs: missing).hasPreparedExcerpts)
    }

    func testExcerptsStayWithinTheRecordingAndGetLouder() {
        for length in [0.08, 1.7, 8.0] {
            var previous: Float = 0
            for level in 0...5 {
                let cue = LocalAlignmentClip.cue(level: level, duration: length)
                XCTAssertGreaterThanOrEqual(cue.start, 0)
                XCTAssertLessThanOrEqual(cue.start + cue.length, min(4, length) + 0.0001)
                XCTAssertLessThan(cue.length, 0.15)
                XCTAssertGreaterThan(cue.volume, previous)
                previous = cue.volume
            }
            let arrival = LocalAlignmentClip.cue(level: nil, duration: length)
            XCTAssertEqual(arrival.start, 0)
            XCTAssertEqual(arrival.length, min(4, length))
            XCTAssertGreaterThan(arrival.volume, previous)
        }
    }
}
