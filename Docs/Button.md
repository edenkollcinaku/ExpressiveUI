# Button

Material 3's button, in all five emphases and all five sizes.

![The five button variants, enabled and disabled, in light and dark](Images/button-variants.png)

```swift
Button("Save") { save() }
    .buttonStyle(.expressive)
```

That is the filled button at its default size. Any other emphasis is an argument:

```swift
Button("Cancel") { dismiss() }
    .buttonStyle(.expressive(.text))
```

A button that stays on is a [toggle button](ToggleButton.md), and one with only an icon in it is an
[icon button](IconButton.md).

## Variants

| This | Compose | Container | Content |
| --- | --- | --- | --- |
| `.filled` | `Button` | `primary` | `onPrimary` |
| `.elevated` | `ElevatedButton` | `surfaceContainerLow`, level 1 | `primary` |
| `.tonal` | `FilledTonalButton` | `secondaryContainer` | `onSecondaryContainer` |
| `.outlined` | `OutlinedButton` | none, 1pt `outlineVariant` | `onSurfaceVariant` |
| `.text` | `TextButton` | none | `primary` |

Emphasis runs down that table. Filled is the one action that completes a flow; text is for actions
that must not compete with anything.

The text button's token says `onSurfaceVariant`. Compose paints `primary` until the token is
corrected, and so does this.

## Sizes

![The five button sizes, from 32pt to 136pt tall](Images/button-sizes.png)

```swift
Button("Join now", systemImage: "person.badge.plus") { join() }
    .buttonStyle(.expressive(.filled, size: .large))
```

A size is not just a height. Everything else moves with it, from `ButtonXSmallTokens` to
`ButtonXLargeTokens`:

| Size | Height | Sides | Icon | Gap | Label | Square corner | Pressed corner |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `.extraSmall` | 32 | 12 | 20 | 4 | `labelLarge` | 12 | 8 |
| `.small` (default) | 40 | 16 | 20 | 8 | `labelLarge` | 12 | 8 |
| `.medium` | 56 | 24 | 24 | 8 | `titleMedium` | 16 | 12 |
| `.large` | 96 | 48 | 32 | 12 | `headlineSmall` | 28 | 16 |
| `.extraLarge` | 136 | 64 | 40 | 16 | `headlineLarge` | 28 | 16 |

At extra small the sides and the gap are not the tokens' 16 and 8. Compose overrides both, for the
same reason as above.

The height is a floor. A label that wraps, or that has grown with the reader's text size, makes the
button taller, with 6, 10, 16, 32 or 48pt of padding above and below. The width is at least 58pt. The
two smallest sizes also keep 48pt of height to themselves in the layout, which is
`minimumInteractiveComponentSize`: the extra is tappable and nothing is drawn in it.

To make a button as wide as its container, widen the label. The button is drawn around it:

```swift
Button { save() } label: {
    Text("Save").frame(maxWidth: .infinity)
}
.buttonStyle(.expressive)
```

## Shape

![A round button, a square one, and the corner both have while pressed](Images/button-shapes.png)

A button rests fully round, or on the size's square corner with `shape: .square`. While it is held it
morphs to the pressed corner, whichever it started from. `.custom` takes corners of your own, for one
of the two or for both:

```swift
.buttonStyle(.expressive(.filled, shape: .custom(ExpressiveCornerShape(leading: .full, trailing: 4))))
```

The square and pressed corners are roles of the theme's corner scale, so
[changing that](Theme.md) changes them.

## Icons

Use a `Label`, or the `Button` initialiser that makes one. The icon gets the size's box and gap from
the table above, whatever the symbol's own proportions are.

## States

A press is a ripple from the point that was touched, in the label's colour, over the morphing
container. It stays in that colour to the end, even when the press changes the button's. A pointer or
the keyboard focus tints the container instead, and a pointer also raises a filled, tonal or elevated
button by one level. The shadow goes back down while the button is pressed.

Disabled is a pair of colours rather than an opacity over the whole control:

| | Container | Content |
| --- | --- | --- |
| Filled, elevated | `onSurface` at 10% | `onSurfaceVariant` at 38% |
| Tonal | `onSurface` at 12% | `onSurface` at 38% |
| Outlined | none, `outlineVariant` at 10% for the border | `onSurfaceVariant` at 38% |
| Text | none | `onSurfaceVariant` at 38% |

## Colour, border, shadow and padding

Each has an argument, and what you leave out stays the variant's:

```swift
Button("Delete account") { delete() }
    .buttonStyle(.expressive(.filled, colors: .init(container: colors.error, content: colors.onError)))

Button("Buy") { buy() }
    .buttonStyle(.expressive(.elevated, elevation: .init(.level3, pressed: .level1, disabled: .level0)))

Button("More") { more() }
    .buttonStyle(.expressive(.text, contentPadding: .init(top: 8, leading: 12, bottom: 8, trailing: 12)))
```

The last is Compose's `ButtonDefaults.TextButtonContentPadding`, which the action in its snackbar has.

A border colour gives any button a border, 1pt wide unless you give a `borderWidth` as well. An
outlined or a text button has nothing to cast a shadow until it has a container colour.

## Motion

The corners move on `\.expressiveMotion`'s `defaultEffects`. That is a spring made for colours, which
Compose uses here "to prevent any bounce". The colours themselves change at once. The shadow takes
120ms.

## Accessibility

It is a `Button`, so VoiceOver, Voice Control and the keyboard treat it as one. A disabled button is
still read out, as unavailable.

## Differences from Android

Compose has each of these buttons twice. This is the one that takes `shapes`. The other is older, has 24
at the sides, or 12 for a text button, and keeps its shape while pressed. Here that is a
`contentPadding` and a `.custom` shape.

The label is set in the system font unless the [theme](Theme.md) has another, so widths differ by a
point or two. The shadows are fitted to Android's from below: never darker, and a little lighter
under the button.

A round button with several lines of label stops rounding where its corner would meet the words. Compose
rounds it by half its height and clips the label.
