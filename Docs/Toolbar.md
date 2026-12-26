# Toolbar

A row of actions on what the screen is showing. There are two: **docked**, across the bottom of the
screen, and **floating**, a pill over the content, across or upright.

![A docked toolbar, a floating one, a vibrant one with a FAB and a vertical one, light and dark](Images/toolbar-overview.png)

```swift
// FlexibleBottomAppBar
content
    .safeAreaInset(edge: .bottom, spacing: 0) {
        ExpressiveDockedToolbar(items: actions)
    }

// HorizontalFloatingToolbar, VerticalFloatingToolbar
content
    .expressiveFloatingToolbar(alignment: .bottom) {
        ExpressiveFloatingToolbar(items: actions)
    }
```

![A docked toolbar at the bottom of a screen, a vertical one over the content, and one with a FAB](Images/toolbar-in-use.png)

A [navigation bar](NavigationBar.md) carries destinations and a toolbar carries actions. They are the same
shape in the same place, so a screen has one or the other.

Dock it when the actions are the screen's and always wanted. Float it when they belong to the content and
can get out of its way.

## Items

```swift
let actions: [ExpressiveToolbarItem] = [
    .init(systemImage: "arrow.uturn.backward", label: "Undo") { undo() },
    .init(systemImage: "plus", label: "Insert", variant: .filled, length: 64) { insert() },
    .init(systemImage: "bold", label: "Bold", isOn: $isBold),
    .init(systemImage: "square.and.arrow.up", label: "Share", isEnabled: canShare) { share() }
]
```

![An action, a toggle off and on, a disabled button, a tonal toggle and a wide filled one](Images/toolbar-buttons.png)

`label` is never on the button. It is the [tooltip](Tooltip.md), the item's name in the overflow menu, and what
VoiceOver reads.

`isOn` makes a toggle. If the state is not a binding, `isSelected` takes it, and either value of it makes a
toggle: leave it out for a plain action.

A button has no container until its `variant` gives it one. The main action is filled and wider than the rest.
Material's samples give it a `length` of 64 in a floating toolbar and 56 in a docked one. In a vertical toolbar
the length is the height.

`labelContent` takes a `Text` that is not a localised key, `iconContent` a picture that is not a symbol, and
`.custom` any view, with what stands for it in the menu.

### Views instead of items

```swift
ExpressiveFloatingToolbar {
    ExpressiveToolbarButton(systemImage: "bold", label: "Bold", isSelected: isBold) { isBold.toggle() }
    Divider().frame(height: 24)
    ExpressiveToolbarButton(systemImage: "textformat", label: "Format") { showFormat() }
}
```

`ExpressiveToolbarButton` is what the items build. It takes the toolbar's content colour and its corners stay
round when it is pressed. A `Button` with `.buttonStyle(.expressiveIcon)` works there as well, and squares up.

A toolbar is never longer than the room it has. Views that do not fit are cut off at the end, so where there may
be too many of them, use items. A stack inside a stack can offer it less than there is, and `.fixedSize()` keeps it
whole there.

### Too many of them

![Seven actions with room for all of them, and with room for four and a menu](Images/toolbar-overflow.png)

A toolbar made from `items` shows the ones it has room for, and puts the others in a [menu](DropdownMenu.md)
behind three dots. `maxItemCount` sets a limit however much room there is.

Between views of your own, `ExpressiveAppBarRow` and `ExpressiveAppBarColumn` do the same for the actions you
give them. They are Compose's `AppBarRow` and `AppBarColumn`, and need no toolbar around them.

## Docked

![Three actions spread by each of the four arrangements](Images/toolbar-arrangements.png)

`.spaceBetween` is the default and suits four or five actions. Two or three belong together, at the `.fixed`
distance of 32 in the middle of the bar.

The bar is 64 high and paints on into the safe area, so the home indicator lies on it.

## Floating

`expressiveFloatingToolbar(alignment:)` holds the toolbar 16 from the edges. It takes no room from the content,
so give a scroll view about 80 of padding at that end. `axis: .vertical` turns the toolbar upright; what is
called leading and trailing is above and below then.

### Expanded and collapsed

![A toolbar expanded and collapsed, with a main action and with a FAB, light and dark](Images/toolbar-states.png)

```swift
ExpressiveFloatingToolbar(expanded: isEditing) {
    ExpressiveToolbarButton(systemImage: "bold", label: "Bold") { … }
} content: {
    ExpressiveToolbarButton(systemImage: "plus", label: "Insert", variant: .filled, length: 64) { … }
} trailing: {
    ExpressiveToolbarButton(systemImage: "link", label: "Link") { … }
}
```

`leading` and `trailing` come and go with `expanded`, and `content` always shows. A toolbar without sides and
without a FAB ignores it.

### With a FAB

```swift
ExpressiveFloatingToolbar(
    expanded: isExpanded,
    fab: .init(systemImage: "plus", label: "New note") { compose() },
    items: actions
)
```

Collapsed, the toolbar has gone behind the FAB, which has grown from 56 to 80. The two take up the same room
either way, so the FAB does not move. `fabPosition` puts it at the other end.

Actions that do not fit beside the FAB are scrolled to.

![A toolbar in the middle whose FAB is off to one side once it collapses, and one in the corner](Images/toolbar-fab-placement.png)

