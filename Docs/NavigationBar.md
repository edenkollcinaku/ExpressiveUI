# Navigation bar

The row of top-level destinations across the bottom of a screen, with a pill that settles behind the
current one.

![A navigation bar, light and dark](Images/navigation-bar-overview.png)

```swift
ExpressiveNavigationBar(selection: $tab, items: [
    .init(value: .songs, systemImage: "house", selectedSystemImage: "house.fill", label: "Songs"),
    .init(value: .artists, systemImage: "heart", selectedSystemImage: "heart.fill", label: "Artists"),
    .init(value: .playlists, systemImage: "star", selectedSystemImage: "star.fill", label: "Playlists")
])
```

Material asks for three to five destinations. Two is a segmented control, and past five the bar wants
to become a drawer.

## Placing it

Give it to the screen as a bottom inset, so the content above keeps its own scrolling and nothing has
to be padded by hand:

```swift
content
    .safeAreaInset(edge: .bottom, spacing: 0) {
        ExpressiveNavigationBar(selection: $tab, items: items)
    }
```

The bar measures 80pt of destinations, and its container paints on past that into the bottom safe
area, so the home indicator sits on the bar rather than on the page behind it. That is what Compose's
`windowInsets` parameter does there; here it is the bar's own doing and needs nothing at the call
site.

This is not a `TabView`. It draws the bar and reports the choice; which view that choice shows is
yours, so it composes with `NavigationStack`, a `switch` on an enum, or whatever routing the app
already has.

## Icons

Material draws the current destination's icon filled and the rest outlined. SF Symbols has the same
pair under a `.fill` suffix — but not for every symbol, so the filled one is passed rather than
guessed. Leave `selectedSystemImage` out and the one glyph serves both states.

## Labels

`alwaysShowLabel: false` keeps the label for the current destination only, which is Compose's
parameter of the same name. The icon slides down to the middle of the bar as its label leaves, on
the spatial spring.

An item with no `label` at all gets the no-label layout: the indicator is as tall as it is wide, so
the pill closes into a 64pt circle around the icon. Pass `accessibilityLabel` there — the symbol's
own name is what VoiceOver otherwise falls back to.

## The indicator

Compose fades the indicator in over a 100ms tween. Split across this library's two springs that is a
fade on the effects one, which lands in about a tenth of a second, and a horizontal grow on the
spatial one: the pill arrives from under its own icon rather than sliding over the destination beside
it, which is what the spec's stills show and what keeps two taps in a row from reading as one pill
being dragged.

## Geometry

| Token | Value |
| --- | --- |
| `ContainerHeight` | 80 |
| `IconSize` | 24 |
| `ActiveIndicatorWidth` | 64 |
| `ActiveIndicatorHeight` | 32, or 64 with no label |
| `ActiveIndicatorShape` | corner full |
| `IndicatorToLabelPadding` | 4 |

## Colour

| Part | Current | Other destinations |
| --- | --- | --- |
| Container | `surfaceContainer` | `surfaceContainer` |
| Indicator | `secondaryContainer` | none |
| Icon | `onSecondaryContainer` | `onSurfaceVariant` |
| Label | `onSurface` | `onSurfaceVariant` |

The current destination's label goes to full-strength `onSurface` while its icon goes to
`onSecondaryContainer`: the icon is sitting on the indicator and the label is not.

`NavigationBarDefaults.Elevation` is level 2, which Android spends on a tonal overlay before it
spends it on a shadow. `surfaceContainer` is that overlay already baked into a token, so the bar is
elevated by colour and casts no shadow.

Disabled drops both icon and label to `onSurfaceVariant` at 38%, per item or for the whole bar.
