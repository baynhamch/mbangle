// Nick Conant-Hiley
// Designed by Nick in Burlington

import XCTest
@testable import mbangle

@MainActor
final class mbangleTests: XCTestCase {
    private func withStore(
        _ body: (AlignmentStore, TestSensor, UserDefaults) throws -> Void
    ) rethrows {
        let suiteName = "mbangle.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let sensor = TestSensor()
        let store = AlignmentStore(defaults: defaults, sensor: sensor)
        defer { store.dismiss() }
        try body(store, sensor, defaults)
    }

    private func withClockedStore(
        _ body: (AlignmentStore, TestSensor, TestClock, UserDefaults) -> Void
    ) {
        let suiteName = "mbangle.freshness-tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let sensor = TestSensor()
        let clock = TestClock()
        let store = AlignmentStore(
            defaults: defaults, sensor: sensor, now: { clock.time },
            automaticallyMonitorFreshness: false
        )
        defer { store.dismiss() }
        body(store, sensor, clock, defaults)
    }

    func testReleaseMarginRequiresSteadyEntryAndHoldsFromBothDirections() {
        for side in [-1.0, 1.0] {
            withClockedStore { store, sensor, clock, defaults in
                var confirmations = 0
                var pitches: [Int] = []
                store.onAlignmentReached = { confirmations += 1 }
                store.onApproach = { pitches.append($0) }
                store.beginPeek()
                sensor.send(104 - side * 0.8)
                XCTAssertFalse(store.isOnTarget)
                sensor.send(104)
                clock.time += 0.12
                sensor.send(104 - side * 0.8)
                XCTAssertFalse(store.isOnTarget, "A brief pass must not widen the tolerance.")
                XCTAssertEqual(store.displayTolerance, 0.5)

                clock.time += 0.2
                sensor.send(104 - side * 0.5)
                clock.time += 0.16
                sensor.send(104 - side * 0.5)
                XCTAssertEqual(confirmations, 1)
                XCTAssertEqual(store.displayTolerance, 1)
                for drift in [0.8, 1.0, 0.0, -1.0, -0.7, 1.0] {
                    clock.time += 0.18
                    sensor.send(104 - side * drift)
                    XCTAssertTrue(store.isOnTarget)
                    XCTAssertEqual(store.correction, "On target")
                    XCTAssertEqual(store.correctionSymbol, "checkmark.circle.fill")
                    XCTAssertEqual(store.titleFillFraction, 1)
                    XCTAssertEqual(store.angle, 76 + side * drift)
                    XCTAssertFalse(store.shouldSlowDown)
                }
                XCTAssertTrue(pitches.isEmpty)
                XCTAssertEqual(confirmations, 1)
                XCTAssertEqual(store.tolerance, 0.5)
                XCTAssertNil(defaults.object(forKey: "toleranceDegrees"))
                sensor.send(104 - side * 1.01)
                XCTAssertFalse(store.isOnTarget)
                XCTAssertEqual(store.displayTolerance, 0.5)
                XCTAssertLessThan(store.titleFillFraction, 1)
                sensor.send(104 - side * 0.8)
                XCTAssertFalse(store.isOnTarget)
            }
        }
    }

    func testReleaseOnEitherReadingAndVisualReentryDuringCooldown() {
        for departure in [(102.9, 103.2), (103.2, 102.9)] {
            withClockedStore { store, sensor, clock, _ in
                var confirmations = 0
                store.onAlignmentReached = { confirmations += 1 }
                store.show()
                sensor.send(104)
                clock.time += 0.16
                sensor.send(104)
                XCTAssertEqual(store.displayTolerance, 1)
                clock.time += 0.04
                sensor.send(departure.0, rawAngle: departure.1)
                XCTAssertFalse(store.isOnTarget)
                XCTAssertEqual(store.displayTolerance, 0.5)
                clock.time += 0.04
                sensor.send(104)
                clock.time += 0.16
                sensor.send(104)
                sensor.send(103)
                XCTAssertTrue(store.isOnTarget)
                XCTAssertEqual(store.displayTolerance, 1)
                XCTAssertEqual(confirmations, 1)
            }
        }
    }

    func testHeldAlignmentResetsOnTargetChangeSessionEndAndSensorLoss() {
        withClockedStore { store, sensor, clock, _ in
            store.show()
            for reset in 0..<4 {
                sensor.send(104)
                clock.time += 0.2
                sensor.send(104)
                sensor.send(103)
                XCTAssertTrue(store.isOnTarget)
                switch reset {
                case 0:
                    store.adjustTarget(by: -1)
                    store.adjustTarget(by: 1)
                case 1:
                    store.dismiss()
                    store.show()
                case 2:
                    clock.time += 1.1
                    XCTAssertFalse(store.isOnTarget)
                default:
                    sensor.send(103, rawAngle: nil)
                }
                XCTAssertEqual(store.displayTolerance, 0.5)
                sensor.send(103)
                XCTAssertFalse(store.isOnTarget)
            }
        }
    }

