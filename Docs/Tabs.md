# Tabs

Material 3's tab rows, primary and secondary, sharing the width or scrolling sideways.

![A primary row with icons over a secondary row, in light and dark](Images/tabs-overview.png)

```swift
@State private var trip = Trip.flights

ExpressiveTabRow(selection: $trip) {
    ExpressiveTab("Flights", systemImage: "airplane", value: Trip.flights)
    ExpressiveTab("Trips", systemImage: "suitcase", value: Trip.trips)
    ExpressiveTab("Explore", systemImage: "safari", value: Trip.explore)
}
```

The row draws the tabs and reports the choice. It does not own the pages: show them with a `switch`, a
paged `TabView`, or whatever the screen already has.

## Primary and secondary

A primary row is the top level of a screen and sits under its top app bar. Its indicator is as wide as
the selected tab's content and has round ends. A secondary row divides what is beneath one. Its
indicator is as wide as the tab and square.

```swift
ExpressiveTabRow(selection: $genre, style: .secondary) { … }
```

## Fixed and scrolling

A fixed row gives every tab the same width and always shows them all. A scrolling row makes each tab as
wide as its content, and starts 52pt in so that the cut-off tab at the far side shows there is more.

![A scrolling primary row and a scrolling secondary row](Images/tabs-scrollable.png)

```swift
ExpressiveTabRow(selection: $genre, layout: .scrollable()) {
    ForEach(genres) { ExpressiveTab(Text($0.name), value: $0.id) }
}
```

Choosing a tab brings it to the middle, as far as the row can scroll. So does opening the screen on a
tab that is not the first.

Compose has four functions here, `PrimaryTabRow`, `SecondaryTabRow` and a scrollable one of each. They
differ in two choices, so this is one view with two parameters.

## What goes in a tab

![Text, an icon over text, an icon in front of text, and an icon alone](Images/tabs-layouts.png)

`.stacked` is the default when there is an icon. `selectedSystemImage` swaps the symbol while the tab is
selected, usually for the filled one. An icon alone still needs its title, because that is what
VoiceOver says.

For a badge, or anything else that is not a symbol and a string, fill the two slots yourself:

```swift
ExpressiveTab(value: Folder.inbox) {
    Text("Inbox")
} icon: {
    Image(systemName: "tray")
        .overlay(alignment: .topTrailing) { UnreadDot() }
}
```

`ExpressiveTab(value:) { … }` takes one view and gives it no padding, no text style and no height. It is
Compose's generic `Tab`.

## Your own indicator

The indicator is a closure that is told where every tab is. `expressiveTabIndicatorOffset` puts a view
on the selected tab and moves it as the built-in ones move.

```swift
ExpressiveTabRow(selection: $page) {
    tabs
} indicator: { context in
    RoundedRectangle(cornerRadius: 5)
        .strokeBorder(colors.primary, lineWidth: 2)
        .padding(5)
        .expressiveTabIndicatorOffset(context)
}
```

The built-in ones are views too, for an indicator that only needs another height or colour.
`ExpressivePrimaryTabIndicator` has round ends, and goes with `matchesContentWidth: true`.
`ExpressiveSecondaryTabIndicator` is square and as wide as the tab.

```swift
indicator: { context in
    ExpressiveSecondaryTabIndicator(height: 2, color: colors.tertiary)
        .expressiveTabIndicatorOffset(context)
}
```

To follow a pager under the reader's finger, leave the modifier out and work the place out from
`context.positions`: each has the tab's `leading`, `width` and `contentWidth`. Here `page` is how far the
pages have been dragged, 1.5 being half way from the second to the third.

```swift
indicator: { context in
    let from = context.positions[Int(page)]
    let to = context.positions[min(Int(page) + 1, context.positions.count - 1)]
    let part = page - page.rounded(.down)
    let width = from.contentWidth + (to.contentWidth - from.contentWidth) * part
    let middle = (from.leading + from.width / 2) * (1 - part) + (to.leading + to.width / 2) * part
    ExpressivePrimaryTabIndicator(width: width)
        .padding(.leading, middle - width / 2)
}
```

Use leading padding rather than `offset`, which goes the wrong way where the script runs from the right.

## Geometry

| What | Value | From |
| --- | --- | --- |
| Tab, text or icon | 48 | `PrimaryNavigationTabTokens.ContainerHeight` |
| Tab, icon over text | 72 | `LargeTabHeight` |
| Icon | 24 | `IconSize` |
| Indicator | 3 | `ActiveIndicatorHeight` |
| Indicator's corners, primary | 3 | `ActiveIndicatorShape` |
| Indicator's least width | 24 | `TabRowImpl` |
| Text to the sides of the tab | 16 | `HorizontalTextPadding` |
| Leading icon to text | 8 | `TextDistanceFromLeadingIcon` |
| Icon to the text's baseline | 20 | `IconDistanceFromBaseline` |
| Baseline to the indicator, one line | 14 | `SingleLineTextBaselineWithIcon` |
| Baseline to the indicator, two lines | 6 | `DoubleLineTextBaselineWithIcon` |
| Divider | 1 | `DividerTokens.Thickness` |
| Scrolling row, each end | 52 | `ScrollableTabRowEdgeStartPadding` |
| Scrolling row, least tab width | 90 | `ScrollableTabRowMinTabWidth` |

The indicator's corners are half its height once they have been fitted to it, so its ends are round.

The heights are minimums. Compose counts the 20 to an icon whether or not there is one, so two lines of
text make a tab of 60, and 84 with an icon. A row is as tall as its tallest tab.

## Colour

| Part | Primary | Secondary |
| --- | --- | --- |
| Container | `surface` | `surface` |
| Selected tab | `primary` | `onSurface` |
| Other tabs | the same as the selected one | the same as the selected one |
| Ripple | the selected tab's colour | the selected tab's colour |
| Indicator | `primary` | `primary` |
| Divider | `outlineVariant` | `outlineVariant` |

The third row is Compose's default and surprises people: only the indicator says which tab is selected.
Material's guidelines draw the others in `onSurfaceVariant`, as the pictures of fixed rows here do:

```swift
ExpressiveTabRow(selection: $trip, colors: .init(unselectedContent: colors.onSurfaceVariant)) { … }
```

A disabled tab looks like any other. Compose gives it no colours of its own, and neither does this.

## Motion

The indicator's leading edge and its width travel on `defaultSpatial`, and a scrolling row moves its
content on the same spring. The colours cross on `defaultEffects` towards selected and `fastEffects` away
from it. Whatever else a tab changes about itself, an outlined symbol for a filled one say, it changes at
once.

In a scrolling row the indicator starts with a small step. Compose centres it in the new tab's width
straight away and only then moves it, which shows when the two tabs differ in width. It is copied here.

## Accessibility

The row is a tab bar to VoiceOver and the tabs are its tabs, with the selected one marked as that. The
trait for it arrived with iOS 17 and macOS 14. Before them a tab is a button that may be selected.

A tab is 48pt tall at least, all of it to be pressed. The text and the icon grow with Dynamic Type and
the row grows with them.

## Different from Android

- The tabs are matched by `value`, not by index. A selection that matches none draws no indicator.
- A scrolling row does not hand out its scroll position. Compose takes a `ScrollState`.
- A leading icon tab grows past 48 when its text wraps to three lines. Compose cuts it off.
- On iOS 16 and macOS 13 a tab's symbol fades into its selected one, along with the colour.
