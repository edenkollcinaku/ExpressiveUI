# Navigation bar

Material 3's `NavigationBar`: the top-level destinations of an app across the bottom of the screen, with
a pill behind the current one.

![A navigation bar in light and dark](Images/navigation-bar-overview.png)

```swift
ExpressiveNavigationBar(selection: $tab, items: [
    .init(value: .songs, systemImage: "house", selectedSystemImage: "house.fill", label: "Songs"),
    .init(value: .artists, systemImage: "heart", selectedSystemImage: "heart.fill", label: "Artists"),
    .init(value: .playlists, systemImage: "star", selectedSystemImage: "star.fill", label: "Playlists")
])
```

Material asks for three to five destinations, and recommends the shorter
[short navigation bar](ShortNavigationBar.md) for a new app. In a wide window the same items go in a
[navigation rail](NavigationRail.md).

## Placing it

Give it to the screen as a bottom inset, so the content above keeps its own scrolling and nothing has
to be padded by hand:

```swift
content
    .safeAreaInset(edge: .bottom, spacing: 0) {
        ExpressiveNavigationBar(selection: $tab, items: items)
    }
```

The container goes on into the safe area below it and at its sides, and the destinations stay out of
it. Compose does that with its `windowInsets` parameter.

This is not a `TabView`. It draws the bar and reports the choice. Which view that choice shows is up to
you, so it works with a `NavigationStack`, a `switch` on an enum, or whatever the app already has.

`onReselect` runs when the current destination is tapped again, which is where an app scrolls to the
top or goes back to its first screen:

```swift
ExpressiveNavigationBar(selection: $tab, items: items, onReselect: { _ in path.removeAll() })
```

## Items

![Badges and a disabled item, a bar that shows one label, and a bar without labels](Images/navigation-bar-items.png)

Material draws the icon of the current destination filled and the others outlined. Not every SF Symbol
has a filled version, so the filled one is passed and not guessed. Without `selectedSystemImage` the
one symbol serves for both.

A badge is a dot, a number or a word. A count of 0 shows nothing.

```swift
.init(value: .inbox, systemImage: "tray", label: "Inbox",
      badge: .count(unread, accessibilityLabel: "\(unread) unread"))
```

`alwaysShowLabel: false` keeps the label for the current destination. The icon comes down to the middle
of the bar as its label goes.

An item without a `label` has its icon in the middle of the bar. Give it an `accessibilityLabel`.

For an icon that is not a symbol, or anything else, build the items yourself:

```swift
ExpressiveNavigationBar {
    ForEach(tabs) { tab in
        ExpressiveNavigationItem(isSelected: tab == current) {
            current = tab
        } label: {
            Text(tab.name)
        } icon: {
            Image(tab.name).resizable().frame(width: 24, height: 24)
        }
    }
}
```

`ExpressiveNavigationItem` takes its measurements from what it is in, so the same view goes in a short
bar and in a rail.

## Geometry

| What | Value | From |
| --- | --- | --- |
| Bar | 80 | `NavigationBarTokens.TallContainerHeight` |
| Pill | 56 x 32 | `NavigationBarVerticalItemTokens.ActiveIndicatorWidth`, `…Height` |
| Pill's shape | corner full | `ItemActiveIndicatorShape` |
| Icon | 24 | `IconSize` |
| Pill to label | 4 | `NavigationBarIndicatorToLabelPadding` |
| Between items | 8 | `NavigationBarItemHorizontalPadding` |

The items share the width. All of an item can be tapped, over the whole height of the bar, and a press
is drawn on the pill.

80 is the least the bar can be. Larger text first uses the room above and below, and from 4pt above the
icon and below the label the bar grows.

## Colour

| Part | Selected | Not selected | Disabled |
| --- | --- | --- | --- |
| Pill | `secondaryContainer` | none | as when enabled |
| Icon | `onSecondaryContainer` | `onSurfaceVariant` | `onSurfaceVariant`, 38% |
| Label | `secondary` | `onSurfaceVariant` | `onSurfaceVariant`, 38% |

The container is `surfaceContainer` and has no shadow. A press is tinted with `contentColor`, which is
`onSurface` unless the container says otherwise.

`ExpressiveNavigationItemColors` replaces any of them. What you leave out comes from the theme, and a
disabled colour that you leave out is your unselected one at 38%.

```swift
ExpressiveNavigationBar(
    selection: $tab, items: items,
    itemColors: .init(selectedIcon: .white, selectedIndicator: .indigo)
)
```

## Motion

The pill widens from under its own icon on `fastSpatial`, goes a little past its width and comes back.
Its opacity, the colours, and a label that comes or goes take `defaultEffects`. One symbol gives way to
the other in a single frame.

The state layer has the pill's full width from the start, so a press on another destination shows all
of it at once.

## Accessibility

VoiceOver reads the bar as a tab bar: the label, the badge, that it is a tab, which of how many it is, and
whether it is selected. Before iOS 17 and macOS 14 the items are buttons that say whether they are
selected.

A dot says nothing by itself, and a number says only the number. Pass an `accessibilityLabel` with
either.

## Different from Android

- The icons are SF Symbols, which are not all the same width.
- Before iOS 17 and macOS 14 one symbol dissolves into the other.
- The ripple has no sparkle, and starts where the finger is. Compose takes it to be 12dp below the top
  of the pill's item, whatever the item.