    func testCustomToleranceKeepsItsOwnEntryAndReleaseBoundaries() {
        withStore { _, sensor, defaults in
            defaults.set(1.25, forKey: "toleranceDegrees")
            let clock = TestClock()
            let store = AlignmentStore(defaults: defaults, sensor: sensor, now: { clock.time },
                                       automaticallyMonitorFreshness: false)
            store.show()
            defer { store.dismiss() }
            sensor.send(102.5)
            XCTAssertFalse(store.isOnTarget)
            sensor.send(102.75)
            clock.time += 0.16
            sensor.send(102.75)
            sensor.send(102.25)
            XCTAssertEqual(store.displayTolerance, 1.75)
            XCTAssertTrue(store.isOnTarget)
            sensor.send(102.24)
            XCTAssertFalse(store.isOnTarget)
            XCTAssertEqual(defaults.double(forKey: "toleranceDegrees"), 1.25)
        }
    }

    func testImmediateMotionAfterRevealWarnsOnSecondSampleAndHoldsUntilSteady() {
        withClockedStore { store, sensor, clock, _ in
            store.beginPeek()
            sensor.send(98)
            clock.time += 1.0 / 30
            sensor.send(100)
            XCTAssertTrue(store.shouldSlowDown)
            clock.time += 1.0 / 30
            sensor.send(104)
            XCTAssertEqual(store.correction, "Hold steady")
            clock.time += 0.16
            sensor.send(104)
            XCTAssertEqual(store.correction, "On target")
        }
    }

    func testFastApproachWarnsEarlyAndReversesWithoutFalseConfirmation() {
        for side in [-1.0, 1.0] {
            withClockedStore { store, sensor, clock, _ in
                store.beginPeek()
                store.onAlignmentReached = { XCTFail("A pass must not confirm") }
                sensor.send(104 - side * 8)
                clock.time += 0.1
                sensor.send(104 - side * 4)
                XCTAssertTrue(store.shouldSlowDown)
                XCTAssertFalse(store.isOnTarget)
                XCTAssertEqual(store.tolerance, 0.5)
                clock.time += 0.1
                sensor.send(104)
                XCTAssertEqual(store.correction, "Hold steady")
                XCTAssertFalse(store.isOnTarget)
                clock.time += 0.04
                sensor.send(104 - side, rawAngle: 104 + side)
                XCTAssertEqual(store.correction, side > 0 ? "Close lid 1.0°" : "Open lid 1.0°")
                XCTAssertEqual(store.correctionSymbol, side > 0 ? "arrow.down" : "arrow.up")
            }
        }
    }

    func testSlowApproachTightensZoneAndConfirmsAfterSettling() {
        withClockedStore { store, sensor, clock, _ in
            var confirmations = 0
            store.onAlignmentReached = { confirmations += 1 }
            store.show()
            for distance in [5.0, 4, 3, 2, 1, 0] {
                clock.time += 0.18
                sensor.send(104 - distance)
                XCTAssertEqual(store.shouldSlowDown, distance == 2 || distance == 1)
            }
            XCTAssertEqual(confirmations, 0)
            clock.time += 0.16
            sensor.send(104)
            XCTAssertEqual(confirmations, 1)
            XCTAssertEqual(store.correctionSymbol, "checkmark.circle.fill")
        }
    }

    func testApproachTicksRiseAndIgnoreChatterRetreatAndRecalibration() {
        withClockedStore { store, sensor, clock, _ in
            var pitches: [Int] = []
            store.onApproach = { pitches.append($0) }
            store.beginPeek()
            for distance in [12.0, 10, 8, 6, 4, 2, 3, 2, 2, 1, 0] {
                clock.time += 0.2
                sensor.send(104 + distance)
            }
            XCTAssertEqual(pitches, [0, 1, 2, 3, 4, 5])
            clock.time += 0.2
            sensor.send(110)
            store.adjustTarget(by: -2)
            sensor.send(110)
            clock.time += 0.2
            sensor.latestSampleTime = clock.time - 0.18
            sensor.send(109)
            store.dismiss()
            sensor.send(108)
            XCTAssertEqual(pitches.count, 6)
        }
    }

    func testReadFailureImmediatelyClearsGreenFeedbackAndBlocksCalibration() {
        withClockedStore { store, sensor, _, defaults in
            store.show()
            store.beginPeek()
            sensor.send(104)
            XCTAssertTrue(store.isOnTarget)
            XCTAssertEqual(store.titleFillFraction, 1)
            sensor.fail()
            XCTAssertNil(store.angle)
            XCTAssertFalse(store.hasReading)
            XCTAssertFalse(store.isOnTarget)
            XCTAssertEqual(store.titleFillFraction, 0)
            XCTAssertEqual(store.correction, "Sensor unavailable")
            store.setCurrentAsTarget()
            XCTAssertNil(defaults.object(forKey: "targetAngle"))
        }
    }

    func testAlignmentHapticFiresOnceAcrossOverlappingFeedbackAndStopsWhenHidden() {
        withClockedStore { store, sensor, clock, _ in
            var pulses = 0
            store.onAlignmentReached = { pulses += 1 }
            store.beginPeek()
            sensor.send(104)
            XCTAssertEqual(pulses, 0)
            clock.time += 0.2
            sensor.send(104)
            XCTAssertEqual(pulses, 1)
            store.show()
            store.endPeek()
            clock.time += 0.2
            sensor.send(104)
            XCTAssertEqual(pulses, 1, "Opening the tray during a peek must not duplicate the tap.")
            store.hide()
            clock.time += 1
            sensor.send(104)
            XCTAssertEqual(pulses, 1, "Hidden feedback must ignore sensor callbacks.")
            store.beginPeek()
            sensor.send(104)
            clock.time += 0.2
            sensor.send(104)
            XCTAssertEqual(pulses, 2, "A new deliberate peek can confirm an already aligned lid.")
        }
    }

