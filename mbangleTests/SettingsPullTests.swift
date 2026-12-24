import XCTest
@testable import mbangle

@MainActor
final class SettingsPullTests: XCTestCase {
    func testTrackpadPullProgressAndOneRevealPerBurst() {
        var pull = SettingsPull()
        XCTAssertFalse(pull.update(deltaY: -75, precise: true, atBottom: true, momentum: false, time: 1))
        XCTAssertEqual(pull.progress, 0.5)
        XCTAssertTrue(pull.update(deltaY: -75, precise: true, atBottom: true, momentum: false, time: 1.1))
        XCTAssertFalse(pull.update(deltaY: -200, precise: true, atBottom: true, momentum: false, time: 1.2))
        XCTAssertEqual(pull.progress, 1)
        XCTAssertTrue(pull.update(deltaY: -200, precise: true, atBottom: true, momentum: false, time: 2))
    }

    func testFiveWheelLinesInOneBurst() {
        var pull = SettingsPull()
        for i in 1...5 {
            XCTAssertEqual(pull.update(deltaY: -1, precise: false, atBottom: true, momentum: false,
                                       time: Double(i) * 0.1), i == 5)
        }
    }

    func testReversalScrollingToBottomAndMomentumBreakPartialPull() {
        for (delta, bottom, momentum) in [(4.0, true, false), (-300.0, false, false), (-300.0, true, true)] {
            var pull = SettingsPull()
            XCTAssertFalse(pull.update(deltaY: -130, precise: true, atBottom: true, momentum: false, time: 0))
            XCTAssertFalse(pull.update(deltaY: delta, precise: true, atBottom: bottom, momentum: momentum, time: 0.1))
            XCTAssertEqual(pull.progress, 0)
            XCTAssertFalse(pull.update(deltaY: -30, precise: true, atBottom: true, momentum: false, time: 0.2))
        }
    }

    func testSlowScrollingAndPausingDoNotAccumulate() {
        var pull = SettingsPull()
        for time in [0.0, 0.2, 0.4, 0.6, 0.8, 1.2] {
            XCTAssertFalse(pull.update(deltaY: -45, precise: true, atBottom: true, momentum: false, time: time))
        }
        XCTAssertEqual(pull.progress, 0.3, accuracy: 0.001)
    }
}
