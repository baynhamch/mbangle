# App assets

## Confirmation tick

The [bundled tick](../mbangle/Resources/AlignmentTick.wav) is an original 80 ms synthesized sound, encoded as mono 16-bit PCM at 44.1 kHz.
Three damped tones, a smooth attack, and a tapered tail create the tick.
The app loads the sound once and plays it asynchronously at reduced volume.

Run the [tick generator](../tools/generate-confirmation-tick.swift) from the repository root.

```sh
swift tools/generate-confirmation-tick.swift
```

## App icon

The [icon catalog](../mbangle/Assets.xcassets/AppIcon.appiconset) contains an original silver lid and base profile with a green alignment arc on a graphite tile.
The profile’s 104° interior angle corresponds to the app’s displayed 76° default target.
AppKit paths and gradients render each of the ten macOS 1× and 2× icon slots from 16 pt through 512 pt (16–1024 pixels).
Smaller sizes use slightly heavier strokes to keep the mark legible.

Run the [icon generator](../tools/generate-app-icon.swift) from the repository root.

```sh
swift tools/generate-app-icon.swift
```

## MacBook Air photograph

The [bundled photograph](../mbangle/Assets.xcassets/MacBookAir.imageset/MacBookAir.jpg) is an unmodified 1808 × 1680 JPEG downloaded from Apple’s image CDN on November 21, 2026.
It shows a front-facing 15-inch MacBook Air in starlight with gold wallpaper and a white background.

| Source detail | Value |
| --- | --- |
| Apple asset | `mba15-starlight-select-202306` (2023 product photography) |
| SHA-256 | `e216776f1181ef2039034eac4e0e6194043ae807f7f8f0aabae17b0aa36b46f2` |
| Apple links | [Original photograph](https://store.storeimages.cdn-apple.com/4982/as-images.apple.com/is/mba15-starlight-select-202306?wid=1808&hei=1680&fmt=jpeg&qlt=95) · [MacBook Air product page](https://www.apple.com/macbook-air/) |

The laptop spans approximately x 388–1423 and y 527–1156 measured from the image’s top left.
The SwiftUI view crops at x 330, y 455, width 1145, height 773 to leave a small white margin.
Apple owns the product photograph.
The project’s source-code license excludes the photograph, the showcase reference image, and Apple’s product marks. [Third-party notices](../THIRD_PARTY_NOTICES.md)

## Showcase reference

The [showcase reference image](../mbangle/Assets.xcassets/ShowcaseReference.imageset/ShowcaseReference.jpg) records the visual design used for the layout.
The app renders its typography, cards, detail sheets, and controls as native SwiftUI views.

## Approach ticks

Approach0.wav through Approach5.wav reuse the unmodified PCM samples of AlignmentTick.wav with playback rates of 24,000, 26,500, 29,000, 32,000, 35,000 and 38,500 Hz. All six are lower and quieter than the 44,100 Hz confirmation.

## Optional demo audio

The downloadable 1.0.4 Demo 3 includes an excerpt of Freddie Mercury’s “Ay-Oh” from Live Aid. The app uses a 1.89-second confirmation and six 140 ms approach cues. These recordings are separate from the MIT-licensed source code.

For the demo archive, the packaging step supplies `FreddieAyOh.wav` and `FreddieApproach0.wav` through `FreddieApproach5.wav` in the build copy of `mbangle/Resources`. These files stay out of Git. A standard source build supports local clip selection and the original ticks without those files.