    func testAlignmentHapticRequiresRawAgreementAndNewStabilityAfterFailure() {
        withClockedStore { store, sensor, clock, _ in
            var pulses = 0
            store.onAlignmentReached = { pulses += 1 }
            store.beginPeek()
            sensor.send(104, rawAngle: 100)
            clock.time += 0.2
            sensor.send(104, rawAngle: 100)
            XCTAssertFalse(store.isOnTarget)
            XCTAssertEqual(pulses, 0, "Smoothing alone must not confirm physical alignment.")
            sensor.send(104)
            clock.time += 0.1
            sensor.fail()
            clock.time += 0.2
            sensor.isAvailable = true
            sensor.send(104)
            XCTAssertEqual(pulses, 0)
            clock.time += 0.2
            sensor.send(104)
            XCTAssertEqual(pulses, 1)
        }
    }

    func testAlignmentHapticDoesNotAccumulateStabilityAcrossStaleOrMissingRawData() {
        withClockedStore { store, sensor, clock, _ in
            var pulses = 0
            store.onAlignmentReached = { pulses += 1 }
            store.show()
            sensor.send(104)
            clock.time += 1.1 // The watchdog has not run; the callback must detect the gap.
            sensor.send(104)
            XCTAssertEqual(pulses, 0)
            clock.time += 0.1
            sensor.send(104, rawAngle: nil)
            clock.time += 0.1
            sensor.send(104)
            XCTAssertEqual(pulses, 0)
            clock.time += 0.2
            sensor.send(104)
            XCTAssertEqual(pulses, 1)
        }
    }

    func testChangingTargetRestartsHapticStabilityWithoutPulsingOnTheEdit() {
        withClockedStore { store, sensor, clock, _ in
            var pulses = 0
            store.onAlignmentReached = { pulses += 1 }
            store.show()
            sensor.send(104)
            clock.time += 0.1
            store.adjustTarget(by: -1)
            XCTAssertEqual(pulses, 0)
            sensor.send(105)
            clock.time += 0.1
            sensor.send(105)
            XCTAssertEqual(pulses, 0)
            clock.time += 0.1
            sensor.send(105)
            XCTAssertEqual(pulses, 1)
        }
    }

    func testQueuedReadingsCannotDeliverBackToBackHapticRequests() {
        withClockedStore { store, sensor, clock, _ in
            var pulses = 0
            store.onAlignmentReached = { pulses += 1 }
            store.beginPeek()
            // These readings are all fresh, but reach the main thread together.
            for (sampledAt, raw) in [(99.01, 104.0), (99.17, 104.0),
                                     (99.2, 106.0), (99.3, 104.0), (99.93, 104.0)] {
                sensor.latestSampleTime = sampledAt
                sensor.send(raw)
            }
            XCTAssertEqual(clock.time, 100)
            XCTAssertEqual(pulses, 1, "Acquisition times alone must not allow two simultaneous requests.")
            store.endPeek()
            clock.time += 1.1
            store.beginPeek()
            sensor.latestSampleTime = clock.time
            sensor.send(104)
            clock.time += 0.2
            sensor.latestSampleTime = clock.time
            sensor.send(104)
            XCTAssertEqual(pulses, 2)
        }
    }

    func testSilenceExpiresTheReadingAndClearsPublishedAngle() {
        withClockedStore { store, sensor, clock, _ in
            store.beginPeek()
            sensor.send(104)
            clock.time += 0.99
            store.refreshReadingValidity()
            XCTAssertTrue(store.isOnTarget)
            clock.time += 0.02
            // Computed feedback is already invalid even before the timer fires.
            XCTAssertFalse(store.hasReading)
            XCTAssertFalse(store.isOnTarget)
            XCTAssertEqual(store.titleFillFraction, 0)
            store.refreshReadingValidity()
            XCTAssertNil(store.angle)
            XCTAssertFalse(store.isSensorAvailable)
        }
    }

    func testCalibrationCannotSaveAnExpiredReadingBeforeWatchdogFires() {
        withClockedStore { store, sensor, clock, defaults in
            store.show()
            sensor.send(130)
            clock.time += AlignmentStore.readingLifetime
            store.setCurrentAsTarget()
            XCTAssertEqual(store.target, 76)
            XCTAssertNil(defaults.object(forKey: "targetAngle"))
            XCTAssertNil(store.angle)
        }
    }

    func testRecoveredSensorRestoresFeedbackWithoutReopeningTray() {
        withClockedStore { store, sensor, clock, _ in
            store.show()
            store.beginPeek()
            sensor.send(104)
            sensor.fail()
            clock.time += 3
            sensor.isAvailable = true
            sensor.send(104)
            XCTAssertTrue(store.isExpanded)
            XCTAssertTrue(store.isSensorAvailable)
            XCTAssertTrue(store.isOnTarget)
            XCTAssertEqual(store.titleFillFraction, 1)
            XCTAssertEqual(sensor.starts, 1)
        }
    }

