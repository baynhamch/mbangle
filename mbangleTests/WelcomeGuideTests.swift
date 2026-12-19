// Nick Conant-Hiley
// Designed by Nick in Burlington

import XCTest
@testable import mbangle

@MainActor
final class WelcomeGuideTests: XCTestCase {
    func testWelcomePersistsOnlyAfterDismissal() {
        let suite = "WelcomeGuideTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        defaults.set(110.0, forKey: "targetAngle")
        let first = WelcomeGuide(defaults: defaults)
        XCTAssertTrue(first.isPresented)
        XCTAssertTrue(WelcomeGuide(defaults: defaults).isPresented, "Quitting before dismissal should not skip the guide.")

        first.isPresented = false
        let next = WelcomeGuide(defaults: defaults)
        XCTAssertFalse(next.isPresented)
        next.isPresented = true
        XCTAssertFalse(WelcomeGuide(defaults: defaults).isPresented, "Opening Help should not reset first use.")
        next.isPresented = false
        XCTAssertEqual(defaults.double(forKey: "targetAngle"), 110)
    }
}
