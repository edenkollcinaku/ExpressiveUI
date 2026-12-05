# Slider

Material 3 Expressive's slider, which is not a tinted `Slider`. The track went from 4pt to 16, the
handle from a knob to a 4x44 bar, and the two stopped overlapping.

![Sliders at four values, stepped, and a range, in light and dark](Images/slider-overview.png)

```swift
ExpressiveSlider(value: $volume, in: 0...1)
ExpressiveSlider(value: $rating, in: 0...5, step: 1)
ExpressiveRangeSlider(range: $price, in: 0...500, step: 25)
```

Both take an `onEditingChanged` closure, called with `true` when a drag starts and `false` when it
ends — SwiftUI's spelling of Compose's `onValueChangeFinished`.

## Anatomy

1. **Track** — 16pt, fully rounded, in two or three separate runs.
2. **Handle** — a 4x44 bar, `CornerFull`. Not a knob: at 16pt the track is thick enough that a knob
   would have to sit on top of it, and Material 3 Expressive cuts it into the track instead.
3. **Gap** — 6pt of nothing on each side of the handle. Measured from the handle's edge, so the
   track is cut back 8pt from its centre.
4. **Stop indicator** — a 4pt dot a corner's width in from the track's far end.
5. **Ticks** — 4pt dots, one per reachable value, on a stepped slider.

The runs are the part that makes this read as Material. A handle never covers the track; it has its
own slot in it. The ends facing that slot are rounded to 2pt while the track's outer ends stay fully
round, so the gap reads as a cut rather than as two bars that happen not to meet.

## States

![Enabled and disabled, continuous and stepped, in light and dark](Images/slider-states.png)

Holding the handle narrows it to 2pt — Material shrinks it rather than growing it, which keeps the
value under the finger visible instead of hiding it under a bigger target.

Disabled is not one opacity over the control the way [the switch's](Switch.md) is: the active track
and the handle drop to 38% of `onSurface` and the inactive track to 12%, so the filled part is still
legible as the filled part.

## Stepping

Pass `step` and every reachable value gets a tick.

```swift
ExpressiveSlider(value: $rating, in: 0...5, step: 1)
```

Compose counts the ticks *between* the ends, so its `steps` is `(upper - lower) / step - 1`. `step`
is the spelling here because it is what SwiftUI's own `Slider` takes and it does not have to be
re-derived when the bounds change.

Two of the ticks are not drawn. The one at the far end is already there as the stop indicator, and
any that falls inside a handle's gap is dropped — two dots a few points apart read as a mistake
rather than as two marks.

A stepped handle is positioned over the track less a corner at each end, which is what keeps it
sitting on its tick rather than drifting off it. The two extremes stay at the track's true ends so
the slider still reaches its bounds. The *touch* is mapped linearly regardless, and the value snapped
afterwards, so dragging never pulls against that inset.

A step that does not divide the range evenly is honoured rather than rounded off: the ticks go where
the values actually are, and the last interval comes up short. Past 1000 intervals the ticks stop
being drawn — they are a solid line well before that — while the value still snaps.

## Range

```swift
ExpressiveRangeSlider(range: $price, in: 0...500, step: 25)
```

The second handle adds a third run: unfilled, filled, unfilled. Both of the track's ends now face
open track, so both carry a stop indicator, and each leaves with its run when a handle is dragged
out to it.

Whichever handle the touch started nearest is the one that moves, and it stops at its neighbour
rather than pushing past it.

## Geometry

Every value is a token from `material3`'s `SliderTokens`:

| Token | Value |
| --- | --- |
| `InactiveTrackHeight` / `ActiveTrackHeight` | 16 |
| `HandleWidth` x `HandleHeight` | 4 x 44 |
| `PressedHandleWidth` | 2 |
| `ActiveHandleLeadingSpace` / `ActiveHandleTrailingSpace` | 6 (`MeasurementTokens.Space75`) |
| `TrackInsideCornerSize` | 2 |
| `StopIndicatorSize`, `TickSize` | 4 |
| `ActiveTrackShape` / `InactiveTrackShape` / `HandleShape` | `CornerFull` |

The track's length is the control's width less one handle width, and it starts half a handle in —
Compose measures it the same way, which is what puts the handle's outer edge exactly on the
control's bounds at either extreme rather than half a handle past them.

## Colour

| Part | Enabled | Disabled |
| --- | --- | --- |
| Handle | `primary` | `onSurface` at 38% |
| Active track | `primary` | `onSurface` at 38% |
| Inactive track | `secondaryContainer` | `onSurface` at 12% |
| Mark on the active track | `onPrimary` | `inverseOnSurface` at 38% |
| Mark on the inactive track | `onSecondaryContainer` | `onSurface` at 38% |

A mark takes its colour from the track behind it rather than from what it means, which is what keeps
a tick legible on either one.

Compose's `SliderColors` defaults instead paint an active tick in the *inactive track's* colour and
the reverse — a holdover from before the expressive stop-indicator tokens existed. The roles above
are `StopIndicatorColor` and `StopIndicatorColorSelected`, which is what the published tokens name,
and they come to the same contrast with less explaining.

## Motion

Only the handle's press is animated, on `ExpressiveMotion.fastSpatial`. The handle's travel is not:
a spring on the position would make it lag the finger that is dragging it.

## Accessibility

Both sliders hand VoiceOver an ordinary SwiftUI `Slider` through `accessibilityRepresentation`, so
the adjustable rotor works and the step is respected. The range slider is represented as two of
them, labelled Minimum and Maximum, bound through the same clamp the drag uses — adjusting one
cannot take it past the other.

The control is 44pt tall, which is the touch target; the 4pt handle is never the thing you have to
hit, because a press anywhere on the track takes the handle there.

## What is not here

`VerticalSlider` and `CenteredTrack` — Compose's vertical and centre-origin variants.

The value indicator is also absent. Material names its colours (`ValueIndicatorContainerColor`,
`ValueIndicatorLabelLabelTextColor`) and the space it keeps above the handle
(`ValueIndicatorActiveBottomSpace`), but not the size of its container, so there is nothing to build
it from that would not be a guess.