    func testEachValidReadingRefreshesTheFreshnessDeadline() {
        withClockedStore { store, sensor, clock, _ in
            store.beginPeek()
            sensor.send(104)
            clock.time += 0.8
            sensor.send(104)
            clock.time += 0.8
            store.refreshReadingValidity()
            XCTAssertTrue(store.isOnTarget)
            clock.time += 0.3
            store.refreshReadingValidity()
            XCTAssertFalse(store.isOnTarget)
        }
    }

    func testDelayedDeliveryKeepsTheOriginalFreshnessDeadline() {
        withClockedStore { store, sensor, clock, defaults in
            store.show()
            sensor.latestSampleTime = clock.time - 0.75
            sensor.send(104)
            XCTAssertTrue(store.isOnTarget)
            clock.time += 0.26
            store.setCurrentAsTarget()
            XCTAssertFalse(store.hasReading)
            XCTAssertNil(defaults.object(forKey: "targetAngle"))

            for invalidTime in [clock.time - 2, clock.time + 1, .nan, .infinity] {
                sensor.latestSampleTime = invalidTime
                sensor.send(104)
                XCTAssertFalse(store.hasReading)
            }
            sensor.latestSampleTime = clock.time
            sensor.send(104)
            XCTAssertTrue(store.isOnTarget)
        }
    }

    func testStoredZeroIsAValidTargetAcrossLaunches() {
        withStore { store, sensor, defaults in
            store.show()
            sensor.send(0)
            store.setCurrentAsTarget()
            let restored = AlignmentStore(defaults: defaults, sensor: TestSensor())
            XCTAssertEqual(restored.target, 180)
            XCTAssertEqual(defaults.double(forKey: "targetAngle"), 0)
            XCTAssertNotNil(defaults.object(forKey: "targetAngle"))
        }
    }

    func testTargetAdjustmentsClampAndPersist() {
        withStore { store, _, defaults in
            XCTAssertEqual(store.target, 76)
            store.adjustTarget(by: 200)
            XCTAssertEqual(store.target, 180)
            store.adjustTarget(by: -200)
            XCTAssertEqual(store.target, 0)
            store.adjustTarget(by: 1)
            XCTAssertEqual(defaults.double(forKey: "targetAngle"), 179)
            let restored = AlignmentStore(defaults: defaults, sensor: TestSensor())
            XCTAssertEqual(restored.target, 1)
        }
    }

    func testMissingPreferencesUseDefaultsWithoutWritingCalibrationOrTolerance() {
        withStore { store, _, defaults in
            XCTAssertEqual(store.target, 76)
            XCTAssertEqual(store.tolerance, 0.5)
            XCTAssertNil(defaults.object(forKey: "targetAngle"))
            XCTAssertNil(defaults.object(forKey: "toleranceDegrees"))
        }
    }

    func testFractionalTargetsMigrateOnceInRawSpaceIncludingTiesAndBounds() {
        withStore { _, _, defaults in
            let cases: [(saved: Double, raw: Double)] = [
                (103.65, 104), (104.35, 104), (104.5, 105), (104, 104), (130, 130),
                (0.5, 1), (179.5, 180), (0, 0), (180, 180), (-10, 0), (200, 180)
            ]
            for value in cases {
                defaults.set(value.saved, forKey: "targetAngle")
                let migrated = AlignmentStore(defaults: defaults, sensor: TestSensor())
                XCTAssertEqual(migrated.target, 180 - value.raw)
                XCTAssertEqual(defaults.double(forKey: "targetAngle"), value.raw)
                if (0...180).contains(value.saved) {
                    XCTAssertLessThanOrEqual(abs(value.raw - value.saved), 0.5)
                }
                let relaunched = AlignmentStore(defaults: defaults, sensor: TestSensor())
                XCTAssertEqual(relaunched.target, migrated.target)
                XCTAssertEqual(defaults.double(forKey: "targetAngle"), value.raw)
            }
        }
    }

    func testInvalidSavedTargetsAreRepairedToTheDefaultRawCalibration() {
        withStore { _, _, defaults in
            let invalidValues: [Any] = [Double.nan, Double.infinity, "invalid"]
            for invalid in invalidValues {
                defaults.set(invalid, forKey: "targetAngle")
                let restored = AlignmentStore(defaults: defaults, sensor: TestSensor())
                XCTAssertEqual(restored.target, 76)
                XCTAssertEqual(defaults.double(forKey: "targetAngle"), 104)
            }
        }
    }

    func testFractionalAdjustmentsCannotStoreFractionalTargetsAndTiesUseRawSpace() {
        withStore { _, _, defaults in
            defaults.set(104, forKey: "targetAngle")
            let store = AlignmentStore(defaults: defaults, sensor: TestSensor())
            store.adjustTarget(by: 0.1)
            XCTAssertEqual(store.target, 76)
            XCTAssertEqual(defaults.double(forKey: "targetAngle"), 104)
            // Displayed 75.5 corresponds to raw 104.5, which rounds up to 105.
            store.adjustTarget(by: -0.5)
            XCTAssertEqual(store.target, 75)
            XCTAssertEqual(defaults.double(forKey: "targetAngle"), 105)
            store.adjustTarget(by: 0.6)
            XCTAssertEqual(store.target, 76)
            XCTAssertEqual(defaults.double(forKey: "targetAngle"), 104)
        }
    }

