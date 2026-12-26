# Slider

Material 3 Expressive's slider, which is not a tinted `Slider`. The track went from 4pt to 16, the
handle from a knob to a 4x44 bar, and the two stopped overlapping.

![Sliders at three values, stepped, centred, and a range, in light and dark](Images/slider-overview.png)

```swift
ExpressiveSlider(value: $volume, in: 0...1)
ExpressiveSlider(value: $rating, in: 0...5, step: 1)
ExpressiveSlider(value: $balance, in: -50...50, origin: .center)
ExpressiveRangeSlider(range: $price, in: 0...500, step: 25)
ExpressiveVerticalSlider(value: $level, topToBottom: false)
```

All of them take an `onEditingChanged` closure, called with `true` when an edit starts and `false`
when it ends, which is SwiftUI's spelling of Compose's `onValueChangeFinished`. A tap, a key and a
VoiceOver adjustment each count as an edit. So does a drag that is cut short, by the slider being
disabled for example: `false` always follows `true`.

## Anatomy

1. **Track** — 16pt, fully rounded, in two or three separate runs.
2. **Handle** — a 4x44 bar, `CornerFull`. Not a knob: at 16pt the track is thick enough that a knob
   would have to sit on top of it, and Material 3 Expressive cuts it into the track instead.
3. **Gap** — 6pt of nothing on each side of the handle. Measured from the handle's edge, so the
   track is cut back 8pt from its centre.
4. **Stop indicator** — a 4pt dot a corner's width in from the track's far end.
5. **Ticks** — 4pt dots, one per reachable value, on a stepped slider.
6. **Value label** — a plain tooltip over the handle, if you ask for one.

A handle never covers the track; it has its own slot in it. The ends facing that slot are rounded to
2pt while the track's outer ends stay fully round, so the gap reads as a cut rather than as two bars
that happen not to meet.

A run too short for its corner is not drawn, and its dot goes with it. A centred track, a vertical one
and one with a corner size of its own shrink the corner instead, as Compose does.

## Touch

Landing on a slider narrows the handle and changes nothing else. The value moves when the finger lifts,
to where it landed, or once it has gone 8pt along the slider, after which the handle follows it. A
finger that goes across the slider instead is left to whatever scrolls behind it.

The 8pt is Android's touch slop, and a one-handled slider stays that far behind the finger for the whole
drag. A mouse has almost none.

## States

![Enabled and disabled, continuous and stepped, in light and dark](Images/slider-states.png)

Holding the handle, or focusing it with the keyboard, halves its thickness. It gets thinner rather
than bigger, which keeps the value under the finger visible.

Disabled is not one opacity over the control: the active track and the handle drop to 38% of
`onSurface` and the inactive track to 12%, so the filled part is still legible as the filled part.

## Stepping

Pass `step` and every reachable value gets a tick.

```swift
ExpressiveSlider(value: $rating, in: 0...5, step: 1)
```

Compose counts the ticks *between* the ends, so its `steps` is `(upper - lower) / step - 1`. `step`
is the spelling here because it is what SwiftUI's own `Slider` takes and it does not have to be
re-derived when the bounds change.

The tick at the far end is already there as the stop indicator, and any that falls inside a handle's
gap is dropped: two dots a few points apart read as a mistake rather than as two marks.

A stepped handle is positioned over the track less a corner at each end, which keeps it sitting on
its tick. The two extremes stay at the track's true ends. The *touch* is mapped linearly regardless,
and the value snapped afterwards, so dragging never pulls against that inset.

A bound value between two steps is drawn on the nearer one, and your variable is left alone until the
slider is moved. Moving either handle of a range slider writes both ends as they are shown.

A step that does not divide the range evenly is honoured rather than rounded off: the last interval
comes up short, and the upper bound can always be reached. Past 1000 intervals the ticks stop being
drawn, while the value still snaps.

