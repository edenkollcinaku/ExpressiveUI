# Button group

Material 3 has two of these. In a **standard** group buttons are 12pt apart. In a **connected** group
they are 2pt apart, and square where they face each other, so that they read as one control. In both,
the button you press widens and the ones beside it make room.

## Standard

![Two buttons and two toggle buttons in a group, in light and dark](Images/button-group-overview.png)

```swift
ExpressiveButtonGroup(items: [
    .init(label: "Reply") { reply() },
    .init(label: "Forward") { forward() },
    .init(label: "Star", systemImage: "star.fill", isOn: $isStarred)
])
```

The initialiser decides the kind of button:

| This | Compose | What it is |
| --- | --- | --- |
| `.init(label:systemImage:action:)` | `clickableItem` | A filled [button](Button.md) that runs an action |
| `.init(label:systemImage:isOn:)` | `toggleableItem` | A filled [toggle button](ToggleButton.md) |
| `.custom(menuItem:content:)` | `customItem` | A button of your own |

`labelContent` and `iconContent` put a view where the label or the icon goes, for text that is not a
localised key or an image that is not a symbol.

### A button of your own

```swift
.custom(menuItem: .init("Favourite") { favourite() }) {
    Button("Favourite", systemImage: "heart.fill") { favourite() }
        .buttonStyle(.expressiveIcon(.tonal))
}
```

Every button of this library widens in a group. In a style of your own,
`expressiveAnimatesWidth(isPressed:)` does it, which is Compose's `Modifier.animateWidth`. The
`compressionLimit` is how much the button can give up to a neighbour, 24 unless you say. It should be
the padding after its label.

Something that is not a button, like a line between two of them, keeps the width it has. Give it a
`compressionLimit` of `nil`, so that a press beside it does not squeeze it.

The button should be all there is to its item. With padding around it, or a second one beside it, the
item still widens and the button in it stays as wide as its label.

### Spacing and alignment

`spacing:` is the distance between the buttons and `alignment:` where they are when one is taller than
the others, at the top unless you say. A custom button with an `alignmentGuide` of its own is aligned by
that, as with Compose's `Modifier.align`.

### Weights

A button is as wide as its label asks for, and the group as wide as its buttons. One with a `weight`
takes that share of what is left over instead, and the group then takes the whole width:

```swift
ExpressiveButtonGroup(items: [
    .init(label: "Cancel", weight: 1) { dismiss() },
    .init(label: "Save", weight: 2) { save() }
])
```

### Overflow

![Two buttons, and a menu with the three that had no room](Images/button-group-overflow.png)

Buttons that there is no room for go into a [menu](DropdownMenu.md) behind a last button with three dots. The
menu has the same labels, icons and actions, and a toggle in it toggles. Holding the button with the dots shows its
name in a [tooltip](Tooltip.md). A button that opens the menu another way goes in the trailing closure:

```swift
ExpressiveButtonGroup(items: items) { isExpanded in
    Button("More", systemImage: "chevron.down") { isExpanded.wrappedValue.toggle() }
        .buttonStyle(.expressiveIcon(.tonal))
}
```

Where there is room for that button but not for all of the gap before it, an icon button gives up the rest,
as in Compose. So the group is never wider than the room it is given.

## Connected

![Connected groups with one and with several segments selected, enabled and disabled, in light and dark](Images/connected-button-group-overview.png)

One choice out of a set:

```swift
ExpressiveConnectedButtonGroup(selection: $range, options: [
    .init(value: .day, label: "Day"),
    .init(value: .week, label: "Week"),
    .init(value: .month, label: "Month")
])
```

Any number of choices. Pass a `Set`, and each segment toggles by itself:

```swift
ExpressiveConnectedButtonGroup(selection: $formats, variant: .tonal, options: [
    .init(value: .bold, label: "Bold", systemImage: "bold"),
    .init(value: .italic, label: "Italic", systemImage: "italic")
])
```