    func testExisting104DegreeCalibrationDisplays76WithCorrectDirections() {
        withStore { _, sensor, defaults in
            defaults.set(104, forKey: "targetAngle")
            let store = AlignmentStore(defaults: defaults, sensor: sensor)
            XCTAssertEqual(store.target, 76)
            store.show()
            sensor.send(104)
            XCTAssertEqual(store.angle, 76)
            XCTAssertTrue(store.isOnTarget)
            XCTAssertEqual(store.correction, "On target")
            sensor.send(103)
            XCTAssertEqual(store.angle, 77)
            XCTAssertEqual(store.correction, "Open lid 1.0°")
            sensor.send(105)
            XCTAssertEqual(store.angle, 75)
            XCTAssertEqual(store.correction, "Close lid 1.0°")
        }
    }

    func testCalibrationStoresRawAngleAndRestoresComplementaryDisplay() {
        withStore { store, sensor, defaults in
            store.show()
            // The former default remains a valid saved calibration after the default changes.
            sensor.send(130)
            store.setCurrentAsTarget()
            XCTAssertEqual(store.target, 50)
            XCTAssertEqual(defaults.double(forKey: "targetAngle"), 130)
            let restored = AlignmentStore(defaults: defaults, sensor: TestSensor())
            XCTAssertEqual(restored.target, 50)
        }
    }

    func testSensorRunsOnlyWhileTrayIsExpandedAndOldReadingsAreCleared() {
        withStore { store, sensor, _ in
            XCTAssertFalse(store.isExpanded)
            XCTAssertEqual(sensor.starts, 0)
            store.show()
            store.show()
            XCTAssertEqual(sensor.starts, 1)
            sensor.send(127)
            XCTAssertEqual(store.angle, 53)
            store.hide()
            store.hide()
            XCTAssertEqual(sensor.stops, 1)
            XCTAssertNil(store.angle)
            sensor.send(128)
            XCTAssertNil(store.angle)
            store.show()
            XCTAssertNil(store.angle)
            XCTAssertEqual(sensor.starts, 2)
        }
    }

    func testToleranceBoundaryAndDirection() {
        withStore { store, sensor, _ in
            store.show()
            sensor.send(103.5)
            XCTAssertTrue(store.isOnTarget)
            XCTAssertEqual(store.correction, "On target")
            sensor.send(103.4)
            XCTAssertFalse(store.isOnTarget)
            XCTAssertEqual(store.correction, "Open lid 0.6°")
            sensor.send(104.6)
            XCTAssertEqual(store.correction, "Close lid 0.6°")
        }
    }

    func testUnavailableSensorDoesNotInventOrSaveAnAngle() {
        withStore { store, sensor, defaults in
            sensor.isAvailable = false
            store.show()
            XCTAssertFalse(store.hasReading)
            XCTAssertFalse(store.isOnTarget)
            XCTAssertEqual(store.correction, "Sensor unavailable")
            store.setCurrentAsTarget()
            XCTAssertEqual(store.target, 76)
            XCTAssertNil(defaults.object(forKey: "targetAngle"))
        }
    }

    func testSubminimumAndInvalidTolerancesAreRepairedAndPersisted() {
        withStore { _, _, defaults in
            let invalidValues: [Any] = [0.3, 0.2, 0, -1, Double.nan, Double.infinity, "invalid"]
            for invalid in invalidValues {
                defaults.set(invalid, forKey: "toleranceDegrees")
                let repaired = AlignmentStore(defaults: defaults, sensor: TestSensor())
                XCTAssertEqual(repaired.tolerance, 0.5)
                XCTAssertEqual(defaults.double(forKey: "toleranceDegrees"), 0.5)
            }
            for valid in [0.5, 1.25] {
                defaults.set(valid, forKey: "toleranceDegrees")
                let restored = AlignmentStore(defaults: defaults, sensor: TestSensor())
                XCTAssertEqual(restored.tolerance, valid)
                XCTAssertEqual(defaults.double(forKey: "toleranceDegrees"), valid)
            }
        }
    }

    func testCalibrationRequiresAValidRawSampleEvenWhenDisplayIsFresh() {
        withStore { store, sensor, defaults in
            store.show()
            let invalidSamples: [Double?] = [nil, Double.nan, Double.infinity, -1, 181]
            for invalid in invalidSamples {
                sensor.send(130, rawAngle: invalid)
                XCTAssertTrue(store.hasReading)
                store.setCurrentAsTarget()
                XCTAssertEqual(store.target, 76)
                XCTAssertNil(defaults.object(forKey: "targetAngle"))
            }
        }
    }

    func testInvalidReadingsAndAdjustmentDoNotCorruptCalibration() {
        withStore { store, sensor, _ in
            store.show()
            sensor.send(.nan)
            sensor.send(65535)
            XCTAssertNil(store.angle)
            store.adjustTarget(by: .infinity)
            XCTAssertEqual(store.target, 76)
        }
    }