Put this one in a corner. In the middle of the screen the room it keeps leaves the collapsed FAB off to one
side.

## With a scroll view

To collapse the toolbar as the content goes on, and expand it on the way back:

```swift
ScrollView { … }
    .expressiveToolbarExpansion($isExpanded)
    .expressiveFloatingToolbar(alignment: .bottomTrailing) {
        ExpressiveFloatingToolbar(expanded: isExpanded, fab: compose, items: actions)
    }
```

Either way takes 40 of scrolling, or whatever `collapseThreshold` and `expandThreshold` say. `startsAtEnd` turns
the two round for a chat, which opens at its end.

To take the whole toolbar off the screen:

```swift
@StateObject private var behavior = ExpressiveToolbarScrollBehavior(exitEdge: .bottom)

ScrollView { … }
    .expressiveScrollBehavior(behavior)
    .expressiveFloatingToolbar(alignment: .bottom, scrollBehavior: behavior) {
        ExpressiveFloatingToolbar(items: actions)
    }
```

It goes with the finger, by any of the four edges. Let go, it carries on at the speed it had and springs to the
nearer end, unless `flings` and `snaps` say otherwise. It can be dragged as well. A docked toolbar takes the same
behaviour as its `scrollBehavior`, and the page gets the room it leaves.

`behavior.show()` brings a toolbar back that the content cannot, since there is less of it now.

A view that is to go along with the toolbar observes `behavior.state`, which has its `offset`, `offsetLimit` and
`collapsedFraction`. The behaviour itself only says when the toolbar has gone, `isHidden`, so a screen that holds
it is not drawn again with every frame.

`List` and `Form` work like `ScrollView`.

## Geometry

| Token | Value |
| --- | --- |
| `DockedToolbarTokens.ContainerHeight` | 64, and the safe area |
| `DockedToolbarTokens.ContainerLeadingSpace`, `ContainerTrailingSpace` | 16 |
| `BottomAppBarDefaults.FlexibleFixedHorizontalArrangement` | 32 between |
| `FloatingToolbarDefaults.ContainerSize` | 64 across |
| `FloatingToolbarDefaults.ContainerShape` | corner full |
| `FloatingToolbarDefaults.ContentPadding` | 8 |
| `FloatingToolbarDefaults.ScreenOffset` | 16 |
| `FloatingToolbarDefaults.FabSizeRange` | 56 to 80, corner 16 |
| `FloatingToolbarDefaults.ToolbarToFabGap` | 8 |
| `FloatingToolbarDefaults.ScrollDistanceThreshold` | 40 |
| Button | 40, icon 24, touch target 48 |

A main action that is longer than 48 has less space at its ends than a button has around it. A toolbar without
sides that starts with one makes up for that, which is why a collapsed one is 88 long and not 80.

`contentPadding`, `shape` and `expandedHeight` change what they say.

## Colour

| Part | Standard | Vibrant |
| --- | --- | --- |
| Container | `surfaceContainer` | `primaryContainer` |
| Content | `onSurface` | `onPrimaryContainer` |
| A toggle that is on | `primary` | `primary` |
| Disabled | content at 38% | content at 38% |
| FAB | `primaryContainer` | `tertiaryContainer` |
| FAB's icon | `onPrimaryContainer` | `onTertiaryContainer` |

`ExpressiveToolbarColors` replaces any of them. A container of your own that is one of the scheme's roles brings the
content that goes with it.

A toolbar by itself casts no shadow. Beside a FAB it is at level 1 while it is expanded, and the FAB is at level 2,
or 3 under a pointer.

## Motion

The sides, the toolbar beside a FAB, and the FAB's size are all on the fast spatial spring, so they overshoot.
Across, the actions furthest from the content are the first to show and the first to go. From right to left it is
the nearest, as on Android.
What is on its way out takes no touches. A toolbar that leaves with the content snaps on the default effects
spring, a docked one on the fast spatial one.

## Accessibility

While VoiceOver runs, a floating toolbar is expanded whatever `expanded` says, and no toolbar leaves with the
content. Its actions get one more, "Collapse toolbar" or "Expand toolbar", for whoever would rather have the room.
`expansionLabels(expand:collapse:)` gives those two other names.

A collapsed side or toolbar is not read out, and the keyboard passes it by. So are the actions that are in the
menu.

## Differences from Android

- One type covers both directions, where Compose has a horizontal and a vertical toolbar with two overloads each.
- `items` go into a menu when there is no room. In Compose that is up to the caller, with an `AppBarRow`.
- A toolbar too long for the screen beside its FAB scrolls. Compose's runs off both edges and takes the FAB along.
- A container colour of your own changes the content as well. Compose's floating toolbars keep `onSurface` or
  `onPrimaryContainer`.
- A toolbar that starts with a text is 64 high like any other. In Compose it grows by twice the length of the text.
- When every item fits, every item shows. Compose's row leaves some out if they only just do.
- Items of different heights are lined up at their middles in a floating toolbar. Compose's are at the top.
- A docked toolbar with more views than fit lets the last of them run off the end, and closes the `.fixed` gaps
  first.
- A tap between two buttons of a floating toolbar does nothing. In Compose it reaches the content underneath.
- A toolbar that is flicked out goes out. In Compose the speed of the flick counts the other way at the bottom and
  the end.
- A toolbar that leaves goes past the safe area as well, wherever the edge of the content is.