`selectedSystemImage` is for an icon that is filled while its segment is selected. With
`showsLabel: false` only the icon is drawn, and the label is still read out. `labelContent` and
`iconContent` put a view in their place, as they do in a standard group. The variants and the colours
are the [toggle button's](ToggleButton.md#variants).

### Sizes

![Connected groups in the five sizes, in light and dark](Images/connected-button-group-sizes.png)

`size:` is the toggle button's: 32, 40, 56, 96 or 136 high, with the padding, the text and the icon that
go with it. The gap and the inner corners are the same in all of them, since Compose only has tokens for
the 40.

### Corners

![The corners of a connected group: full outside, 8pt inside, and full all round when selected](Images/connected-button-group-anatomy.png)

A segment is full where the group meets the outside and 8pt where it meets another segment. A press
takes the 8 to 4. A selected segment is full all round.

### Arrangements

![A group that wraps on to a second line, and one in a column](Images/connected-button-group-arrangements.png)

| `arrangement` | |
| --- | --- |
| `.equalWidths` (default) | One row across the whole width, in equal parts |
| `.wrapping` | Every segment as wide as its label, on as many lines as it takes |
| `.vertical` | One under another, as wide as the widest |

Compose has no connected group as such. It has the shapes, and samples that put toggle buttons in a
`Row`, a `FlowRow` or a `Column`. The shapes are here too, for a row that you lay out yourself:

```swift
Toggle("Bold", isOn: $isBold)
    .toggleStyle(.expressiveButton(.filled, shape: .connectedLeading))
```

with `.connectedMiddle` and `.connectedTrailing` for the others.

## The press

The button under the finger gains 15% of its own width, `ButtonGroupDefaults.ExpandedRatio`, and the
ones on either side of it give up half each. At the end of the row the one neighbour gives up all of it.
Nothing else in the row moves, and neither does the row. `expandedRatio:` changes how much it is, and
0 turns it off.

A neighbour gives up no more than the padding after its label: 24 in a standard group and, at 40 high, 16
in a connected one. Labels keep their size and are never squeezed. When a neighbour has no more to give, the
pressed button gains less.

A quick tap still shows. The width goes three quarters of the way before it turns back.

## Motion

| What | Spring |
| --- | --- |
| Width | `fastSpatial` |
| Corners of a toggle button or a segment | `fastSpatial` |
| Colours | none, they change at once |

All the widths come out of one animated value, so at every moment the gaps between the buttons are
what they are at rest, also when a press moves from one button to the next. The springs are from
`\.expressiveMotion`.

## Geometry

| Token | Standard | Connected, `.small` |
| --- | --- | --- |
| `ContainerHeight` | 40 | 40 |
| `BetweenSpace` | 12 | 2 |
| Padding | 24, or 16 before an icon | 16 |
| `InnerCornerCornerSize` | | 8 |
| `PressedInnerCornerCornerSize` | | 4 |

Icons are 20 and 8 away from the label. Every group reserves 48pt of height to touch. In a column the
segments are closer together than that, and each can be touched a little way into the next.

With larger text the buttons grow, and more of a standard group goes into the menu. Three segments of
equal width run out of room sooner, and `.wrapping` is the better arrangement for more than short words.

## Accessibility

VoiceOver reads each button by itself. In a connected group with one choice the selected segment is
read as selected. With several choices each segment is a toggle with a state of its own.

A button that is in the menu is not read in the row. The button with the dots is "More options", which
`overflowLabel:` changes, and it is not there while everything fits.

## Differences from Android

- A connected group widens the pressed segment. Google's samples of it are plain rows, where only the
  corners move. `expandedRatio: 0` is the same here.
- In a column the segments are all as wide as the widest. In the sample each has the width of its label.
- A button with nothing beside it does not widen. In Compose it does, over the edge of the group.
- A symbol in a group is 20, the size Material has for an icon in a button of 40. Compose leaves the size
  to whoever writes the icon, and a plain `Icon` in one of its groups is 24.
- A label with less room than it needs, in a button with a `weight`, ends in three dots. In Compose it
  is cut off.