The handle jumps from step to step. See [Motion](#motion) for one that slides there.

## Range

```swift
ExpressiveRangeSlider(range: $price, in: 0...500, step: 25)
```

The second handle adds a third run: unfilled, filled, unfilled. Both of the track's ends carry a stop
indicator, and each leaves with its run when a handle is dragged out to it.

Whichever handle the touch started nearest is the one that moves, and it stops at its neighbour. When
both are under the finger the way it moves decides, so a range that has been closed up opens in either
direction.

`onEditingChanged` says that the range is being changed, and `onHeldHandleChange` by which handle: from
the moment a finger is on it, and with nil when it is let go.

```swift
ExpressiveRangeSlider(range: $hours, in: 0...24)
    .onHeldHandleChange { held in caption = held == .start ? "Opens" : held == .end ? "Closes" : "" }
```

## Vertical

![Vertical sliders filling up, down, from the middle, and in steps, in light and dark](Images/slider-vertical.png)

```swift
ExpressiveVerticalSlider(value: $level, in: 0...100, topToBottom: false)
    .frame(height: 300)
```

It fills the height it is given. `topToBottom` is true by default, as it is in Compose, which puts the
lower bound at the top. A `trackHeight` is this one's width.

## Sizes

![The five track sizes, and a medium track with icons in it, in light and dark](Images/slider-sizes.png)

```swift
ExpressiveSlider(value: $volume, size: .medium)
    .expressiveSliderTrackIcons(
        start: Image(systemName: "speaker.fill"),
        end: Image(systemName: "speaker.wave.3.fill")
    )
```

| Size | Track | Corner | Handle |
| --- | --- | --- | --- |
| `.extraSmall` | 16 | full | 44 |
| `.small` | 24 | 8 | 44 |
| `.medium` | 40 | 12 | 52 |
| `.large` | 56 | 16 | 68 |
| `.extraLarge` | 96 | 28 | 108 |

These are the sizes Material publishes. Compose has no names for them and takes the measurements one
by one, which `ExpressiveSliderSize(trackHeight:trackCorner:handleLength:…)` does too: the gap, the
inside corner, the handle's thickness, the stop indicator and the ticks are all in it. A
`stopIndicatorSize` of 0 is Compose's `drawStopIndicator = null`.

Icons are 20pt, 10pt in from the ends of a run and in the colour of a tick. They leave with the run
when it gets too short for them, and there are no stop indicators where they are.

## Value label

![Labels over the handles of a slider and a range slider, in light and dark](Images/slider-labels.png)

```swift
ExpressiveSlider(value: $volume, in: 0...100)
    .expressiveSliderValueLabel { Text($0, format: .number.precision(.fractionLength(0))) }
```

The label is there while the handle is held, dragged or pointed at, 4pt above it, kept inside the
window, and under the handle when there is no room above. `isPersistent: true` keeps it there. A label
that stays is drawn in place rather than over the window, and always above, so leave 29pt over the
slider for it, and more where text is set larger.

Compose builds this from two parts, `Label` around the thumb and a `PlainTooltip` in it. The label is
`inverseSurface`, its text `bodySmall` in `inverseOnSurface`, with 8pt at the sides and 4pt above and
below, no smaller than 40x25.

## Your own handle and track

```swift
ExpressiveSlider(value: $volume)
    .expressiveSliderHandle { handle in
        Circle().fill(handle.isActive ? .orange : .red)
    }
```

`expressiveSliderHandle` and `expressiveSliderTrack` are Compose's `thumb` and `track` slots. Each is
given the box that the slider's `size` sets aside for it. All four of these modifiers work on every
slider beneath the view they are on.

## Geometry

Every value is a token from `material3`'s `SliderTokens`:

| Token | Value |
| --- | --- |
| `InactiveTrackHeight` / `ActiveTrackHeight` | 16 |
| `HandleWidth` x `HandleHeight` | 4 x 44 |
| `PressedHandleWidth`, `FocusHandleWidth` | 2 |
| `ActiveHandleLeadingSpace` / `ActiveHandleTrailingSpace` | 6 |
| `TrackInsideCornerSize` | 2 |
| `StopIndicatorSize`, `TickSize` | 4 |
| `ActiveTrackShape` / `InactiveTrackShape` / `HandleShape` | `CornerFull` |

The track's length is the control's width less one handle width, and it starts half a handle in.
Compose measures it the same way, which puts the handle's outer edge exactly on the control's bounds
at either extreme rather than half a handle past them.

The control is 48pt high, or as high as the handle or the track if that is more.

## Colour

| Part | Enabled | Disabled |
| --- | --- | --- |
| Handle | `primary` | `onSurface` at 38%, over `surface` |
| Active track, stop indicator | `primary` | `onSurface` at 38% |
| Inactive track | `secondaryContainer` | `onSurface` at 12% |
| Tick on the active track | `secondaryContainer` | `onSurface` at 12% |
| Tick on the inactive track | `primary` | `onSurface` at 38% |

A tick is the colour of the other track, which is what keeps it legible on its own. The token file
names other roles for the marks (`StopIndicatorColor` and `StopIndicatorColorSelected`), but nothing in
Compose reads them.

To change one slider and not the theme, pass `ExpressiveSliderColors`. What you leave out still comes
from the theme.

```swift
ExpressiveSlider(value: $red, colors: ExpressiveSliderColors(handle: .red, activeTrack: .red))
```

## Motion

There is none of its own. The handle changes thickness in one frame, and a spring on its position
would make it lag the finger. When the page animates the slider to another width or place, its track
and handles go there together.

A tap or a key can slide the handle to its step instead of putting it there, as Google's vertical
samples do. Animate the binding for that. A drag still keeps to the finger.

```swift
@Environment(\.expressiveMotion) private var motion

ExpressiveSlider(value: $rating.animation(motion.fastEffects), in: 0...100, step: 10)
```

## Accessibility

VoiceOver finds an ordinary adjustable slider. Give it a name with `accessibilityLabel`. A swipe up or
down moves one step, or a twentieth of a continuous slider, and the value is read to two decimals, or
as the value label's text if there is one.

A range slider is two of them, each on its own handle, called "Range start" and "Range end" as Android
calls them. The names are the `startLabel` and `endLabel` parameters. Each one's limits end at the
other handle.

From a keyboard, the arrows along the slider move one step or a hundredth, Page Up and Page Down a
tenth, and Home and End go to either end, or to the other handle. Tab goes to the start handle of a range
first, in right to left too. This needs iOS 17 or macOS 14, and Full Keyboard Access, or Keyboard
Navigation on a Mac, turned on in the system's settings. On macOS 13 there are only the arrows, and on
iOS 16 the slider is an adjustable control to Full Keyboard Access. Under
`.expressiveFocusIndication(.insetRing)` the focused handle has a ring around it and the gap widens to make
room.

## Different from Android

- A range slider with a corner size of its own lines its handles up with their gaps. Compose works out
  the handle's position from half the track's height and the gap's from the corner, so there the two
  drift apart.
- A value label near the top of the screen moves under the handle as soon as it would touch the status
  bar. Compose only looks at the edge of the window.
- The value label for a range slider's handles, the named sizes and the track icons are modifiers and
  values here. In Compose they are composables written at the call site, as in Google's samples.
