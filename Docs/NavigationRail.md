# Navigation rail

The top-level destinations of a wide window, down its leading side. There are three:

| Rail | Compose | Use it for |
| --- | --- | --- |
| `ExpressiveWideNavigationRail` | `WideNavigationRail` | A rail that can open beside the page |
| `ExpressiveModalWideNavigationRail` | `ModalWideNavigationRail` | One that opens over the page |
| `ExpressiveNavigationRail` | `NavigationRail` | Material's older rail, which stays narrow |

All three take the items of a [navigation bar](NavigationBar.md), so an app that shows a bar on a phone and
a rail on an iPad has one list of destinations.

## Wide rail

![A wide rail closed, and the same one open](Images/navigation-rail-wide.png)

```swift
@StateObject private var rail = ExpressiveWideNavigationRailState()

HStack(spacing: 0) {
    ExpressiveWideNavigationRail(state: rail, selection: $tab, items: items) {
        Button("Menu", systemImage: "line.3.horizontal") { Task { await rail.toggle() } }
            .buttonStyle(.expressiveIcon)
            .padding(.leading, 24)
    }
    page
}
```

Closed it is 96pt wide with the labels under the icons. Open it is 220pt with the labels beside them, or as
wide as its widest destination up to 360. The page gets what is left.

The closure is the header: a menu button, a floating action button, a logo. It is laid out from the
rail's leading edge with no padding, so that it can line up with the icons. 24 does that for an icon button
and 20 for a floating action button.

`arrangement` puts the destinations below the header, in the middle of the rail or at its bottom.

A rail that never opens needs no state: `ExpressiveWideNavigationRail(selection: $tab, items: items)`.

### Opening it

`expand()`, `collapse()` and `toggle()` wait until the rail has arrived, and return false if it was sent
back on the way. `snap(to:)` goes there without moving.

`targetValue` says where the rail is going, and changes at once. Use it for what changes along with the
rail:

```swift
Button("Write", systemImage: "pencil", action: write)
    .buttonStyle(.expressiveExtendedFAB(isExpanded: rail.targetValue == .expanded))
    .padding(.leading, 20)
```

`currentValue` is `expanded` only once the rail is fully open.

## Modal rail

![A modal rail open over a page, in light and dark](Images/navigation-rail-modal.png)

```swift
HStack(spacing: 0) {
    ExpressiveModalWideNavigationRail(state: rail, selection: $tab, items: items) { menuButton }
    page
}
```

Closed it is a wide rail like any other. It opens over everything on the screen and dims it, and the page
keeps its layout. A tap on the page closes it. So do the Escape key and VoiceOver's two-finger scrub,
unless `dismissesOnEscape` is false.

With `hidesOnCollapse` there is nothing beside the page while the rail is closed. It comes in from the
leading edge, and a finger can push it back out:

```swift
ExpressiveModalWideNavigationRail(state: rail, selection: $tab, items: items, hidesOnCollapse: true)
```

Let go of past the half way point, it closes. So does one that is thrown at more than 125pt a second.

Choosing a destination does not close the rail. Call `collapse()` where you change the page if it should.

## Narrow rail

![A navigation rail in light and dark](Images/navigation-rail-overview.png)

```swift
ExpressiveNavigationRail(selection: $tab, items: items) {
    Button("Menu", systemImage: "line.3.horizontal", action: openMenu)
        .buttonStyle(.expressiveIcon)
    Button("Write", systemImage: "pencil", action: write)
        .buttonStyle(.expressiveFAB)
}
```

It is 80pt wide, and its header is centred. `alwaysShowLabel: false` keeps the label for the current
destination. Material recommends the wide rail for a new app.

## Your own items

Badges, custom icons, items without a label and `onReselect` are as in the
[navigation bar](NavigationBar.md#items). An item without a label has a circle behind it in a rail, 56pt
across.

A rail is as high as the space it is given, and does not scroll. Its container goes on into the safe area
above, below and at its leading side.

## Geometry

| Wide rail | Closed | Open | From |
| --- | --- | --- | --- |
| Width | 96 | 220 to 360 | `NavigationRailCollapsedTokens`, `NavigationRailExpandedTokens` |
| Above the header | 44 | 44 | `TopSpace` |
| Header to the first item | 40 | 40 | `HeaderSpaceMinimum` |
| Item, at least | 64 high | 48 high | `TopIconItemMinHeight`, the touch target |
| Between items | 4 | 0 | `ItemVerticalSpace` |
| Pill | 56 x 32 | 56 high | `NavigationRailVerticalItemTokens`, `…HorizontalItemTokens` |
| Rail's edge to pill | 20 | 20 | `WNRItemHorizontalPadding` |
| Pill's ends to its contents | 16 | 16 | `FullWidthLeadingSpace` |
| Icon to label | 4, under the pill | 8 | `IconLabelSpace` |
| Label | `labelMedium` | `labelLarge` | `LabelTextFont` |

`indicatorPadding` changes the space in the pill, `contentPadding` that around the header and the items.

| Narrow rail | Value | From |
| --- | --- | --- |
| Width | 80 | `NarrowContainerWidth` |
| Item | 56 high | `NavigationRailItemHeight` |
| Between items, and at the top | 4 | `NavigationRailVerticalPadding` |
| Under the header | 16 | `NavigationRailHeaderPadding` and the space on either side of it |
| Pill | 56 x 32 | `NavigationRailVerticalItemTokens` |

## Colour

| Part | Colour |
| --- | --- |
| Container | `surface` |
| Container of an open modal rail | `surfaceContainer`, with the large corner |
| Scrim | `scrim`, 32% |

The items have the colours of the [navigation bar's](NavigationBar.md#colour). A selected label beside its
icon is `onSecondaryContainer`, because it is on the pill. No rail has a shadow, the modal one included:
Compose draws none.

`ExpressiveWideNavigationRailColors` and `ExpressiveNavigationItemColors` replace any of them.

## Motion

A rail opens on `defaultSpatial`: its width, the room between the items, and in each item the pill, the
icon and the item's height. The label does not travel. It fades out under the icon and in beside it, and
is invisible half way, where it changes places.

The pill of a newly chosen destination grows from its leading edge in a wide rail and from its middle in a
narrow one.

A modal rail is quicker. The items are off at once, and the container and the scrim follow a few hundredths
of a second later, the width on `fastSpatial`. As it closes, the rail over the page is taken away when the
scrim has gone, and the items finish in the rail beside the page.

## Accessibility

VoiceOver reads the destinations as the tabs of one bar, as it does in the
[navigation bar](NavigationBar.md#accessibility). What is in the header is not counted among them.
An open modal rail is called "Navigation rail", and the page behind it is a button called "Close rail".
`ExpressiveModalNavigationRailLabels` replaces both.

Say in the menu button's `accessibilityValue` whether the rail is open.

## Different from Android

- `snap(to:)` does not move the rail. Compose's `snapTo` changes the state at once, and its rail animates
  to it all the same.
- A rail that is open from the start has the smaller labels when it closes, as any other. In Compose they
  keep the larger ones.
- A modal rail that is open from the start is seen closed for a moment, until the layer above the page is
  there. Compose has its dialog up on the first frame.
- A rail tells its items whether it is open. In Compose every item is passed `railExpanded`.
- A label too long for an open rail wraps inside its pill. Compose lets the pill run out of the rail.
- There is no predictive back gesture to shrink the modal rail with.
- The icons are SF Symbols, and the ripple has no sparkle.
