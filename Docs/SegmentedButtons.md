# Segmented buttons

Material 3's segmented button: outlined segments in one row that share their borders, with a
checkmark that grows into the selected one.

![One and several choices, and a disabled row, in light and dark](Images/segmented-buttons-overview.png)

One choice out of a set, Compose's `SingleChoiceSegmentedButtonRow`:

```swift
ExpressiveSegmentedButtons(selection: $range, options: [
    .init(value: .day, label: "Day"),
    .init(value: .week, label: "Week"),
    .init(value: .month, label: "Month")
])
```

Any number of choices, `MultiChoiceSegmentedButtonRow`. Pass a `Set`, and each segment toggles by
itself:

```swift
ExpressiveSegmentedButtons(selection: $modes, options: [
    .init(value: .walk, label: "Walk", systemImage: "figure.walk"),
    .init(value: .ride, label: "Ride", systemImage: "bus"),
    .init(value: .drive, label: "Drive", systemImage: "car")
])
```

Material asks for between two and five segments. For more it has chips.

## Or a connected button group

Both put choices in a row:

| | Segmented buttons | [Connected button group](ButtonGroup.md#connected) |
| --- | --- | --- |
| Container | outlined | filled |
| Between segments | one shared border | a 2pt gap |
| Selected | a checkmark and `secondaryContainer` | a pill and `primary` |
| Pressed | a ripple | the segment widens |

Segmented buttons came first. Expressive prefers the connected group, so use that for something new,
and these when you want the outline and the checkmark.

## Width

All segments are as wide as the widest, and the row is as wide as they are. `fillsWidth: true` spreads
them over all the width there is. When there is not enough of it they share what there is, a label that
is too long wraps, and every segment has the height of the tallest.

There is always room for an icon in a segment, so nothing moves in the rest of the row when one is
selected.

## The icon

A segment without an icon has its label in the middle. Selected, the label moves over and the
checkmark grows out of its bottom leading corner. A segment that has an icon crossfades from it to the
checkmark.

`selectedSystemImage` is another symbol for the checkmark, and nil leaves it out. `iconContent` and
`selectedIconContent` take a view, and `labelContent` one for the label:

```swift
.init(value: .home, label: "Home")
    .iconContent { Image("house").resizable().frame(width: 18, height: 18) }
    .selectedIconContent { Image("house.filled").resizable().frame(width: 18, height: 18) }
```

## The border

One segment lies over the next by the width of the border, which is Compose's `space`, so that there is
one line between them and not two. A segment that is selected, pressed or focused is in front, and the
line is in its colour.

## Motion

| What | Spring |
| --- | --- |
| The label moving over | `fastSpatial` |
| The checkmark growing | `fastSpatial` |
| The checkmark fading in, and one icon into another | `defaultEffects` |
| Colours | none, they change at once |

Deselected, the checkmark is gone at once. The springs are from `\.expressiveMotion`.

## Geometry

| Token | Value |
| --- | --- |
| `ContainerHeight` | 40 |
| `OutlineWidth` | 1 |
| `IconSize` | 18 |
| `IconSpacing` | 8 |
| `ContentPadding` | 12 at the sides, 8 above and below |
| `MinWidth` | 58 |
| `Shape` | full at the ends of the row, square between |

The row reserves 48pt of height to touch. `borderWidth:`, `shape:` and `contentPadding:` replace the
defaults:

```swift
ExpressiveSegmentedButtons(selection: $range, borderWidth: 2, shape: ExpressiveCornerShape(12), options: options)
```

## Colour

| | Selected | Not selected |
| --- | --- | --- |
| Container | `secondaryContainer` | none |
| Label and icon | `onSecondaryContainer` | `onSurface` |
| Border | `outline` | `outline` |

Disabled, the label is `onSurface` at 38% and the border `outline` at 12%. A selected segment keeps its
container, so that you can see what the choice was. One segment is disabled with `isEnabled: false` on
its option, and the row with `disabled(_:)`.

`ExpressiveSegmentedButtonColors` replaces any of the twelve:

```swift
ExpressiveSegmentedButtons(
    selection: $range,
    colors: .init(activeContainer: colors.primary, activeContent: colors.onPrimary),
    options: options
)
```

## Accessibility

VoiceOver reads each segment by itself. In a row with one choice the selected one is read as selected,
where Android has radio buttons. With several choices each segment is a toggle. The icons are not read:
the state says the same.

## Differences from Android

- In a right-to-left layout the icon is at the leading edge of the label, which is the right. Compose
  leaves it on the left.
- A label wraps only when there is no room for it. Compose's row is as narrow as its longest word, so a
  label of two words is on two lines there.
- `fillsWidth`. In Compose it is a modifier on the row.
- When one label wraps, the other segments are as tall. In Compose they keep their own height, and the
  borders no longer meet.
