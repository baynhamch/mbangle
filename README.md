# mbangle

Set a row of display MacBooks to the same lid angle.
Hold **Option** while adjusting each lid, and the “MacBook Air 15″” title fills with red as you approach the target.
When the title turns green, the lid is in position.
Release Option and the showcase returns to normal.

![The MacBook Air title in three states: normal, partially filled in red as the lid approaches its target, and green when aligned.](docs/title-feedback.png)

*Title feedback rendered from the app with example readings.*

## Run

You’ll need macOS 14 or later and Xcode 26 or later to build the app.
Live alignment requires a MacBook with a supported lid-angle sensor.
On other Macs, you can still open the showcase. [Sensor compatibility](docs/SENSOR_DESIGN.md#sensor-compatibility)

Open `mbangle.xcodeproj` in Xcode, choose the **mbangle** scheme and **My Mac** destination, then click **Run**.
If Xcode asks for signing details, select your team under **Signing & Capabilities**.

## Align a row of MacBooks

Fresh installs use a **76° target** and a **±0.5° tolerance**.
Focus the showcase window on each MacBook, hold **Option**, and move the lid until the title turns green.

**To match a different angle**, position the first lid where you want it.
Press **⌃⌥⇧L** to open the tray, let the lid settle, then choose **Set current angle**.
On the other MacBooks, use **↑ / ↓** in the tray to select that same target.
Each Mac saves its target in whole degrees and remembers it across launches.

| Control | Action |
| --- | --- |
| Hold **Option** | Show title feedback while the showcase is focused |
| **⌃⌥⇧L** | Open or close the alignment tray |
| **Option-click** the line at the bottom of the window | Open the tray |
| **C** or **Set current angle** | Save the current lid position as the target while the tray is open |
| **↑ / ↓** or **− / +** | Adjust the target by 1° in the tray |
| **Escape** | Dismiss the tray and feedback |

## Settings

Open **mbangle → Settings…** (**⌘,**) to turn the confirmation sound and trackpad tap on or off independently.
Both start enabled.
Choose **Try feedback** to preview them.
To feel the tap, rest a finger on a Force Touch trackpad.

To widen the tolerance to **±1°**, quit the app, run the following command, then reopen it.
The minimum is **±0.5°**.

```sh
defaults write com.nconanthiley.mbangle toleranceDegrees -float 1.0
```

## Tests

Run the unit and UI tests from the repository root.

```sh
xcodebuild -project mbangle.xcodeproj -scheme mbangle -destination 'platform=macOS' test
```

Neither suite requires a lid-angle sensor.
On December 8, 2026, all 62 unit tests passed with Xcode 27.2.
The five UI tests compiled but could not run in the locked session.
Physical lid movement, sound and trackpad confirmation, and recovery after sleep still need hands-on checks. [Verification details](docs/SENSOR_DESIGN.md#verification)

## Project layout

| Path | What’s inside |
| --- | --- |
| [mbangle/](mbangle/) | Showcase, alignment controls, feedback, HID reader, and Debug fixtures in [UITestConfiguration.swift](mbangle/UITestConfiguration.swift) |
| [mbangleTests/](mbangleTests/) | Unit tests for alignment, feedback settings, confirmation timing, and sensor reads. [Test file map](docs/BEHAVIOR.md#test-coverage) |
| [mbangleUITests/](mbangleUITests/) | UI tests for the showcase, calibration controls, and Settings |
| [tools/](tools/) | Scripts to regenerate the [app icon](tools/generate-app-icon.swift) and [confirmation tick](tools/generate-confirmation-tick.swift) |
| [docs/](docs/) | [Behavior details](docs/BEHAVIOR.md), [sensor design](docs/SENSOR_DESIGN.md), and [asset sources](docs/ASSETS.md) |

## Notices

mbangle is an independent personal project with no Apple affiliation or endorsement.
Showcase prices and lease terms are examples.
Sensor readings and settings stay on the Mac.

The MIT license covers original mbangle code. [License](LICENSE) · [Asset sources](docs/ASSETS.md) · [Third-party notices](THIRD_PARTY_NOTICES.md)

[Report an issue on GitHub](https://github.com/baynhamch/mbangle/issues)
