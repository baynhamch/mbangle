# Alignment behavior

## Welcome

The welcome sheet appears once per macOS user, including on the first launch after updating from a version without the guide.
The example uses simulated motion and the same title rendering as the showcase. It never starts the sensor or automatically plays confirmation cues.
**Try feedback** previews the enabled sound and trackpad cues once. The instructions reflect the enabled cues, and the button is hidden if both are off.
With Reduce Motion enabled, the example shows the aligned state immediately.
Choose **Help → Welcome to mbangle** from the showcase to see the guide with the current target.

## Angles and calibration

The displayed angle is **180° minus the raw sensor angle**, so a raw reading of 104° displays as 76°.
Opening the lid increases the raw angle and decreases the displayed angle.
The tray shows “Open lid” or “Close lid” and the remaining difference when a reading is outside tolerance.

The live display smooths consecutive readings.
On the observed MacBook, its decimal place comes from averaging whole-degree samples.
Other supported sensor descriptors can express fractional degrees through unit conversion.

**Set current angle** rounds the latest fresh, unsmoothed sample to a whole raw degree and saves it.
The arrow keys and the tray’s − and + buttons adjust the displayed target by 1°.
Each Mac keeps its own target across launches.

## Title, sound, and trackpad feedback

While Option is held in the focused showcase, the title shows how close the smoothed angle is to the target.
Outside tolerance the red fill uses a 10° approach range with an 8% minimum.
Inside tolerance, including the boundary, the entire title turns green.

Sound and trackpad confirmation use the same event while the title feedback or tray is active.
Both the latest raw angle converted to display degrees and the smoothed angle must stay within tolerance for at least 150 ms.
After a confirmation, either reading must move more than 0.5° beyond the tolerance boundary to rearm the cue for the same target in the same session.
Changing the target or starting a new session restarts the stability check.
Requests remain at least 750 ms apart, even if several readings reach the interface together.

The 80 ms tick plays quietly through the current audio output and follows its volume and mute settings.
The tap uses the system alignment pattern and requires contact with a Force Touch trackpad.
macOS decides whether to deliver each request. [AppKit alignment pattern](https://developer.apple.com/documentation/appkit/nshapticfeedbackmanager/feedbackpattern/alignment) · [Trackpad contact requirement](https://developer.apple.com/documentation/appkit/nshapticfeedbackperformer/perform(_:performancetime:))
In Settings, **Try feedback** previews the enabled cues and is disabled when both are off.

## Settings keys

The app stores these preferences locally in the `com.nconanthiley.mbangle` UserDefaults domain.

| Key | Meaning | Default |
| --- | --- | --- |
| `hasSeenWelcome` | User dismissed the welcome sheet | false |
| `targetAngle` | Saved target in whole raw sensor degrees | 104° raw / 76° displayed |
| `toleranceDegrees` | Allowed difference on either side of the target | 0.5° |
| `alignmentSoundEnabled` | Play the confirmation tick | On |
| `alignmentHapticsEnabled` | Request the trackpad tap | On |

A previously saved target takes precedence over the default, including the older 130° raw / 50° displayed target.
On launch the app clamps finite targets to 0–180° and rounds to the nearest whole raw degree, with exact halves rounded up.
An in-range fractional target changes by at most 0.5°.
The app repairs invalid tolerances and values below 0.5° to the 0.5° minimum.
Tolerance sets how close a displayed reading must be to count as aligned.

## App sources

| Component | Files |
| --- | --- |
| Window, shortcuts, and lifecycle | [App entry point](../mbangle/mbangleApp.swift), [app delegate](../mbangle/AppDelegate.swift) |
| Product showcase, tray, and title | [Showcase view](../mbangle/ShowcaseView.swift), [alignment title](../mbangle/AlignmentTitleView.swift) |
| Calibration and sensor input | [Alignment state](../mbangle/AlignmentStore.swift), [native HID reader](../mbangle/NativeAngleSensor.swift) |
| Confirmation and preferences | [Timing rules](../mbangle/AlignmentHapticGate.swift), [sound and haptic output](../mbangle/AlignmentFeedback.swift), [Settings view](../mbangle/FeedbackSettingsView.swift) |

## Test coverage

The unit tests use injected sensors, source factories, clocks, and isolated preferences.
The UI tests launch the app with explicit Debug-only fixtures and in-memory settings.
Normal launches use real sensor discovery.

| Source | Coverage |
| --- | --- |
| [Alignment model tests](../mbangleTests/mbangleTests.swift) | Angle conversion, calibration, saved targets, migration, direction, title fill, reading freshness, and overlapping tray and Option use |
| [Confirmation timing tests](../mbangleTests/AlignmentHapticGateTests.swift) | Raw and smoothed agreement, stability, jitter, target changes, and cooldown |
| [Feedback tests](../mbangleTests/AlignmentFeedbackTests.swift) | Independent settings, output requests, preview behavior, and decoding the bundled tick |
| [Sensor tests](../mbangleTests/NativeAngleSensorTests.swift) | Delayed or failed reads, cancellation, retry timing, serialization, metadata conversion, and recovery |
| [Welcome tests](../mbangleTests/WelcomeGuideTests.swift) | First launch, dismissal, reopening, and calibration preservation |
| [UI tests](../mbangleUITests/mbangleUITests.swift) | Welcome and Help, default target, unavailable hardware, calibration, keyboard controls, accessible title feedback, Settings, and isolation across launches |
| [UI test fixtures](../mbangle/UITestConfiguration.swift) | Supplies unavailable or 104° raw input and silent feedback for Debug UI tests |

For hardware observations, polling, and verification status, see the [sensor design](SENSOR_DESIGN.md).
