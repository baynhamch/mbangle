// Nick Conant-Hiley
// Designed by Nick in Burlington

import XCTest

@MainActor
final class mbangleUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testFirstLaunchWelcomeCanBeDismissedWithoutASensor() {
        let app = launch(sensor: "unavailable", showWelcome: true)
        defer { app.terminate() }
        let start = app.buttons["welcome-start"]
        XCTAssertTrue(app.staticTexts["Welcome to mbangle"].waitForExistence(timeout: 5))
        assertWelcomeTarget("76°", in: app)
        assertLabel("Hold Option or tap L for Live mode. Listen for rising ticks. Stop at the checkmark or tap. In Live mode, let go when prompted. Auto Finish returns to the showcase.",
                    in: element("welcome-instructions", in: app))

        let sheet = app.sheets.firstMatch
        let welcome = XCTAttachment(screenshot: (sheet.exists ? sheet : app.windows.firstMatch).screenshot())
        welcome.name = "Welcome to mbangle"
        welcome.lifetime = .keepAlways
        add(welcome)

        let preview = app.buttons["welcome-feedback"]
        XCTAssertTrue(preview.isEnabled)
        preview.click() // Fixtures use silent feedback without any hardware.
        XCTAssertTrue(start.exists)
        if app.buttons["welcome-replay"].exists { app.buttons["welcome-replay"].click() }
        app.typeKey("l", modifierFlags: [.control, .option, .shift])
        XCTAssertFalse(element("alignment-tray", in: app).exists)
        start.click()
        assertGone(start)
        XCTAssertTrue(element("alignment-title", in: app).waitForExistence(timeout: 5))
        app.menuBars.menuBarItems["View"].click()
        let controls = app.menuItems["Show Alignment Controls"]
        XCTAssertTrue(controls.isEnabled)
        // Exercise the keyboard path through the menu without the Option modifier.
        app.typeKey(.downArrow, modifierFlags: [])
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(element("alignment-tray", in: app).waitForExistence(timeout: 5))
        assertText("Sensor unavailable", in: element("alignment-status", in: app))
    }

    func testWelcomeRespectsDisabledSoundAndTap() {
        let app = launch(sensor: "unavailable")
        defer { app.terminate() }
        openSettings(in: app)
        element("feedback-sound-toggle", in: app).click()
        element("feedback-haptics-toggle", in: app).click()
        app.typeKey("w", modifierFlags: [.command])
        assertGone(element("feedback-sound-toggle", in: app))
        focusShowcase(in: app)

        app.menuBars.menuBarItems["Help"].click()
        app.menuItems["Welcome to mbangle"].click()
        XCTAssertTrue(app.buttons["welcome-start"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["welcome-feedback"].exists)
        assertLabel("Hold Option or tap L for Live mode. Stop when you see the checkmark. In Live mode, let go when prompted. Auto Finish returns to the showcase.",
                    in: element("welcome-instructions", in: app))
    }

    func testWelcomeKeyboardDismissalAndHelpShowTheCurrentTarget() {
        let app = launch(sensor: "raw104", showWelcome: true)
        defer { app.terminate() }
        let start = app.buttons["welcome-start"]
        app.typeKey(.return, modifierFlags: [])
        assertGone(start)

        openTray(in: app)
        app.typeKey(.upArrow, modifierFlags: [])
        assertText("77°", in: element("target-angle", in: app))
        app.typeKey(.escape, modifierFlags: [])
        assertGone(element("alignment-tray", in: app))

        app.menuBars.menuBarItems["Help"].click()
        app.menuItems["Welcome to mbangle"].click()
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        assertWelcomeTarget("77°", in: app)
        app.typeKey(.escape, modifierFlags: [])
        assertGone(start)
        openTray(in: app)
        assertText("77°", in: element("target-angle", in: app))
    }

    func testUnavailableFixtureShowsDisabledCalibrationAndEscapeClosesTray() {
        let app = launch(sensor: "unavailable")
        defer { app.terminate() }
        openTray(in: app)

        assertText("—", in: element("live-angle", in: app))
        assertText("Sensor unavailable", in: element("alignment-status", in: app))
        XCTAssertFalse(app.buttons["set-current-angle"].isEnabled)
        assertText("76°", in: element("target-angle", in: app))

        app.typeKey(.escape, modifierFlags: [])
        assertGone(element("alignment-tray", in: app))
    }

    func testRaw104FixtureCalibratesTo76AndAdjustsByWholeDegrees() {
        let app = launch(sensor: "raw104")
        defer { app.terminate() }
        openTray(in: app)
        assertText("76.0°", in: element("live-angle", in: app))
        assertText("76°", in: element("target-angle", in: app))
        XCTAssertTrue(app.buttons["set-current-angle"].isEnabled)

        let target = element("target-angle", in: app)
        app.buttons["Increase target angle"].click()
        assertText("77°", in: target)
        app.buttons["set-current-angle"].click()
        assertText("76°", in: target)
        assertText("On target", in: element("alignment-status", in: app))

        app.buttons["Increase target angle"].click()
        assertText("77°", in: target)
        app.buttons["Decrease target angle"].click()
        assertText("76°", in: target)
        app.typeKey(.upArrow, modifierFlags: [])
        assertText("77°", in: target)
        app.typeKey(.downArrow, modifierFlags: [])
        assertText("76°", in: target)
        app.typeKey(.upArrow, modifierFlags: [.shift])
        assertText("77°", in: target)
        app.typeKey(.downArrow, modifierFlags: [.shift])
        assertText("76°", in: target)
        app.buttons["alignment-done"].click()
        assertGone(element("alignment-tray", in: app))
    }

    func testLiveKeyTogglesAndEscapeOrStopRestoresTheShowcase() {
        let app = launch(sensor: "raw104")
        defer { app.terminate() }
        let stop = app.buttons["alignment-live-stop"]
        let title = element("alignment-title", in: app)
        // Users can scroll past the heading on a short display.
        title.scroll(byDeltaX: 0, deltaY: -650)
        app.typeKey("l", modifierFlags: [])
        XCTAssertTrue(stop.waitForExistence(timeout: 4))
        XCTAssertTrue(title.isHittable)
        assertLabel("MacBook Air 15-inch, Let go · Checking…", in: title)
        XCTAssertTrue(stop.isHittable)
        let image = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        image.name = "Live alignment"
        image.lifetime = .keepAlways
        add(image)
        app.typeKey("l", modifierFlags: [])
        assertGone(stop)
        assertLabel("MacBook Air 15-inch", in: title)
        app.typeKey("l", modifierFlags: [])
        XCTAssertTrue(stop.waitForExistence(timeout: 4))
        app.typeKey(.escape, modifierFlags: [])
        assertGone(stop)
        app.typeKey("l", modifierFlags: [])
        XCTAssertTrue(stop.waitForExistence(timeout: 4))
        stop.click()
        assertGone(stop)
        assertLabel("MacBook Air 15-inch", in: title)
    }

    func testAutoFinishRestoresShowcaseAndCanBeDisabledInSettings() {
        let app = launch(sensor: "steady104")
        defer { app.terminate() }
        let stop = app.buttons["alignment-live-stop"]
        let title = element("alignment-title", in: app)
        app.typeKey("l", modifierFlags: [])
        XCTAssertTrue(stop.waitForExistence(timeout: 4))
        assertGone(stop)
        assertLabel("MacBook Air 15-inch", in: title)

        openSettings(in: app)
        let autoFinish = element("alignment-auto-finish-toggle", in: app)
        assertToggle(autoFinish, isOn: true)
        let settings = app.windows.containing(.button, identifier: "feedback-preview").firstMatch
        let image = XCTAttachment(screenshot: settings.screenshot())
        image.name = "Auto Finish settings"
        image.lifetime = .keepAlways
        add(image)
        autoFinish.click()
        assertToggle(autoFinish, isOn: false)
        app.typeKey("w", modifierFlags: [.command])
        assertGone(autoFinish)
        focusShowcase(in: app)

        app.typeKey("l", modifierFlags: [])
        assertLabel("MacBook Air 15-inch, On target", in: title)
        XCTAssertFalse(stop.waitForNonExistence(timeout: 2), "Manual Live mode must stay active after confirmation.")
        app.typeKey("l", modifierFlags: [])
        assertGone(stop)
        assertLabel("MacBook Air 15-inch", in: title)
    }

    func testOptionHoldShowsFeedbackAndReleaseRestoresNormalTitle() {
        let app = launch(sensor: "raw104")
        defer { app.terminate() }
        // Empty preferences must already align with raw 104°; no calibration runs first.
        XCTAssertFalse(element("alignment-tray", in: app).exists)
        let title = element("alignment-title", in: app)
        assertLabel("MacBook Air 15-inch", in: title)

        XCUIElement.perform(withKeyModifiers: [.option]) {
            // An actual modified UI action exercises flagsChanged and the focused window.
            title.click()
            assertLabel("MacBook Air 15-inch, On target", in: title)
            XCTAssertTrue(app.buttons["alignment-reveal"].waitForExistence(timeout: 5))
            XCTAssertFalse(element("alignment-tray", in: app).exists)
        }

        assertLabel("MacBook Air 15-inch", in: title)
        assertGone(app.buttons["alignment-reveal"])
    }

    func testFixtureTargetAdjustmentDoesNotPersistBetweenLaunches() {
        let app = launch(sensor: "raw104")
        openTray(in: app)
        assertText("76°", in: element("target-angle", in: app))
        app.buttons["Increase target angle"].click()
        assertText("77°", in: element("target-angle", in: app))
        app.terminate()

        app.launch()
        defer { app.terminate() }
        focusShowcase(in: app)
        openTray(in: app)
        assertText("76°", in: element("target-angle", in: app))
        assertText("76.0°", in: element("live-angle", in: app))
    }

    func testFreddieModeIsHiddenUntilStrongScrollAndKeepsItsSelection() {
        let app = launch(sensor: "unavailable")
        defer { app.terminate() }
        openSettings(in: app)
        let freddie = element("feedback-freddie-toggle", in: app)
        let choose = app.buttons["feedback-freddie-choose"]
        let settings = element("feedback-sound-toggle", in: app)
        XCTAssertFalse(freddie.exists)
        settings.scroll(byDeltaX: 0, deltaY: -450)
        assertToggle(freddie, isOn: false)
        XCTAssertFalse(choose.exists)
        freddie.click()
        assertToggle(freddie, isOn: true)
        XCTAssertTrue(choose.waitForExistence(timeout: 5))
        XCTAssertTrue(choose.isHittable)
        assertText("Ay-Oh · Built-in", in: element("feedback-freddie-status", in: app))
        XCTAssertTrue(app.buttons["freddie-preview"].isEnabled)
        let image = XCTAttachment(screenshot: app.windows.containing(.button, identifier: "freddie-done").firstMatch.screenshot())
        image.name = "Extra sound controls"
        image.lifetime = .keepAlways
        add(image)
        app.buttons["freddie-preview"].click()
        app.buttons["freddie-done"].click()
        assertGone(freddie)
        assertToggle(element("feedback-rising-toggle", in: app), isOn: true)
        settings.click()
        app.typeKey("f", modifierFlags: [.shift, .command])
        assertToggle(freddie, isOn: true)
        XCTAssertFalse(freddie.isEnabled)
        app.typeKey(.escape, modifierFlags: [])
        assertGone(freddie)
        assertToggle(settings, isOn: false)
        app.typeKey("f", modifierFlags: [.shift, .command])
        XCTAssertTrue(freddie.waitForExistence(timeout: 4))
        app.typeKey("w", modifierFlags: [.command])
        assertGone(freddie)
        focusShowcase(in: app)
        openSettings(in: app)
        XCTAssertFalse(freddie.exists)
    }

    func testFeedbackSettingsToggleIndependentlyAndFixturePreferencesStayIsolated() {
        let app = launch(sensor: "unavailable")
        defer { app.terminate() }
        openSettings(in: app)

        let sound = element("feedback-sound-toggle", in: app)
        let rising = element("feedback-rising-toggle", in: app)
        assertToggle(rising, isOn: true)
        rising.click()
        assertToggle(rising, isOn: false)
        rising.click()
        let haptics = element("feedback-haptics-toggle", in: app)
        let preview = app.buttons["feedback-preview"]
        assertToggle(sound, isOn: true)
        assertToggle(haptics, isOn: true)
        XCTAssertTrue(preview.isEnabled)
        let issues = element("feedback-contact-link", in: app)
        let email = element("feedback-email-link", in: app)
        XCTAssertTrue(issues.isHittable)
        XCTAssertTrue(email.isHittable)
        XCTAssertFalse(issues.frame.intersects(email.frame))

        sound.click()
        assertToggle(sound, isOn: false)
        XCTAssertFalse(rising.isEnabled)
        assertToggle(haptics, isOn: true)
        XCTAssertTrue(preview.isEnabled, "Trackpad-only feedback remains available.")
        haptics.click()
        assertToggle(haptics, isOn: false)
        assertEventually(NSPredicate(format: "enabled == false"), for: preview)

        sound.click()
        assertToggle(sound, isOn: true)
        assertToggle(haptics, isOn: false)
        assertEventually(NSPredicate(format: "enabled == true"), for: preview)
        preview.click() // Automation fixtures inject silent outputs for this action.
        sound.click()
        assertToggle(sound, isOn: false)
        assertEventually(NSPredicate(format: "enabled == false"), for: preview)

        // Closing settings must retain choices for the running app instance.
        app.typeKey("w", modifierFlags: [.command])
        assertGone(sound)
        focusShowcase(in: app)
        openSettings(in: app)
        assertToggle(sound, isOn: false)
        assertToggle(haptics, isOn: false)
        XCTAssertFalse(preview.isEnabled)

        // Fixture preferences are intentionally in-memory, never the user's defaults.
        app.terminate()
        app.launch()
        focusShowcase(in: app)
        openSettings(in: app)
        assertToggle(sound, isOn: true)
        assertToggle(haptics, isOn: true)
        XCTAssertTrue(preview.isEnabled)
    }

    private func launch(sensor: String, showWelcome: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--mbangle-ui-testing"]
        if showWelcome { app.launchArguments.append("--mbangle-show-welcome") }
        app.launchEnvironment["MBANGLE_UI_TEST_SENSOR"] = sensor
        app.launch()
        if showWelcome {
            app.activate()
            XCTAssertTrue(app.buttons["welcome-start"].waitForExistence(timeout: 5))
        } else {
            focusShowcase(in: app)
        }
        return app
    }

    private func assertWelcomeTarget(_ expected: String, in app: XCUIApplication) {
        let target = element("welcome-target", in: app)
        XCTAssertTrue(target.waitForExistence(timeout: 5))
        assertEventually(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", expected, expected),
                         for: target)
    }

    private func focusShowcase(in app: XCUIApplication) {
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 5))
        app.activate()
        let title = element("alignment-title", in: app)
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.click()
    }

    private func openTray(in app: XCUIApplication) {
        app.typeKey("l", modifierFlags: [.control, .option, .shift])
        XCTAssertTrue(element("alignment-tray", in: app).waitForExistence(timeout: 5))
    }

    private func openSettings(in app: XCUIApplication) {
        app.typeKey(",", modifierFlags: [.command])
        XCTAssertTrue(element("feedback-sound-toggle", in: app).waitForExistence(timeout: 5))
    }

    private func assertToggle(_ element: XCUIElement, isOn: Bool,
                              file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 5), file: file, line: line)
        let predicate = NSPredicate { object, _ in
            guard let toggle = object as? XCUIElement else { return false }
            if let number = toggle.value as? NSNumber { return number.boolValue == isOn }
            if let text = toggle.value as? String { return text == (isOn ? "1" : "0") }
            return false
        }
        assertEventually(predicate, for: element, file: file, line: line)
    }

    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func assertText(_ expected: String, in element: XCUIElement,
                            file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 5), file: file, line: line)
        let predicate = NSPredicate(format: "label == %@ OR value == %@", expected, expected)
        assertEventually(predicate, for: element, file: file, line: line)
    }

    private func assertLabel(_ expected: String, in element: XCUIElement,
                             file: StaticString = #filePath, line: UInt = #line) {
        assertEventually(NSPredicate(format: "label == %@", expected), for: element, file: file, line: line)
    }

    private func assertGone(_ element: XCUIElement,
                            file: StaticString = #filePath, line: UInt = #line) {
        assertEventually(NSPredicate(format: "exists == false"), for: element, file: file, line: line)
    }

    private func assertEventually(_ predicate: NSPredicate, for element: XCUIElement,
                                  file: StaticString = #filePath, line: UInt = #line) {
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 5), .completed,
                       "Expected UI state did not appear", file: file, line: line)
    }
}
