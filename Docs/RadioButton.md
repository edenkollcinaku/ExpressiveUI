# Radio button

Material 3's `RadioButton`, and the list of them that it is nearly always used in.

![A radio button off and selected, enabled and disabled, in light and dark](Images/radio-button-overview.png)

## A group

One choice out of a few:

```swift
ExpressiveRadioGroup(selection: $filter, options: [
    .init(value: .calls, label: "Calls"),
    .init(value: .missed, label: "Missed"),
    .init(value: .friends, label: "Friends", isEnabled: false)
])
```

![Three rows, the first selected and the last disabled](Images/radio-button-group.png)

The rows are laid out as in Google's sample, 56pt high and as wide as there is room for. All of a row
is the button, and all of it ripples.

Bind it to an optional to start with nothing chosen. Once something is, there is no going back: a tap
on the selected row leaves it selected, as on Android.

For rows with more in them than a line of text, give it the values and build the labels:

```swift
ExpressiveRadioGroup(selection: $account, values: accounts) { account in
    VStack(alignment: .leading) {
        Text(account.name)
        Text(account.address).expressiveFont(\.bodyMedium)
    }
}
```

## On its own

For a layout that is not a list:

```swift
ExpressiveRadioButton("Calls", isSelected: filter == .calls) { filter = .calls }
```

The label is optional and part of the button. Pass `action: nil` for one that only shows whether it is
selected, inside a row that is a button of its own.

## Geometry

| Compose | Value |
| --- | --- |
| `RadioButtonTokens.IconSize` | 20 |
| `RadioStrokeWidth` | 2 |
| `RadioButtonDotSize` | 12, drawn at 10 |
| `RadioButtonPadding` | 2 |
| `StateLayerSize` | 40 |
| `minimumInteractiveComponentSize` | 48 |

Compose takes half a stroke off the dot's radius when it draws it, which is why the dot is 10pt
across and not 12.

| Row of a group | Value |
| --- | --- |
| Height | 56 at least |
| Padding at either side | 16 |
| Between the circle and the label | 16 |
| Label | `bodyLarge` |

## Colour

| | Off | Selected | Disabled |
| --- | --- | --- | --- |
| Circle and dot | `onSurfaceVariant` | `primary` | `onSurface`, 38% |

`ExpressiveRadioButtonColors` replaces any of them, for one button or for a group. The label and the
state layer are in `expressiveContentColor`: `onSurface`, until something like a card says otherwise.

## Motion

The dot grows from nothing on `fastSpatial`, a little past its size and back, and shrinks the same
way. The colour changes on `defaultEffects`. While disabled the colour changes at once.

## Accessibility

Each row is one element: its label, and whether it is selected. The rows sit in one container, which
you can name with `accessibilityLabel`. iOS has no trait for a radio button, so VoiceOver calls each
of them a button.

## Different from Android

- A disabled label dims with its circle. In Compose the label is a `Text` of your own, and stays as it
  is.
- TalkBack says "radio button". VoiceOver has no such word.
- The ripple has no sparkle.
