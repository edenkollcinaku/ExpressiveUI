# Checkbox

Material 3's `Checkbox` and `TriStateCheckbox`.

![A checkbox off, on and indeterminate, in light and dark](Images/checkbox-overview.png)

On or off, it is a style for `Toggle`:

```swift
Toggle("Remember me", isOn: $remember)
    .toggleStyle(.expressiveCheckbox)
```

The label is optional, and part of the control: a tap on the words ticks the box. A second `Text` in it
goes under the first. `labelsHidden()` leaves just the box, and VoiceOver still reads the label. Before
iOS 18 and macOS 15 a style is not told about that, and the label has to be left empty.

## Three states

A box that stands for several others can be neither on nor off. Give the state yourself and say what
a tap does:

```swift
ExpressiveTriStateCheckbox("Notifications", state: state) {
    setAll(state != .on)
}
```

![A parent that is indeterminate because one of its two children is on](Images/checkbox-tree.png)

If the others are a collection, `Toggle` works the state out by itself, and turns all of them on or
off together:

```swift
Toggle("Notifications", sources: $channels, isOn: \.isOn)
    .toggleStyle(.expressiveCheckbox)
```

Pass `action: nil` for a box that only shows a state, inside a row that is a button of its own. It
takes up 24pt then instead of 48.

## Geometry

| Compose | Value |
| --- | --- |
| `CheckboxSize` | 20 |
| `CheckboxDefaultPadding` | 2 |
| `RadiusSize` | 2 |
| `StrokeWidth` | 2, for the outline and the check |
| `StateLayerSize` | 40 |
| `minimumInteractiveComponentSize` | 48 |

The check runs through (0.2, 0.5), (0.4, 0.7) and (0.8, 0.3) of the box. Indeterminate is the same
line pulled flat through the middle.

A label starts 16pt after those 48, as in Google's sample, in `bodyLarge`.

The strokes can be your own. The sample with rounded ones is:

```swift
.toggleStyle(.expressiveCheckbox(
    checkmarkStroke: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round),
    outlineStroke: StrokeStyle(lineWidth: 2)
))
```

## Colour

![Off, on and indeterminate: enabled, disabled, and in the error colours](Images/checkbox-states.png)

| Part | Off | On, indeterminate | Disabled |
| --- | --- | --- | --- |
| Box | none | `primary` | `onSurface`, 38%, or none when off |
| Outline | `onSurfaceVariant` | `primary` | `onSurface`, 38% |
| Check | none | `onPrimary` | `onPrimary` |

The label and the state layer are in `expressiveContentColor`: `onSurface`, until something like a card
says otherwise.

`ExpressiveCheckboxColors` replaces any part in any state. Compose has no parameter for an error, and
neither is there one here. These are the colours Material gives it:

```swift
.toggleStyle(.expressiveCheckbox(
    colors: .init(checked: colors.error, unchecked: colors.error, checkmark: colors.onError)
))
```

## Motion

- **On**: the check draws itself from its left end on `defaultSpatial`, while the box fills on
  `defaultEffects`.
- **Off**: the box empties on `fastEffects`. The check fades with it and is not drawn backwards.
- **Between on and indeterminate**: the check bends into the line, or the line into the check, on
  `defaultSpatial`.

On its way in the box is darker and greyer than a plain fade would be, because Compose animates it
from transparent black. So does this.

Nothing animates between enabled and disabled.

## Accessibility

The box and its label are one element. VoiceOver reads it as it reads a `Toggle`: something to switch
on and off, that is on, off or mixed. Without a label, add an `accessibilityLabel`.

Before iOS 17 and macOS 14 there is no such trait, and the state is the word "Checked", "Not checked"
or "Partially checked". They are looked up in your app's strings.

## Different from Android

- A disabled label dims with its box. In Compose the label is a `Text` of your own, and stays as it is.
- The ripple has no sparkle.