    func testLiveModeKeepsUpdatingThroughOptionPressAndRelease() {
        withClockedStore { store, sensor, clock, _ in
            var confirmations = 0
            store.onAlignmentReached = { confirmations += 1 }
            store.toggleLive()
            XCTAssertTrue(store.isLive)
            XCTAssertTrue(store.isPeeking)
            XCTAssertFalse(store.isExpanded)
            sensor.send(104)
            store.beginPeek()
            store.endPeek()
            XCTAssertTrue(store.isLive)
            XCTAssertEqual(sensor.starts, 1)
            XCTAssertEqual(sensor.stops, 0)
            clock.time += 0.16
            sensor.send(104)
            XCTAssertEqual(confirmations, 0, "Live waits beyond the quick check.")
            sensor.repeatReading(104, count: 6, clock: clock)
            XCTAssertEqual(confirmations, 1)
            sensor.send(108)
            XCTAssertEqual(store.angle, 72)
            XCTAssertGreaterThan(store.titleFillFraction, 0)
            store.toggleLive()
            XCTAssertFalse(store.isPeeking)
            XCTAssertNil(store.angle)
            XCTAssertEqual(sensor.stops, 1)
        }
    }

    func testLiveModeSharesTrayAndSurvivesSensorRecoveryUntilDismissed() {
        withStore { store, sensor, _ in
            store.show()
            store.toggleLive()
            store.hide()
            XCTAssertTrue(store.isLive)
            XCTAssertEqual(sensor.starts, 1)
            sensor.fail()
            XCTAssertFalse(store.hasReading)
            XCTAssertTrue(store.isLive)
            sensor.isAvailable = true
            sensor.send(104)
            XCTAssertFalse(store.isOnTarget)
            XCTAssertEqual(store.correction, "Let go · Checking…")
            store.show()
            store.toggleLive()
            XCTAssertTrue(store.isExpanded)
            XCTAssertFalse(store.isLive)
            XCTAssertTrue(store.isOnTarget)
            XCTAssertEqual(sensor.stops, 0)
            store.toggleLive()
            store.dismiss()
            XCTAssertFalse(store.isPeeking)
            XCTAssertFalse(store.isExpanded)
            XCTAssertEqual(sensor.stops, 1)
        }
    }

    func testLiveChecksThenFinishesOnANewReadingAndStopsPolling() {
        withClockedStore { store, sensor, clock, defaults in
            var confirmations = 0
            store.onAlignmentReached = { confirmations += 1 }
            XCTAssertTrue(store.autoFinishEnabled)
            XCTAssertNil(defaults.object(forKey: "alignmentAutoFinishEnabled"))
            store.toggleLive()
            sensor.send(104)
            XCTAssertEqual(store.verificationProgress, 0)
            XCTAssertEqual(store.correctionSymbol, "checkmark.circle")
            sensor.repeatReading(104, count: 6, clock: clock) // 0.75 s
            XCTAssertFalse(store.isOnTarget)
            XCTAssertEqual(store.verificationProgress ?? 0, 0.75 / 0.8, accuracy: 0.001)
            XCTAssertEqual(confirmations, 0)
            clock.time += 0.051
            sensor.send(104)
            XCTAssertEqual(store.correction, "On target")
            XCTAssertEqual(store.correctionSymbol, "checkmark.circle.fill")
            XCTAssertNil(store.verificationProgress)
            XCTAssertEqual(store.displayTolerance, 0.5)
            XCTAssertEqual(confirmations, 1)
            sensor.repeatReading(104, count: 5, clock: clock) // 0.625 s
            XCTAssertTrue(store.isLive)
            clock.time += 0.076
            sensor.send(104)
            XCTAssertFalse(store.isPeeking)
            XCTAssertEqual(sensor.stops, 1)
            XCTAssertNil(store.angle)
            XCTAssertEqual(confirmations, 1)
            store.toggleLive()
            sensor.send(104)
            XCTAssertEqual(store.verificationProgress, 0)
            XCTAssertEqual(sensor.starts, 2)
        }
    }

    func testQueuedSampleTakenBeforeFinishCannotHideALaterRebound() {
        withClockedStore { store, sensor, clock, _ in
            store.toggleLive()
            sensor.send(104)
            sensor.repeatReading(104, count: 12, clock: clock)
            XCTAssertTrue(store.isOnTarget)
            sensor.latestSampleTime = clock.time + 0.025 // 0.65 s after confirmation
            clock.time += 0.125 // arrives 0.75 s after confirmation
            sensor.send(104)
            XCTAssertTrue(store.isLive)
            sensor.latestSampleTime = clock.time
            sensor.send(103)
            XCTAssertEqual(store.correction, "Open lid 1.0°")
        }
    }

