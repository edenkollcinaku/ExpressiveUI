# Toggle button

Material 3's toggle button: a button that stays on. Turning it on changes the shape as well as the
colour.

![The four variants off and on, enabled and disabled, in light and dark](Images/toggle-button-variants.png)

```swift
Toggle("Favourite", isOn: $isFavourite)
    .toggleStyle(.expressiveButton)
```

It is a `ToggleStyle`, so the call site is an ordinary `Toggle`. For one with only an icon in it, see
the [icon button](IconButton.md#icon-toggle-buttons).

## Variants

| This | Compose | Off | On |
| --- | --- | --- | --- |
| `.filled` | `ToggleButton` | `surfaceContainer`, `onSurfaceVariant` | `primary`, `onPrimary` |
| `.elevated` | `ElevatedToggleButton` | `surfaceContainerLow`, `primary`, level 1 | `primary`, `onPrimary` |
| `.tonal` | `FilledTonalToggleButton` | `secondaryContainer`, `onSecondaryContainer` | `secondary`, `onSecondary` |
| `.outlined` | `OutlinedToggleButton` | none, `onSurfaceVariant`, 1pt `outlineVariant` | `inverseSurface`, `inverseOnSurface` |

Disabled, the container is `onSurface` at 10%, or `outlineVariant` at 10% for the outlined one, and the
content is `onSurfaceVariant` at 38%. On and off then differ by their shape alone.

## Sizes

![The five sizes, off and on](Images/toggle-button-sizes.png)

```swift
Toggle(isOn: $isMuted) {
    Label("Mute", systemImage: isMuted ? "speaker.slash.fill" : "speaker.slash")
}
.toggleStyle(.expressiveButton(.tonal, size: .medium))
```

The five sizes are the [button's](Button.md#sizes): the same heights, padding, icons, labels and
corners. There is no minimum width.

## Shape

| | Off | On | Pressed |
| --- | --- | --- | --- |
| `.round` (default) | full | 12, 12, 16, 28, 28 | 8, 8, 12, 16, 16 |
| `.square` | 12, 12, 16, 28, 28 | full | 8, 8, 12, 16, 16 |

A press wins over being on. `.custom` takes corners of your own for each of the three.

## Motion

The corners move on `\.expressiveMotion`'s `fastSpatial`, which bounces, where the plain button's do
not. The container changes colour at once, and so does the label with whatever is in it. The border of
an outlined button thins out with the shape and fades on `defaultEffects`.

## Colours

```swift
Toggle("Mute", isOn: $isMuted)
    .toggleStyle(.expressiveButton(.filled, colors: .init(checkedContainer: colors.error, checkedContent: colors.onError)))
```

`container` and `content` are for off, `checkedContainer` and `checkedContent` for on. What is left out
stays the variant's. The border, shadow and padding have the button's arguments.

## Accessibility

VoiceOver reads the label, whether it is on, and that a double tap changes it. Compose gives the
button the role of a checkbox, and here it has the one SwiftUI gives any `Toggle`.

Change the icon with the state when there is one, from an outlined glyph to a filled one. The shape
and the colour say it too, but not to everyone.
