# Tooltip

The name of a control, or a sentence about it, that comes up beside it when asked for.

![A plain tooltip without and with a caret, and a rich one, light and dark](Images/tooltip-overview.png)

```swift
Button(action: favourite) { Image(systemName: "heart") }
    .accessibilityLabel("Add to favourites")
    .expressiveTooltip("Add to favourites")
```

A plain tooltip is for a button that is only an icon: a word or two. A rich one explains, and may have
a title and one action:

```swift
LocationButton()
    .expressiveRichTooltip("Precise location", text: "Off, so the map shows only the area.") {
        Button("Turn on") { isPrecise = true }
    }
```

Both are for things that can be done without. Nobody has to find a tooltip to use the screen.

Compose fills a tooltip with composables, and a view goes in here too. The text in it has the tooltip's
style and colour:

```swift
SaveButton()
    .expressiveTooltip(announcement: Text("Save, Command S")) {
        HStack { Text("Save"); Text("⌘S").opacity(0.7) }
    }

FilterButton()
    .expressiveRichTooltip(announcement: Text("Filters. They stay on until you clear them.")) {
        Label("They stay on until you clear them.", systemImage: "pin")
    } title: {
        Text("Filters")
    } action: {
        Button("Clear") { clear() }
    }
```

VoiceOver cannot tell what a view says as it comes up. `announcement` is what it says instead, and
without one it only says "Tooltip".

## What brings it up

| | Comes up | Goes |
| --- | --- | --- |
| Finger or Pencil | held for 0.4 seconds | 1.5 seconds later, or on lifting if that is longer |
| Pointer | over the control | when it leaves |
| Keyboard | on focus | when the focus moves on, or on Escape |
| VoiceOver | the "Show tooltip" action | after 1.5 seconds |

A touch anywhere outside sends it away too, and still does whatever it would have done there.

Holding a button for its tooltip does not press the button. Letting go early does. A finger that has moved
more than 10pt by then is dragging something, so a page still scrolls and a slider still slides from under it.

One tooltip shows at a time. A new one takes the old one down, except that nothing takes down the one a
finger or the keyboard is asking for.

`allowsUserInput: false` leaves out all of these, for a tooltip that only code brings up.

## From code

```swift
@StateObject private var hint = ExpressiveTooltipState(isPersistent: true)

FilterButton()
    .expressiveRichTooltip("Filters", text: "They stay on until you clear them.", state: hint)
    .onAppear { hint.show() }
```

`show()` and `dismiss()` do what they say. A persistent tooltip stays until it is dismissed; any other
leaves after 1.5 seconds.

A rich tooltip with an action is persistent without being told, since a button that leaves after a
second and a half cannot be reached. Pressing the action closes it. In Compose both are the caller's to
arrange. Pass a `state` of your own to have the first one otherwise.

## Position

`.above` is the default, and there are `.below`, `.left`, `.right`, `.leading` and `.trailing`. A
tooltip with no room where it was asked to go takes the opposite side, and one that would run off the
edge of the screen stops there.

`caret: .standard` adds the triangle that points at the control, and `ExpressiveTooltipCaret(width:height:)`
one of another size. The caret is outside the tooltip's own bounds: it fills the 4pt between the two and
reaches 4pt over the control.

## Geometry

| Token | Plain | Rich |
| --- | --- | --- |
| Shape | corner extra small, 4 | corner medium, 12 |
| `maxWidth` | 200 | 320 |
| `TooltipMinWidth` x `TooltipMinHeight` | 40 x 24 | 40 x 24 |
| Padding | 8 x 4 | 16 at the sides |
| `HeightToSubheadFirstLine` | | 28 from the top to the title's baseline |
| `HeightFromSubheadToTextFirstLine` | | 24 from there to the text's |
| `TextBottomPadding` | | 16 |
| `ActionLabelMinHeight` / `ActionLabelBottomPadding` | | 36 / 8 |
| `SpacingBetweenTooltipAndAnchor` | 4 | 4 |
| `caretSize` | 16 x 8 | 16 x 8 |

## Colour

| Part | Plain | Rich |
| --- | --- | --- |
| Container | `inverseSurface` | `surfaceContainer` |
| Text | `inverseOnSurface` | `onSurfaceVariant` |
| Title | | `onSurfaceVariant` |
| Action | | `primary` |
| Elevation | none | level 2 |

`ExpressiveTooltipColors` changes any of them.

## Motion

A tooltip scales from 0.8 on the fast spatial spring and fades on the fast effects one, and leaves the
same way. It grows out of its middle. With Reduce Motion on it only fades.

## Accessibility

VoiceOver reads the tooltip out as it comes up, over whatever it was saying. The control gets an action
for bringing it up, named by `accessibilityActionLabel`.

The tooltip does not take the focus unless it has an action. Then it does with VoiceOver on, or when Tab
is pressed on the control, and gives it back when it goes.

## Differences from Android

- A tooltip stops at the safe area. Compose goes by the window, which here ends behind the notch.
- The caret points at the middle of the control even where the tooltip has been stopped by an edge.
  Compose places it for a tooltip lined up with the control, and there it misses.
- The caret is a triangle of whatever size. Compose takes any shape.