    func testLiveReboundDuringCheckOrAfterConfirmationRestartsGuidance() {
        for steps in [6, 11] { // 0.75 s into the check, or 0.5 s after confirmation
            for side in [-1.0, 1.0] {
                withClockedStore { store, sensor, clock, _ in
                    var confirmations = 0
                    store.onAlignmentReached = { confirmations += 1 }
                    store.toggleLive()
                    sensor.send(104)
                    sensor.repeatReading(104, count: steps, clock: clock)
                    let earlier = steps == 6 ? 0 : 1
                    XCTAssertEqual(confirmations, earlier)
                    // Smoothing still shows 76°, but the lid has bounced a full degree.
                    clock.time += 0.03
                    sensor.send(104, rawAngle: 104 + side)
                    XCTAssertFalse(store.isOnTarget)
                    XCTAssertNil(store.verificationProgress)
                    XCTAssertEqual(store.correction, side > 0 ? "Close lid 1.0°" : "Open lid 1.0°")
                    for fraction in [0.6, 0.75, 0.9] {
                        clock.time += 0.03
                        sensor.send(104 + side * fraction, rawAngle: 104 + side)
                        XCTAssertEqual(store.angle, 76 - side)
                    }
                    // The raw value returns first. Wait for the smoothed value too.
                    clock.time += 0.05
                    sensor.send(104 + side, rawAngle: 104)
                    XCTAssertEqual(store.correction, "Hold steady")
                    XCTAssertNil(store.verificationProgress)
                    sensor.repeatReading(104, count: 7, clock: clock)
                    XCTAssertTrue(store.isLive)
                    XCTAssertFalse(store.isOnTarget)
                    XCTAssertEqual(confirmations, earlier)
                    sensor.repeatReading(104, count: 1, clock: clock)
                    XCTAssertTrue(store.isOnTarget)
                    XCTAssertEqual(confirmations, earlier + 1)
                    sensor.repeatReading(104, count: 6, clock: clock)
                    XCTAssertFalse(store.isLive)
                }
            }
        }
    }

    func testManualLivePersistsAndKeepsVerifyingWithoutAutoClosing() {
        withClockedStore { store, sensor, clock, defaults in
            store.autoFinishEnabled = false
            XCTAssertFalse(AlignmentStore(defaults: defaults, sensor: TestSensor()).autoFinishEnabled)
            store.toggleLive()
            sensor.send(104)
            XCTAssertFalse(store.isOnTarget)
            sensor.repeatReading(104, count: 40, clock: clock)
            XCTAssertTrue(store.isOnTarget)
            XCTAssertTrue(store.isLive)
            sensor.send(103)
            XCTAssertFalse(store.isOnTarget)
            XCTAssertEqual(store.correction, "Open lid 1.0°")
            store.autoFinishEnabled = true
            XCTAssertTrue(AlignmentStore(defaults: defaults, sensor: TestSensor()).autoFinishEnabled)
            sensor.repeatReading(104, count: 15, clock: clock)
            XCTAssertFalse(store.isLive)
        }
    }

    func testLiveDoesNotFinishOnStaleFailedOrInterruptedSamples() {
        for interruption in 0..<6 {
            withClockedStore { store, sensor, clock, _ in
                store.toggleLive()
                sensor.send(104)
                sensor.repeatReading(104, count: 12, clock: clock)
                XCTAssertTrue(store.isOnTarget)
                switch interruption {
                case 0:
                    clock.time += 0.25
                case 1:
                    sensor.fail()
                    sensor.isAvailable = true
                case 2:
                    sensor.send(104, rawAngle: nil)
                case 3:
                    clock.time += 0.4
                    sensor.latestSampleTime = clock.time - 0.3
                    sensor.send(104)
                    XCTAssertFalse(store.hasReading)
                    sensor.latestSampleTime = nil
                case 4:
                    store.adjustTarget(by: 1)
                    store.adjustTarget(by: -1)
                default:
                    store.dismiss()
                    store.toggleLive()
                }
                sensor.repeatReading(104, count: 6, clock: clock)
                XCTAssertFalse(store.isOnTarget)
                XCTAssertTrue(store.isLive)
                sensor.repeatReading(104, count: 8, clock: clock)
                XCTAssertFalse(store.isLive)
            }
        }
    }

    func testTrayAndLiveShareSensorWithoutBorrowingQuickCheckOrClosingTray() {
        withClockedStore { store, sensor, clock, _ in
            var confirmations = 0
            store.onAlignmentReached = { confirmations += 1 }
            store.show()
            sensor.send(104)
            sensor.repeatReading(104, count: 2, clock: clock)
            XCTAssertEqual(confirmations, 1)
            store.toggleLive()
            sensor.repeatReading(104, count: 6, clock: clock)
            XCTAssertFalse(store.isOnTarget)
            sensor.repeatReading(104, count: 14, clock: clock)
            XCTAssertTrue(store.isExpanded)
            XCTAssertTrue(store.isOnTarget)
            XCTAssertTrue(store.isLive)
            XCTAssertEqual(confirmations, 1)
            store.hide()
            sensor.repeatReading(104, count: 6, clock: clock)
            XCTAssertTrue(store.isLive)
            sensor.repeatReading(104, count: 1, clock: clock)
            XCTAssertFalse(store.isLive)
            XCTAssertEqual(sensor.starts, 1)
            XCTAssertEqual(sensor.stops, 1)
        }
    }

