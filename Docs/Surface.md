# Surface

A shape in a colour, with what is in it drawn in the colour that is legible on that. Cards, chips and
buttons are surfaces with sizes and states of their own. This is the plain one, for what Material has no
component for.

![Surfaces with a colour, an outline, a shadow and a shape of their own, and three to choose from](Images/surface-overview.png)

```swift
@Environment(\.expressiveColors) private var colors

ExpressiveSurface(color: colors.primaryContainer, shape: ExpressiveCornerShape(16)) {
    Label("Three days in May", systemImage: "calendar").padding(16)
}
```

A surface is as big as its content and has no padding. To make one fill its column, stretch the content
with `.frame(maxWidth: .infinity, alignment: .leading)`. Several views in it lie on top of each other in
the top leading corner, as in Compose's `Box`, and all of it is clipped to the shape.

## Four kinds

What you give it decides what it is:

| | Pressed | Read by VoiceOver as |
| --- | --- | --- |
| nothing | no | a container, with everything in it on its own |
| `action:` | yes | a button |
| `isSelected:` and `action:` | yes | a button that says when it is selected |
| `isOn:` | yes | a switch |

```swift
ExpressiveSurface(color: colors.surfaceContainer, action: open) { ... }

ExpressiveSurface(isSelected: span == .week, color: span == .week ? colors.secondaryContainer : colors.surface) {
    span = .week
} content: { ... }

ExpressiveSurface(isOn: $isPinned, color: isPinned ? colors.surfaceVariant : colors.surface) { ... }
```

The three that can be pressed have a ripple and a [state layer](Theme.md#state-layers), and take up at
least 48pt each way. One that is drawn smaller sits in the middle of that.

A surface looks the same whether or not it is selected, on or disabled. Compose leaves that to you, since
only you know what else is on it, and so does this. Material's own way to show a disabled one is
`onSurface` at `ExpressiveStateOpacity.disabledContainer` with the content at `disabledContent`.

One without an action still keeps touches from what lies behind it.

## Colour

| Parameter | Default |
| --- | --- |
| `color` | `surface` |
| `contentColor` | the role that goes with `color`, as `contentColorFor` finds it |
| `outline` | none |
| `outlineWidth` | 1, inside the edge |

A colour that is not one of the theme's roles says nothing about what is legible on it. The content then
keeps the content colour around the surface, so give it one as well.

## Shape

Any SwiftUI `Shape`: an `ExpressiveCornerShape`, a `Circle`, one of the [shapes](Shapes.md). The default
is a rectangle.

## Elevation

`shadowElevation` is a shadow, at one of the [five levels](Theme.md#elevation). It is level 0 unless you
say otherwise, and it does not change when the surface is pressed. For one that does, use a
[card](Card.md).

`tonalElevation` shows height as colour instead. It lays some of `surfaceTint` over a surface whose colour
is `surface`, and leaves any other alone:

![Tonal elevation from 0 to 5, and surfaces lying on each other](Images/surface-tonal.png)

| Level | Height | `surfaceTint` |
| --- | --- | --- |
| 1 | 1 | 5.1% |
| 2 | 3 | 8.2% |
| 3 | 6 | 10.8% |
| 4 | 8 | 11.9% |
| 5 | 12 | 13.5% |

The heights of surfaces inside each other add up, so nothing looks lower than what it lies on. Everything
that is painted in `surface` joins in: an outlined card, a row of tabs, a list item that is only read. Compose
calls the sum `LocalAbsoluteTonalElevation`, and here it is `\.expressiveTonalElevation` in the environment.
Set that to nil to turn the tint off for a part of the app.

This is how Material 3 showed height at first. Its components have since moved to the `surfaceContainer`
roles, and a new screen is better off with those. The tint is for one that has to match an Android screen
made the older way. To paint something else in the same colour, read it:

```swift
colors.surfaceColor(at: .level2)
colors.surfaceColor(at: 4)
```

## Motion

Nothing in a surface animates on its own but the ripple. Its colours, its shape and its shadow change at
once, or with whatever animation you change them in.

## Accessibility

Compose gives a surface with an action no role, and TalkBack only says that it can be activated. VoiceOver
has no such way to put it, so here it is a button, and one with `isOn` is a switch.

What a still surface says is part of the name of the surface, card or list item it lies in. SwiftUI's own
`Button` and `NavigationLink` do not find it there, so give one of those an `accessibilityLabel`.

Compose hears about a drag from the interaction source the surface shares with its gesture. SwiftUI has no
such thing, so set `isDragged` for as long as your own gesture is moving a surface that has an action.
