# mbangle

**[Download mbangle 1.0.4 Demo 3 for macOS](https://github.com/baynhamch/mbangle/releases/download/v1.0.4-demo.3/mbangle-Demo-1.0.4-3.dmg)** · [Demo notes](https://github.com/baynhamch/mbangle/releases/tag/v1.0.4-demo.3) · [Download stable 1.0.3](https://github.com/baynhamch/mbangle/releases/download/v1.0.3/mbangle-1.0.3.dmg)

Set a row of display MacBooks to the same lid angle by sight, sound, or touch.
Hold **Option** for a quick check, or tap **L** to adjust the lid with one hand in Live mode. Follow the arrow and the remaining degrees below the title. When you see **Let go · Checking…**, release the lid. If it stays aligned, **On target** appears briefly and the showcase returns automatically.

The demo adds Live mode, rising ticks, directional guidance and Auto Finish. It installs alongside the stable app and keeps its own settings and target.

## Try the demo

1. Open **mbangle-Demo-1.0.4-3.dmg** and drag **mbangle Demo** to **Applications**. If you have an earlier demo, quit it before replacing it. Your demo settings carry over.
2. Eject the disk image and open **mbangle Demo** from Applications. Choose **Try feedback** to hear the cues, then **Get Started**.
3. Press **L** and adjust the lid with one hand. Follow the arrows and release the lid when prompted. Press **Esc** to cancel at any time.

Requires macOS 14 or later on Apple silicon or Intel. Live readings require a [supported MacBook lid-angle sensor](docs/SENSOR_DESIGN.md#sensor-compatibility). You can try the example and feedback on other Macs.

![A partially red MacBook Air title with an up arrow and “Open lid 3.0°” beside a green title with a checkmark and “On target”.](docs/title-feedback.png)

*The title fills with red as the lid approaches its target and turns green when aligned. The arrows, degree readings and checkmark stay dark so you can follow them independently of color.*

## Accessibility

mbangle helps make MacBook display alignment more accessible for people who are blind, have low vision, or have difficulty distinguishing colors.

- **Audio feedback** — Quiet ticks rise in pitch as you approach. A louder, higher tick confirms a steady match.
- **Visual feedback** — An arrow, a distance in degrees and a checkmark make alignment readable without color.
- **Haptic feedback** — A gentle trackpad tap provides tactile confirmation on supported MacBooks.
- **VoiceOver support** — Hear which direction to move the lid and how far it needs to travel.

During an Apple Store display reset, team members can align displays independently using the feedback that works best for them.

### Aligning by sound or touch

1. Choose **Try feedback** on the welcome screen or in **mbangle → Settings** to learn the cues. Check the sound volume and rest a finger on a Force Touch trackpad to feel the tap.
2. With the showcase focused, tap **L** and move the lid in small steps. Let go between steps so the lid can settle. Listen for the louder confirmation tick or feel for the tap. If the lid springs back, follow the updated guidance.
3. Repeat on each supported MacBook using the same target. The default is **76°**.

Only the final tick and tap confirm alignment. Silence can also mean that feedback is off or a sensor reading is unavailable.
To check which way to move, choose **View → Show Alignment Controls** and use VoiceOver to read the status in the tray. It reports “Open lid” or “Close lid” and the remaining angle, “On target,” or the sensor status.

## Build from source

You’ll need macOS 14 or later and Xcode 26 or later to build the app.
Live alignment requires a MacBook with a supported lid-angle sensor.
On other Macs, you can still open the showcase. [Sensor compatibility](docs/SENSOR_DESIGN.md#sensor-compatibility)

Open `mbangle.xcodeproj` in Xcode, choose the **mbangle** scheme and **My Mac** destination, then click **Run**.
If Xcode asks for signing details, select your team under **Signing & Capabilities**.

## Align a row of MacBooks

On first launch, a short example shows how the title changes as the lid moves.
Click **Get Started** or press Return or Escape to continue. To watch again, choose **Help → Welcome to mbangle**.
The example runs without a sensor and leaves your target unchanged.

Fresh installs use a **76° target** and a **±0.5° tolerance**. Focus the showcase window on each MacBook and choose how to check the angle.

- **Live mode** — Tap **L**. The filled checkmark confirms the lid has stayed within tolerance for 0.8 seconds. Auto Finish watches for another 0.7 seconds before returning to the showcase. If the lid drifts out of range during either step, guidance resumes.
- **Quick check** — Hold **Option**. After 150 ms within tolerance, the checkmark allows another 0.5° of drift. Release **Option** to hide the title feedback.

**To match a different angle**, position the first lid where you want it.
Press **⌃⌥⇧L** to open the tray, let the lid settle, then choose **Set current angle**.
On the other MacBooks, use **↑ / ↓** in the tray to select that same target.
Each Mac saves its target in whole degrees and remembers it across launches.

| Control | Action |
| --- | --- |
| Hold **Option** | Show title feedback while the showcase is focused |
| **L** or **View → Start Live Alignment** | Start Live mode. Tap **L** again or click **Stop** to end it manually. |
| **View → Show Alignment Controls** | Open the alignment tray from the menu bar |
| **⌃⌥⇧L** | Open or close the alignment tray |
| **Option-click** the line at the bottom of the window | Open the tray |
| **C** or **Set current angle** | Save the current lid position as the target while the tray is open |
| **↑ / ↓** or **− / +** | Adjust the target by 1° in the tray |
| **Escape** | Dismiss the tray and feedback |

## Settings

Open **mbangle → Settings…** (**⌘,**). Under **Live alignment**, **Auto Finish** is on by default. Turn it off to keep Live mode open after the stability check. Press **L** or **Esc** to stop. Auto Finish waits while the alignment tray is open.

Alignment sound and the trackpad tap start enabled and can be changed independently. Turn off **Rising ticks** to hear only the final confirmation.
Choose **Try feedback** to preview them.
To feel the tap, rest a finger on a Force Touch trackpad.

To widen the demo's tolerance to **±1°**, quit **mbangle Demo**, run the following command, then reopen it.
The minimum is **±0.5°**.

```sh
defaults write com.nconanthiley.mbangle.demo toleranceDegrees -float 1.0
```

For the standard app or a default Xcode build, use `com.nconanthiley.mbangle` instead.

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