    func testPeekPollsWithoutOpeningTrayAndReleaseClearsFeedback() {
        withStore { store, sensor, defaults in
            store.beginPeek()
            store.beginPeek()
            XCTAssertTrue(store.isPeeking)
            XCTAssertFalse(store.isExpanded)
            XCTAssertEqual(sensor.starts, 1)
            sensor.send(128)
            XCTAssertEqual(store.angle, 52)
            XCTAssertGreaterThan(store.titleFillFraction, 0)
            store.setCurrentAsTarget()
            XCTAssertNil(defaults.object(forKey: "targetAngle"))
            store.endPeek()
            store.endPeek()
            XCTAssertFalse(store.isPeeking)
            XCTAssertEqual(sensor.stops, 1)
            XCTAssertNil(store.angle)
            XCTAssertEqual(store.titleFillFraction, 0)
            sensor.send(130)
            XCTAssertNil(store.angle)
        }
    }

    func testOpeningTrayDuringPeekKeepsSensorRunningAfterKeyRelease() {
        withStore { store, sensor, _ in
            store.beginPeek()
            sensor.send(129)
            store.show()
            XCTAssertEqual(sensor.starts, 1)
            XCTAssertEqual(store.angle, 51)
            store.endPeek()
            XCTAssertTrue(store.isExpanded)
            XCTAssertEqual(sensor.stops, 0)
            XCTAssertEqual(store.angle, 51)
            XCTAssertEqual(store.titleFillFraction, 0)
            store.hide()
            XCTAssertEqual(sensor.stops, 1)
            XCTAssertNil(store.angle)
        }
    }

    func testClosingTrayDuringPeekKeepsTitleFeedbackLive() {
        withStore { store, sensor, _ in
            store.show()
            sensor.send(129)
            store.beginPeek()
            XCTAssertEqual(sensor.starts, 1)
            store.hide()
            XCTAssertTrue(store.isPeeking)
            XCTAssertEqual(sensor.stops, 0)
            XCTAssertEqual(store.angle, 51)
            sensor.send(104)
            XCTAssertTrue(store.isOnTarget)
            XCTAssertEqual(store.titleFillFraction, 1)
            store.endPeek()
            XCTAssertEqual(sensor.stops, 1)
            XCTAssertNil(store.angle)
        }
    }

    func testDismissStopsBothPresentationsOnce() {
        withStore { store, sensor, _ in
            store.show()
            store.beginPeek()
            sensor.send(130)
            store.dismiss()
            store.dismiss()
            XCTAssertFalse(store.isExpanded)
            XCTAssertFalse(store.isPeeking)
            XCTAssertNil(store.angle)
            XCTAssertEqual(store.titleFillFraction, 0)
            XCTAssertEqual(sensor.starts, 1)
            XCTAssertEqual(sensor.stops, 1)
        }
    }

    func testTitleFillApproachesTargetSymmetricallyAndFillsWithinTolerance() {
        withStore { store, sensor, _ in
            store.beginPeek()
            XCTAssertEqual(store.titleFillFraction, 0)
            sensor.send(94)
            let distantFill = store.titleFillFraction
            sensor.send(98.5)
            XCTAssertEqual(store.titleFillFraction, 0.5, accuracy: 0.0001)
            XCTAssertGreaterThan(store.titleFillFraction, distantFill)
            sensor.send(109.5)
            XCTAssertEqual(store.titleFillFraction, 0.5, accuracy: 0.0001)
            sensor.send(103.5)
            XCTAssertTrue(store.isOnTarget)
            XCTAssertEqual(store.titleFillFraction, 1)
            sensor.send(104.5)
            XCTAssertTrue(store.isOnTarget)
            XCTAssertEqual(store.titleFillFraction, 1)
            sensor.send(180)
            XCTAssertEqual(store.titleFillFraction, 0.08)
        }
    }

    func testTitleFeedbackIsAbsentForUnavailableOrInvalidReadings() {
        withStore { store, sensor, _ in
            sensor.isAvailable = false
            store.beginPeek()
            sensor.send(130)
            XCTAssertEqual(store.titleFillFraction, 0)
            XCTAssertNil(store.angle)
            store.endPeek()
            sensor.isAvailable = true
            store.beginPeek()
            sensor.send(104)
            XCTAssertEqual(store.titleFillFraction, 1)
            sensor.send(.nan)
            XCTAssertEqual(store.titleFillFraction, 0)
            XCTAssertNil(store.angle)
            sensor.send(65535)
            XCTAssertEqual(store.titleFillFraction, 0)
        }
    }
}

@MainActor
private final class TestClock {
    var time: TimeInterval = 100
}

@MainActor
private final class TestSensor: AlignmentSensor {
    var onAngle: ((Double?) -> Void)?
    var isAvailable = true
    private(set) var latestRawAngle: Double?
    var latestSampleTime: TimeInterval?
    private(set) var starts = 0
    private(set) var stops = 0

    func start() {
        starts += 1
        latestRawAngle = nil
    }
    func stop() {
        stops += 1
        latestRawAngle = nil
    }
    func send(_ reading: Double) { send(reading, rawAngle: reading) }
    func repeatReading(_ reading: Double, count: Int, clock: TestClock) {
        for _ in 0..<count {
            clock.time += 0.125
            send(reading)
        }
    }
    func send(_ reading: Double, rawAngle: Double?) {
        latestRawAngle = rawAngle
        onAngle?(reading)
    }
    func fail() {
        isAvailable = false
        latestRawAngle = nil
        onAngle?(nil)
    }
}
