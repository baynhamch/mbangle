# mbangle

**[Download mbangle 1.0.2 for macOS](https://github.com/baynhamch/mbangle/releases/download/v1.0.2/mbangle-1.0.2.dmg)** (.dmg)

Set a row of display MacBooks to the same lid angle by sight, sound, or touch.
Hold **Option** and slowly adjust the lid. The “MacBook Air 15″” title fills with red as you approach the target and turns green when you reach it.
Once the lid settles, a soft tick and a trackpad tap can confirm alignment. Release Option to return to the showcase.

![The MacBook Air title in three states: normal, partially filled in red as the lid approaches its target, and green when aligned.](docs/title-feedback.png)

*Title feedback rendered from the app with example readings.*

## Accessibility

mbangle helps make MacBook display alignment more accessible for people who are blind, have low vision, or have difficulty distinguishing colors.

- **Audio feedback** — A subtle tick confirms when the lid reaches its target angle.
- **Haptic feedback** — A gentle trackpad tap provides tactile confirmation on supported MacBooks.
- **VoiceOver support** — Hear which direction to move the lid and how far it needs to travel.

During an Apple Store display reset, team members can align displays independently using the feedback that works best for them.

### Aligning by sound or touch

1. Choose **Try feedback** on the welcome screen or in **mbangle → Settings** to learn the cues. Check the sound volume and rest a finger on a Force Touch trackpad to feel the tap.
2. With the showcase focused, hold **Option** and move the lid in small steps. Pause after each step so the reading can settle. Release Option when you hear the tick or feel the tap.
3. Repeat on each supported MacBook using the same target. The default is **76°**.

The tick and tap confirm alignment. Silence can also mean that feedback is off or a sensor reading is unavailable.
To check which way to move, choose **View → Show Alignment Controls** and use VoiceOver to read the status in the tray. It reports “Open lid” or “Close lid” and the remaining angle, “On target,” or the sensor status.

## Run

You’ll need macOS 14 or later and Xcode 26 or later to build the app.
Live alignment requires a MacBook with a supported lid-angle sensor.
On other Macs, you can still open the showcase. [Sensor compatibility](docs/SENSOR_DESIGN.md#sensor-compatibility)

Open `mbangle.xcodeproj` in Xcode, choose the **mbangle** scheme and **My Mac** destination, then click **Run**.
If Xcode asks for signing details, select your team under **Signing & Capabilities**.

## Align a row of MacBooks

On first launch, a short example shows how the title changes as the lid moves.
Click **Get Started** or press Return or Escape to continue. To watch again, choose **Help → Welcome to mbangle**.
The example runs without a sensor and leaves your target unchanged.

Fresh installs use a **76° target** and a **±0.5° tolerance**.
Focus the showcase window on each MacBook, hold **Option**, and move the lid until you hear the tick, feel the tap, or see the title turn green.

**To match a different angle**, position the first lid where you want it.
Press **⌃⌥⇧L** to open the tray, let the lid settle, then choose **Set current angle**.
On the other MacBooks, use **↑ / ↓** in the tray to select that same target.
Each Mac saves its target in whole degrees and remembers it across launches.

| Control | Action |
| --- | --- |
| Hold **Option** | Show title feedback while the showcase is focused |
| **View → Show Alignment Controls** | Open the alignment tray from the menu bar |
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

Both suites run without a lid-angle sensor. [Test results and hardware checks](docs/SENSOR_DESIGN.md#verification)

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
