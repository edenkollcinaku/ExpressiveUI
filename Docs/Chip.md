# Chip

A small, outlined thing to tap that belongs to the content around it. There are four, and they
differ in what a tap means.

![Assist, filter, input and suggestion chips, in light and dark](Images/chip-overview.png)

| Chip | For |
| --- | --- |
| `ExpressiveAssistChip` | An action that helps with what is on the screen: *Add to calendar*. |
| `ExpressiveFilterChip` | Narrowing what is on the screen, on or off. |
| `ExpressiveInputChip` | Something the reader typed or picked, kept as one piece: a person, a tag. |
| `ExpressiveSuggestionChip` | An answer or a next step offered to the reader. |

```swift
ExpressiveAssistChip("Add to calendar", systemImage: "calendar") { addEvent() }

ExpressiveFilterChip("Vegan", selectedSystemImage: "checkmark", isSelected: $vegan)

ExpressiveInputChip("Ada Lovelace", onRemove: { remove(ada) }) {
    Image("ada").resizable()
}

ExpressiveSuggestionChip("Sounds good") { reply("Sounds good") }
```

Each has a second initialiser for a label and icons of your own. Put an `if` in an icon's slot and on
a filter or an input chip the icon slides in and out:

```swift
ExpressiveFilterChip(isSelected: $isOn) {
    Text("Vegan")
} leadingIcon: {
    if isOn { Image(systemName: "checkmark").accessibilityHidden(true) }
}
```

## Flat and elevated

![A filter chip flat and elevated, off and on, enabled and disabled](Images/chip-states.png)

Assist, filter and suggestion chips take a `variant`. `.elevated` gives up the outline for a surface
and a shadow, for a chip over a picture or anything else an outline would be lost on. There is no
elevated input chip in Material, so there is none here.

| | Resting, pressed, focused | Hovered | Dragged | Disabled |
| --- | --- | --- | --- | --- |
| Flat | 0 | 0, filter 1 | 4 | 0 |
| Elevated | 1 | 2 | 4 | 0 |

Pass an `ExpressiveStateElevation` to change them. Set `isDragged` for as long as your own gesture is
moving the chip.

A flat chip has no container to hide its own shadow. On Android the shadow therefore shows through a
chip that is dragged, or a filter chip under a pointer, as a grey band inside the outline. That is
left out here: the shadow stops at the chip's edge.

## The expressive shapes

![A filter chip with fixed corners and with morphing ones, off and on](Images/chip-shapes.png)

```swift
ExpressiveFilterChip("Vegan", selectedSystemImage: "checkmark", isSelected: $vegan, shapes: .morphing)
```

Compose has two of the filter chip and two of the input chip. The older keeps its 8pt corners, and is
still the default there and here. The one that takes a `ChipShapes` rests at 12, goes to 8 under a
finger, and is a full pill once it is selected. It also sits its icons 4pt from the label and not 8.
`.morphing` is that one, and `.morphing(resting:selected:pressed:)` takes corners of your own.

Assist and suggestion chips have only a `shape`.

## Removing an input chip

`onRemove` draws a cross at the end of the chip, and the cross is a button of its own: a tap on it
removes, and a tap anywhere else does what the chip does. In Compose the trailing icon is only a
picture, and an app that wants a remove button has to build one inside it.

An input chip has three uses. With `isSelected` a tap selects it. With an `action` a tap does that.
With neither, only the cross does anything.

## Geometry

| Token | Value |
| --- | --- |
| `ContainerHeight` | 32 |
| `ContainerShape` | corner small, 8 |
| `UnselectedShape` / `SelectedShape` / `PressedShape` | 12 / full / 8, with `.morphing` |
| `IconSize` | 18 |
| `AvatarSize` | 24, a circle |
| `FlatOutlineWidth` | 1 |
| Padding at each end | 8 |
| Input chip, at an end with an avatar or nothing | 4 |
| Beside the label | 8, or 4 to an icon with `.morphing` |

The 8 beside the label is there without an icon too, so a chip with only a label has 16 at each end.

The target is 48pt tall whatever the chip looks like, and chips in a column stand further apart than
they look because of it. `expressiveMinimumInteractiveSize(_:)` sets it for everything beneath it.

Material has no container for a group of chips, in Compose or here. Use an `HStack` 8pt apart, or a
`Layout` that wraps.

## Colour

| Part | Off | On | Disabled |
| --- | --- | --- | --- |
| Container, flat | none | `secondaryContainer` | none; `onSurface` at 12% when on |
| Container, elevated | `surfaceContainerLow` | `secondaryContainer` | `onSurface` at 12% |
| Outline, flat | `outlineVariant` | none | `onSurface` at 12% |
| Label | `onSurfaceVariant`, assist `onSurface` | `onSecondaryContainer` | `onSurface` at 38% |
| Leading icon | `primary`, input `onSurfaceVariant` | `onSecondaryContainer`, input `primary` | `onSurface` at 38% |
| Trailing icon | `onSurfaceVariant`, assist `primary` | `onSecondaryContainer` | `onSurface` at 38% |

With `.morphing` the leading icon of a filter chip that is off is `onSurfaceVariant`. A disabled
avatar is drawn at 38%. `ExpressiveChipColors` replaces any of these.

## Motion

Selecting a chip changes its colours at once. What moves is the room for the icon.

| | `.fixed()` | `.morphing` |
| --- | --- | --- |
| Room opens | `fastSpatial` | `fastSpatial` |
| Room closes | `defaultEffects` | `fastSpatial` |
| Icon fades in | `slowEffects` | `defaultEffects` |
| Icon fades out | `fastEffects` | `defaultEffects` |
| Corners | | `fastSpatial` |

The chip changes width as it goes, and whatever stands beside it moves along. On an assist or a
suggestion chip an icon is there or not from one frame to the next, as in Compose.

A shadow takes 120ms to rise and 150ms to fall.

## Accessibility

A filter chip is read as a toggle, and so is an input chip with `isSelected`. The others are buttons.
In Compose an input chip is always something with a state, even when nothing selects it.

The remove button is a second element. It is called "Remove" until you pass a `removeLabel`, and with
several chips in a row it should have the name in it: `removeLabel: "Remove Ada Lovelace"`.

Icons given by name are hidden from VoiceOver, since the label already says what the chip is. The
label grows with the reader's font size, wraps where there is no room for it, and the chip grows
taller around it.
