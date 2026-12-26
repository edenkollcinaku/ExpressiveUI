# Circular progress indicators

The ring versions of [the linear pair](LinearProgressIndicator.md): flat, and the wavy one
Expressive added.

![Both circular indicators at 0, 35, 70 and 100 percent, light and dark](Images/circular-progress-overview.png)

```swift
ExpressiveCircularProgressIndicator(progress: 0.4)
ExpressiveCircularWavyProgressIndicator(progress: 0.4)
```

Leave the progress out and either runs indeterminate. Animating the progress, what counts as one,
and what is read out are all as for [the linear ones](LinearProgressIndicator.md#animating-the-progress).

## Size

The flat ring is 40 across and the wavy one 48. Pass `size` for another; the stroke stays as it is
unless you change that too:

```swift
ExpressiveCircularProgressIndicator(size: 16, strokeWidth: 2.5)
```

A frame smaller than the ring shrinks it. A larger one leaves it in the middle.

| Token | Value | Parameter |
| --- | --- | --- |
| `Size` | 40 | `size` |
| `WaveSize` | 48 | `size`, wavy |
| `ActiveThickness` | 4 | `strokeWidth` |
| `TrackThickness` | 4 | `trackStrokeWidth`, wavy only |
| `TrackActiveSpace` | 4 | `gapSize` |
| `ActiveWaveWavelength` | 15 | `wavelength` |

## The flat one has no track while indeterminate

`circularIndeterminateTrackColor` is transparent, while the determinate one's track is
`secondaryContainer`. A lone arc travelling an empty ring is what tells you the app does not know how
long this will take. Give it a `trackColor` and it has one.

The wavy one keeps its track in both states, as on Android.

## The indeterminate motion

Six seconds, and not one motion but three laid over each other:

| | What it does |
| --- | --- |
| Steady rotation | three full turns; `CircularGlobalRotationDegreesTarget` is 1080° |
| Stepped rotation | four quarter turns, each taking 300ms and then holding until the next 1500ms mark |
| Sweep | grows from 10% of the ring to 87% by 3000ms, then closes back, on `EasingStandard` |

The quarter turns are what give it its character: it lunges, waits, lunges again. A cycle ends 1440°
round, four whole turns, which is why it wraps to zero without a jump. It starts when the indicator
appears.

## The wave

Smaller and tighter than the linear one, because it has to read around a 48pt ring rather than along
a bar. It flattens up to 10% and from 95%, exactly as the linear one does, and takes the same
`amplitude` and `waveSpeed`.

**The number of crests is a whole one, and never less than five.** The wavelength is stretched to
suit. Left alone, the wave would arrive back at its start in the middle of a crest, and a full ring
would show a seam. A bar has two ends that never meet; a ring does not.

The wave is a star-shaped polygon with that many points, and flattening it is a
[morph](Shapes.md#morphing) into a circle, which is how Compose does it too.

## The gap is an angle

A 4pt gap on a ring is a wider angle on a small ring than on a big one, so it has to be converted
through the diameter rather than used as it is. It also has to make room for the two round caps
either side of it. With the defaults that comes to 22.9° on the flat ring.

Close to the end there is no room left for both gaps, and what is left of the flat ring's track folds
back between them. Android draws the same.

## Colour

| Part | Role | Parameter |
| --- | --- | --- |
| Arc | `primary` | `color` |
| Track | `secondaryContainer`; none on the flat one while indeterminate | `trackColor` |

## Right to left

Rings turn clockwise from the top in either direction, as on Android.
