# Live sensor design

The [reader](../mbangle/NativeAngleSensor.swift) uses macOS HID elements.
macOS parses the device’s report descriptor and supplies a typed value for the angle element.
The app requests a fresh value with `IOHIDDeviceGetValueWithOptions` and timestamps each attempt before the hardware call.

## Sensor compatibility

On November 21, 2026, direct inspection of a **Mac16,8 running macOS 27.2.1** identified the following profile.

| Property | Observed value |
| --- | --- |
| Product name | `las` |
| Collection | Sensor page `0x20`, Device Orientation `0x8A` |
| Angle element | Sensor page `0x20`, X-axis tilt `0x047F` |
| Element type | Input miscellaneous |
| Report identifier | 1 |
| Field size/count | 9 bits / 1 value |
| Logical and physical bounds | 0–360 |
| Unit and exponent | 0 / 0 |

The reader matches this full profile to distinguish the observed lid sensor from unrelated tilt devices.
It also recognizes the standardized hinge-angle field `0x05E1` when the device advertises hinge collection `0xE4` as its primary usage.
Hardware validation of the standard hinge-angle profile is pending.
Discovery requires a single matching angle element on a device the reader can open.
Otherwise the tray shows **Sensor unavailable**.

## Polling and freshness

Holding Option, tapping L for Live mode or opening the tray starts polling in the focused showcase.
All three share one sensor session. Releasing Option keeps polling active while Live mode or the tray is open.
Auto Finish stops polling when it ends Live mode. It waits while the tray is open.
Escape, switching away, opening a detail sheet, or putting the Mac to sleep ends the session.
The next reveal after waking starts a new session.

One serial worker handles discovery, device access, and cleanup off the UI thread.
It schedules the next read after the current one finishes.
If discovery fails, the worker retries at most once per second while feedback is active.
Stopping a session clears its displayed reading immediately and discards results from any read already in progress.

A valid raw sample is finite, falls within 0–180°, and is less than one second old when it reaches the interface. Sample age includes time spent waiting for hardware and delivery.
In Live mode, a sample age or gap between readings of 0.2 seconds or more interrupts the stability check. Both the raw and smoothed angles must remain within the saved tolerance for 0.8 seconds to confirm alignment and for another 0.7 seconds to finish automatically. A fresh reading is required to finish.
A failed or invalid read clears the angle and green feedback.
Recovery after a failed read starts smoothing from the new sample.
See [alignment behavior](BEHAVIOR.md) for raw-to-display conversion and confirmation timing.

## Verification

On December 23, 2026, the 1.0.4 demo passed 92 unit tests and 11 UI tests on macOS 27.2.1 with Xcode 27.3. The UI tests used simulated readings and silent feedback. A separate check on a stationary MacBook Pro set an isolated test target to the current lid position. The sensor returned 61 valid samples with no missed readings across calibration and Live mode. Live mode confirmed once, then stopped polling after 1.53 seconds. Rebound tests used simulated movement.

On November 21, 2026, a headless probe received 50 samples in two seconds from the stationary Mac16,8 and cleared its reading when stopped. [Hardware observation](https://github.com/baynhamch/mbangle/commit/e7387a3c60788666228efdc8f41ec18b6b5c42d4)

On December 8, 2026, all 62 unit tests and all five UI tests passed on macOS 27.2.1 with Xcode 27.2.
The UI tests used simulated sensor readings to check calibration, keyboard controls, Option-hold title feedback, and Settings.

During a manual test of the 1.0.1 preview on one MacBook, the title turned green when the lid angle was within the configured tolerance.
The confirmation tick played and the trackpad produced a haptic tap. All three cues recurred after the MacBook woke from sleep.

A phone’s level app provided a cross-check of the lid angle. The test report contains no paired readings from the MacBook and phone, so the difference in degrees is unknown.

## Sources

- Apple’s IOKit interfaces describe element metadata, discovery, and value retrieval. [HID element metadata](https://developer.apple.com/documentation/iokit/iohidelement_h) · [Copy matching elements](https://developer.apple.com/documentation/iokit/1588671-iohiddevicecopymatchingelements) · [Get an element value](https://developer.apple.com/documentation/iokit/1588657-iohiddevicegetvalue)
- The SDK header `IOKit/hid/IOHIDDevice.h` documents `IOHIDDeviceGetValueWithOptions` and its force-update option.
- The USB specifications define descriptor bounds, units, exponents, and hinge-angle usages. [USB HID 1.11](https://usb.org/sites/default/files/hid1_11.pdf) · [USB HUTRR92](https://usb.org/sites/default/files/hutrr92_-_hinge_angle_sensor.pdf)
- The earlier prototype used a different sensor implementation. [Historical attribution and licenses](../THIRD_PARTY_NOTICES.md)
