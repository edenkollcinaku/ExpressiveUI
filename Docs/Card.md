# Card

A container for the content and actions about one subject.

![The filled, elevated and outlined cards, in light and dark](Images/card-overview.png)

```swift
ExpressiveCard(.outlined) {
    Image("lisbon").resizable().scaledToFit()
    VStack(alignment: .leading) {
        Text("Lisbon").expressiveTextStyle(\.titleMedium)
        Text("Three days in May").expressiveTextStyle(\.bodyMedium)
    }
    .padding(16)
}
```

The content is stacked from the top leading corner with nothing between it and no padding, which is
Compose's `Column`. A picture can run to the card's edges, and is clipped to its corners. Pad the
rest yourself; Material uses 16.

A card is as big as what is in it. To make one fill its column, stretch the content with
`.frame(maxWidth: .infinity, alignment: .leading)`. A frame around the card itself only makes room
around it.

## Three cards

| Variant | What sets it apart from the page |
| --- | --- |
| `.filled` | A tone. The least emphasis. |
| `.elevated` | A shadow, and a tone closer to the page's own. |
| `.outlined` | A 1pt line. |

## A card that is a button

```swift
ExpressiveCard(.elevated, action: open) { ... }
```

With an `action` the whole card is one button: it has a ripple, a state layer and a 48pt target, and
its shadow follows what is being done to it. Without one it is only a surface.

A `Button` inside a card keeps its own taps, whether or not the card has an action.

## States

![Enabled and disabled cards, in light and dark](Images/card-states.png)

`disabled(_:)` changes a card with an `action`. A card without one has nothing to disable, so its
container stays as it is while the controls in it take the disabled state themselves. That is also
how Compose has it.

| | Resting | Pressed | Focused | Hovered | Dragged | Disabled |
| --- | --- | --- | --- | --- | --- | --- |
| Filled | 0 | 0 | 0 | 1 | 3 | 0 |
| Elevated | 1 | 1 | 1 | 2 | 4 | 1 |
| Outlined | 0 | 0 | 0 | 0 | 3 | 0 |

These are levels on `ExpressiveElevation`. Pass an `ExpressiveStateElevation` to change them:

```swift
ExpressiveCard(.elevated, elevation: .init(.level1, dragged: .level4), action: open) { ... }
```

Compose hears about a drag from the interaction source the card shares with its gesture. SwiftUI has
no such thing, so set `isDragged` for as long as your own gesture is moving the card.

## Geometry

| Token | Value |
| --- | --- |
| `ContainerShape` | corner medium, 12 |
| `OutlineWidth` | 1 |
| Minimum target, with an `action` | 48 x 48 |

`shape` takes any `ExpressiveCornerShape`, and `outlineWidth` any width.

## Colour

| Variant | Container | Outline | Disabled container |
| --- | --- | --- | --- |
| Filled | `surfaceContainerHighest` | none | `surfaceVariant` at 38%, over the container |
| Elevated | `surfaceContainerLow` | none | `surface` |
| Outlined | `surface` | `outlineVariant` | `surface`, outlined with `outline` at 12% |

Content is `onSurface`, and 38% of that when disabled. `ExpressiveCardColors` replaces any of it.
Given a container from the theme and no content colour, the card looks up the role that goes with it:

```swift
@Environment(\.expressiveColors) private var colors

ExpressiveCard(colors: .init(container: colors.primaryContainer)) { ... }  // onPrimaryContainer
```

A container that is not one of the theme's roles takes the colour in effect around the card, so give
it a content colour as well. Controls in the card that follow their surroundings, such as a standard
icon button, take the content colour too.

## Motion

A shadow takes 120ms to rise and 150ms to fall, or 120ms to fall after a hover. Those are Compose's
two easing curves for elevation, not springs. Becoming disabled does not animate.

## Accessibility

A card with an `action` is one button, read as all the text in it. VoiceOver does not stop at the
buttons inside it. It offers them as actions on the card, where TalkBack gives each a stop of its
own. A card without an action is a container, and everything in it is reached on its own.
