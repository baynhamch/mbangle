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

The live display smooths consecutive readings. It uses the latest physical angle when smoothing would give the wrong direction or target status, or lag by more than 0.5° within 5° of the target.
In Live mode, it also shows the physical correction when smoothing would understate how far the lid bounced away from the target within that zone.
On the observed MacBook, its decimal place comes from averaging whole-degree samples.
Other supported sensor descriptors can express fractional degrees through unit conversion.

**Set current angle** rounds the latest fresh, unsmoothed sample to a whole raw degree and saves it.
The arrow keys and the tray’s − and + buttons adjust the displayed target by 1°.
Each Mac keeps its own target across launches.

## Title, sound, and trackpad feedback

Hold **Option** for a momentary check. Press **L** in the focused showcase or choose **View → Start Live Alignment** to adjust the lid with one hand. The Live control shows the angle and a Stop button. Press **L** again to end Live mode. An open tray keeps the sensor active. Escape dismisses both. Switching windows, opening a sheet or sleeping the Mac clears Live mode.

While Option is held or Live mode is on, the line below the title shows the same arrow, correction and checkmark as the tray. VoiceOver reads the correction with the title.
“Slow down” appears on approach within 2° to 5° of the target, based on a quarter second of motion at the recent speed. The warning has a 0.5° exit margin. This zone leaves the saved tolerance unchanged.
On a fast arrival, “Hold steady” replaces the checkmark for 150 ms. It also appears while the physical angle is in range and the smoothed reading is catching up.

Movement toward the target within 10° of the tolerance boundary triggers quiet ticks at six pitch levels. Each tick requires at least 0.8° of progress and 150 ms between requests. Pausing, moving away or opening the controls alone produces no approach sound.

Outside tolerance the red fill uses a 10° approach range with an 8% minimum. Both the raw reading converted to display degrees and the smoothed angle must stay within the saved tolerance for confirmation. At the default target of 76°, that range is 75.5° through 76.5° inclusive.

### Live mode and Auto Finish

When **Let go · Checking…** appears, release the lid so it can settle. The sensor measures the angle and cannot detect hand contact. After 0.8 seconds of continuous readings within tolerance, the filled checkmark and **On target** appear and the app requests the enabled sound and trackpad cues.

**Settings → Live alignment → Auto Finish** is on by default. It keeps the confirmation visible for another 0.7 seconds and then returns to the showcase. The app continues checking the same tolerance throughout. If either reading falls outside the range, guidance resumes and the full check starts over on reentry. For example, a bounce from 76° to 77° cancels Auto Finish at the default tolerance.

Auto Finish waits while the tray is open. Turning it off keeps the stability check and leaves Live mode active until you stop it.

### Option or tray without Live mode

The title turns green and the checkmark appears as soon as the angle is in tolerance and any hold prompt clears. Sound and trackpad confirmation require 150 ms within tolerance. The checkmark and the tray’s target band then allow another 0.5° of drift, even with sound and haptics disabled or on cooldown. The measured angle stays visible and the approach ticks stay quiet.

At the default target and tolerance, the checkmark then holds from 75° through 77° inclusive. If either reading leaves that range, the app returns to the tighter entry tolerance and rearms confirmation.

### Feedback in both modes

Changing the target or starting a new session restarts the stability check. Confirmation requests remain at least 750 ms apart, even if several readings reach the interface together.

The 80 ms tick plays quietly through the current audio output and follows its volume and mute settings.
The tap uses the system alignment pattern and requires contact with a Force Touch trackpad.
macOS decides whether to deliver each request. [AppKit alignment pattern](https://developer.apple.com/documentation/appkit/nshapticfeedbackmanager/feedbackpattern/alignment) · [Trackpad contact requirement](https://developer.apple.com/documentation/appkit/nshapticfeedbackperformer/perform(_:performancetime:))
In Settings, **Try feedback** previews the enabled cues and is disabled when both are off.

## Freddie Mode

In Settings, scroll firmly past the bottom to reveal the extra sound controls. Keyboard users can press **⇧⌘F** and VoiceOver users can choose the extra sound controls action on **Try feedback**. Done, Escape or closing Settings hides the panel without changing the chosen sound. The panel uses Liquid Glass on macOS 26 or later, material on earlier versions and an opaque background with Reduce Transparency enabled.

The downloadable 1.0.4 Demo 3 includes Freddie Mercury’s “Ay-Oh” from Live Aid and six short approach cues. Turn on **Alignment sound**, enable **Freddie Mode** and press **Try feedback**. The panel shows **Ay-Oh · Built-in**. No file selection or internet connection is needed. The mode starts off. Switching it off restores the regular ticks.

**Choose Clip…** overrides the built-in sound. The app remembers the path, and **Use Built-in** clears that selection without deleting the file. A missing custom file falls back to the built-in sound and retains the path for the next launch. If neither recording is available, the app uses ticks.

For custom clips, each approach step plays up to 140 ms from progressively later in the first four seconds. The excerpts get louder as the lid approaches the target. Confirmation plays up to four seconds from the beginning. The **Approach sounds** switch controls the short cues independently of confirmation. The master sound switch and the independent trackpad tap still apply.

The optional `alignmentClipExcerpts` preference maps a custom recording’s path to six ordered local file paths, each up to 150 ms. If any excerpt is missing or invalid, the app uses slices of the selected clip. The built-in sound resolves its files inside the app each time it loads.

## Settings keys

The standard app stores preferences locally in the `com.nconanthiley.mbangle` UserDefaults domain. The downloadable demo uses `com.nconanthiley.mbangle.demo`, keeping its settings, calibration and selected clip separate.

| Key | Meaning | Default |
| --- | --- | --- |
| `hasSeenWelcome` | User dismissed the welcome sheet | false |
| `targetAngle` | Saved target in whole raw sensor degrees | 104° raw / 76° displayed |
| `toleranceDegrees` | Allowed difference on either side of the target | 0.5° |
| `alignmentAutoFinishEnabled` | Return to the showcase after a stable Live alignment | On |
| `alignmentSoundEnabled` | Enable all alignment audio | On |
| `alignmentRisingTicks` | Include rising approach ticks when audio is enabled | On |
| `alignmentFreddieMode` | Use a local clip in place of ticks | Off |
| `alignmentClipPath` | Local path chosen in Settings | None |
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
| [Clip tests](../mbangleTests/AlignmentClipTests.swift) | Local clip selection, excerpt timing and fallback to ticks |
| [Settings gesture tests](../mbangleTests/SettingsPullTests.swift) | Scroll distance, timing, momentum and direction changes |
| [Sensor tests](../mbangleTests/NativeAngleSensorTests.swift) | Delayed or failed reads, cancellation, retry timing, serialization, metadata conversion, and recovery |
| [Welcome tests](../mbangleTests/WelcomeGuideTests.swift) | First launch, dismissal, reopening, and calibration preservation |
| [UI tests](../mbangleUITests/mbangleUITests.swift) | Welcome and Help, default target, unavailable hardware, calibration, keyboard controls, accessible title feedback, Auto Finish on and off, Settings, and isolation across launches |
| [UI test fixtures](../mbangle/UITestConfiguration.swift) | Unavailable sensor, single or continuous 104° raw readings, and silent feedback for Debug UI tests |

For hardware observations, polling, and verification status, see the [sensor design](SENSOR_DESIGN.md).
