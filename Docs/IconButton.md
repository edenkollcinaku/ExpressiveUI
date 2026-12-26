# Icon button

Material 3's icon button, in four emphases, five sizes and three widths, and its toggle.

![The four variants, enabled and disabled, in light and dark](Images/icon-button-variants.png)

```swift
Button("Favourite", systemImage: "heart.fill") { favourite() }
    .buttonStyle(.expressiveIcon)
```

Only the icon is drawn. The title is what VoiceOver reads, so give it one.

## Variants

| This | Compose | Container | Icon |
| --- | --- | --- | --- |
| `.standard` (default) | `IconButton` | none | the surrounding content colour |
| `.filled` | `FilledIconButton` | `primary` | `onPrimary` |
| `.tonal` | `FilledTonalIconButton` | `secondaryContainer` | `onSecondaryContainer` |
| `.outlined` | `OutlinedIconButton` | none, 1pt in the icon's colour | the surrounding content colour |

The surrounding content colour is Compose's `LocalContentColor`. It is `onSurface` on a page, and a
container of your own can say otherwise for everything inside it:

```swift
HStack { … }
    .background(colors.primaryContainer)
    .expressiveContentColor(colors.onPrimaryContainer)
```

Disabled, a filled or tonal button is `onSurface` at 10% with the icon at 38%. The other two fade the
colour they had to 38%, border included.

## Sizes

![The five sizes, round and square](Images/icon-button-sizes.png)

| Size | Height | Icon | Narrow | Uniform | Wide | Square corner | Pressed corner |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `.extraSmall` | 32 | 20 | 28 | 32 | 40 | 12 | 8 |
| `.small` (default) | 40 | 24 | 32 | 40 | 52 | 12 | 8 |
| `.medium` | 56 | 24 | 48 | 56 | 72 | 16 | 12 |
| `.large` | 96 | 32 | 64 | 96 | 128 | 28 | 16 |
| `.extraLarge` | 136 | 40 | 104 | 136 | 184 | 28 | 16 |

The heights and corners are the [button's](Button.md#sizes). A width is the icon and the space its
size's tokens put on either side of it, such as `NarrowLeadingSpace`, `DefaultLeadingSpace` and
`WideLeadingSpace` in `SmallIconButtonTokens`.

A button smaller than 48pt keeps 48 to itself in the layout, both ways, so a row of small ones is
already spaced before you add anything.

An icon button does not grow with the reader's text size, here as on Android.

## Widths

![Narrow, uniform and wide at the large size](Images/icon-button-widths.png)

```swift
Button("Record", systemImage: "mic.fill") { record() }
    .buttonStyle(.expressiveIcon(.tonal, size: .large, width: .wide))
```

Narrow is for a row that is short of space, wide for the action that matters most in it.

## Icon toggle buttons

![The four variants off and on, in light and dark](Images/icon-toggle-button-variants.png)

```swift
Toggle(isOn: $isFavourite) {
    Label("Favourite", systemImage: isFavourite ? "heart.fill" : "heart")
}
.toggleStyle(.expressiveIcon(.tonal))
```

| This | Compose | Off | On |
| --- | --- | --- | --- |
| `.standard` | `IconToggleButton` | none, `onSurfaceVariant` | none, `primary` |
| `.filled` | `FilledIconToggleButton` | `surfaceContainer`, `onSurfaceVariant` | `primary`, `onPrimary` |
| `.tonal` | `FilledTonalIconToggleButton` | `secondaryContainer`, `onSecondaryContainer` | `secondary`, `onSecondary` |
| `.outlined` | `OutlinedIconToggleButton` | none, `onSurfaceVariant`, 1pt `outlineVariant` | `inverseSurface`, `inverseOnSurface` |

These are the colours Compose calls vibrant, the default of its toggle buttons that change shape. It
is round while off and takes the square corner when it is turned on. `shape: .square` is the other way
round.

Sizes and widths are the icon button's.

## Motion

Both morph on `\.expressiveMotion`'s `defaultEffects`, with no bounce. Their colour and the
icon change at once.

## Colour

`colors:` replaces some or all of the variant's colours. In a filled or tonal button, a container of
your own brings its content colour with it when it is one of the theme's, as `contentColorFor` does in
Compose:

```swift
Button("Delete", systemImage: "trash.fill") { delete() }
    .buttonStyle(.expressiveIcon(.filled, colors: .init(container: colors.error)))
```

Compose has a second, vibrant set of colours for the standard and the outlined button as well. It is
two roles:

```swift
.buttonStyle(.expressiveIcon(.outlined, colors: .init(content: colors.onSurfaceVariant, border: colors.outlineVariant)))
```

## Accessibility

The title of the `Label` is the button's name, and a toggle is read with whether it is on. Use the
outlined glyph for off and the filled one for on, so that the state does not rest on colour and shape
alone.

## Differences from Android

The icon is an SF Symbol drawn at the size Material's icons have inside their box. A wide symbol may
therefore reach a little past the box, and never past the container.
