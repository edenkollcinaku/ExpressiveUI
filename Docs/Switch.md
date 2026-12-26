# Switch

Material 3's `Switch`, which is a different control from the one `Toggle` draws by default.

![The switch off and on, in light and dark](Images/switch-overview.png)

```swift
Toggle("Reminders", isOn: $remindersOn)
    .toggleStyle(.expressive)
```

## Anatomy

![The parts of the switch: track, track outline, handle, and icon](Images/switch-anatomy.png)

1. **Track**: 52x32, with fully round ends.
2. **Track outline**: 2pt, off only. On, the track is one solid colour.
3. **Handle**: 16pt off, 24pt on, 28pt while pressed.
4. **Icon**: the check, on only.

## The icon

![A check while on, no icon, an icon in both states, and a letter in both](Images/switch-icons.png)

A check while on is this library's default. Compose's own default is an empty handle, which is
`nil` here:

```swift
.toggleStyle(.expressive(checkedSystemImage: nil))
.toggleStyle(.expressive(uncheckedSystemImage: "xmark"))
```

An icon needs the room, so with one in the off state the handle is 24pt there too.

Any view can go in the handle. It is drawn in the icon's colour, and Material's icons are 16pt:

```swift
.toggleStyle(.expressive {
    Image("sun").resizable().frame(width: 16, height: 16)
} unchecked: {
    Image("moon").resizable().frame(width: 16, height: 16)
})
```

An icon that is there only at times makes the handle large only at those times:

```swift
.toggleStyle(.expressive { EmptyView() } unchecked: {
    if isLocked { Image("lock").resizable().frame(width: 16, height: 16) }
})
```

## States

![Off and on, enabled and disabled, in light and dark](Images/switch-states.png)

Pressing grows the handle to 28pt and draws a 40pt state layer around it. A press of any length
toggles when it is let go, as long as the finger is still on the switch. There is no dragging the
handle across: Compose has none in Material 3.

A disabled switch has colours of its own rather than a lower opacity. They are laid over `surface`
first, so the handle hides the track behind it and the switch looks the same on a card as on the
page.

## In a row

The label is part of the control, so a row of settings needs nothing else. If your row lays out its
own text, hide the label with `labelsHidden()`, and VoiceOver still reads it. Before iOS 18 and macOS 15
a style is not told about that, and the label has to be left empty.

When the whole row is what you tap, put a switch that only shows the state inside it. It takes no
touches of its own and reserves no touch target. Compose does the same with
`onCheckedChange = null`:

```swift
Button { wifi.toggle() } label: {
    HStack {
        Text("Wi-Fi")
        Spacer()
        Toggle(isOn: $wifi) { EmptyView() }
            .toggleStyle(.expressive(isInteractive: false))
            .fixedSize()
    }
}
```

## Geometry

Every value is a token from `material3`'s `SwitchTokens`:

| Token | Value |
| --- | --- |
| `TrackWidth` / `TrackHeight` | 52 x 32 |
| `UnselectedHandleWidth` | 16 |
| `SelectedHandleWidth` | 24, and off with an icon |
| `PressedHandleWidth` | 28 |
| `TrackOutlineWidth` | 2 |
| `SelectedIconSize` | 16 |
| `StateLayerSize` | 40 |

The handle rests the same distance from the end of the track as from its top and bottom: 8pt when it
is small, 4pt when it is large. Pressed, it touches the inside of the outline.

The switch is 32pt high and takes up 48, which is `minimumInteractiveComponentSize`.
`expressiveMinimumInteractiveSize(_:)` changes that for everything beneath it.

## Colour

| Part | Off | On | Off, disabled | On, disabled |
| --- | --- | --- | --- | --- |
| Track | `surfaceContainerHighest` | `primary` | `surfaceContainerHighest`, 12% | `onSurface`, 12% |
| Outline | `outline` | none | `onSurface`, 12% | none |
| Handle | `outline` | `onPrimary` | `onSurface`, 38% | `surface` |
| Icon | `surfaceContainerHighest` | `onPrimaryContainer` | `surfaceContainerHighest`, 38% | `onSurface`, 38% |

The state layer is in `expressiveContentColor`: `onSurface`, until something like a card says otherwise.

`ExpressiveSwitchColors` replaces any of the sixteen. What you leave out comes from the theme.

```swift
.toggleStyle(.expressive(colors: .init(checkedTrack: .green, checkedIcon: .green)))
```

## Motion

The handle travels and changes size on `fastSpatial`, which carries it a little past its place and
back. Under the finger it grows at once, with no animation, and springs from there when it is let
go.

The colours do not fade. Compose reads them straight from the state, so they change in the frame the
switch is flipped.

## Accessibility

The label and the switch are one element, which VoiceOver reads as it reads the platform's own
`Toggle`: the label, that it is a switch, and whether it is on. With an empty label, add an
`accessibilityLabel`.

## Different from Android

- The check is there by default, and the icons are SF Symbols. Material's check is wider and flatter.
- The ripple has no sparkle.
