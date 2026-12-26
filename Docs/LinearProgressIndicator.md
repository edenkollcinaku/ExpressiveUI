# Linear progress indicators

Two of them: the flat one, and the wavy one Expressive added.

![Both indicators at 0, 35, 70 and 100 percent, light and dark](Images/linear-progress-overview.png)

```swift
ExpressiveLinearProgressIndicator(progress: 0.4)
ExpressiveLinearWavyProgressIndicator(progress: 0.4)
```

Leave the progress out and either one runs indeterminate:

```swift
ExpressiveLinearProgressIndicator()
ExpressiveLinearWavyProgressIndicator()
```

Either takes the width it is offered. `.fixedSize()` gives it Material's own 240, and `.frame(width:)`
any other.

A progress outside 0...1 is held to it, and one that is not a number, such as nothing downloaded of
a file of no size, counts as 0.

## Animating the progress

The indicator draws the progress it is given, and animates like anything else in SwiftUI. These are
the animations Compose publishes for it:

```swift
ExpressiveLinearProgressIndicator(progress: progress)
    .animation(ExpressiveProgressDefaults.animation, value: progress)

ExpressiveLinearWavyProgressIndicator(progress: progress)
    .animation(ExpressiveProgressDefaults.wavyAnimation, value: progress)
```

The first is a spring with damping 1 and stiffness 50. The second is half a second at an even pace,
so that the wave is not stretched as the bar grows.

## Three parts, not two

A Material progress bar is not one bar drawn over another. It is the filled part, a 4pt gap, and the
track, plus a dot at the far end that stays where it is. The gap and the dot are what make it read
as Material, and both are tokens: `TrackActiveSpace` and `StopSize`, each 4.

The gap opens with the progress. At zero there is nothing to keep a distance from, so the track is
whole. On the wavy indicator the dot shrinks out of the way as the wave reaches it.

| Token | Value | Parameter |
| --- | --- | --- |
| `Height` / `ActiveThickness` | 4 | `strokeWidth` |
| `TrackThickness` | 4 | `trackStrokeWidth`, wavy only |
| `TrackActiveSpace` | 4 | `gapSize` |
| `StopSize` | 4 | `stopSize` |
| `ActiveShape` | round | `lineCap` |

The gap is what is left to look at between the two round caps, whatever their width.

## The wave

| Token | Value | Parameter |
| --- | --- | --- |
| `WaveHeight` | 10 | `height` |
| `ActiveWaveAmplitude` | 3 | from the height |
| `ActiveWaveWavelength` | 40 | `wavelength` |
| `IndeterminateActiveWaveWavelength` | 20 | `wavelength` |

The amplitude is whatever fits: the wave fills the height with its stroke included, which with the
defaults is 3pt up and 3pt down. For a thicker stroke, give it more height:

```swift
ExpressiveLinearWavyProgressIndicator(
    progress: 0.5, height: 14, strokeWidth: 8, trackStrokeWidth: 8
)
```

The wave travels at one wavelength per second unless `waveSpeed` says otherwise, so it reads as
motion *along* the bar rather than a shape wobbling in place. A speed of 0 holds it still. The phase
belongs to the track and not to a bar, so an indeterminate bar sliding along moves through the wave
instead of carrying its own.

Only the filled part waves. The track stays straight.

### The wave flattens at both ends

`WavyProgressIndicatorDefaults.indicatorAmplitude` is 0 up to 10% and from 95%, and 1 in between, so
the indicator settles as it arrives rather than stopping in the middle of a crest. Pass `amplitude`
for another rule:

```swift
ExpressiveLinearWavyProgressIndicator(progress: progress) { $0 < 1 ? 0.5 : 0 }
```

Crossing either line eases over 500ms: growing on `EasingStandard`, flattening on
`EasingEmphasizedAccelerate`. A change that has begun finishes before the next starts. An indicator
that comes on screen at 40% is already waving.

## The indeterminate motion

Four keyframes inside a 1750ms loop, for two bars with a head and a tail each:

| | Delay | Duration |
| --- | --- | --- |
| First bar, head | 0 | 1000 |
| First bar, tail | 250 | 1000 |
| Second bar, head | 650 | 850 |
| Second bar, tail | 900 | 850 |

Each runs on `EasingEmphasizedAccelerate`, a cubic Bézier at (0.3, 0, 0.8, 0.15), which holds back
and then goes. The loop starts when the indicator appears, so it always comes on screen with an empty
track and a bar setting out.

The track is drawn in whatever is left between the bars, keeping the gap on both sides of each.

## Colour

| Part | Role | Parameter |
| --- | --- | --- |
| Filled, and the stop dot | `primary` | `color` |
| Track | `secondaryContainer` | `trackColor` |

## Right to left

Both fill from the trailing side of the page, dot, motion and all.

## Accessibility

One element, updated often, called "Progress" unless `accessibilityLabel` has something better,
such as "Uploading". A determinate one adds its percentage. As on Android, 0 and 100 are kept for the
very ends, so nothing is read out as finished before it is.

The element is 10pt taller on each side than what is drawn, because 4pt is little to find with a
finger.

## Different from Android

Compose's bar is 240 wide until a modifier says otherwise. Here it fills, as SwiftUI's own
`ProgressView` does.
