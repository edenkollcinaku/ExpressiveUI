# Short navigation bar

Material 3 Expressive's `ShortNavigationBar`: a navigation bar 64pt high, with a layout for wider
windows.

![A short navigation bar in light and dark](Images/short-navigation-bar-overview.png)

```swift
ExpressiveShortNavigationBar(selection: $tab, items: items)
```

It takes the same items as the [navigation bar](NavigationBar.md) and is placed the same way, as the
bottom inset of the screen. Material recommends it over the taller one.

## Arrangement

![Three destinations sharing the bar, and three in the middle of it](Images/short-navigation-bar-arrangements.png)

On a phone held upright, every destination gets the same share of the bar and has its icon on top. Where
there is more width, the icons go beside the labels and the destinations move to the middle. The two are
separate parameters, and Material uses them together:

```swift
@Environment(\.verticalSizeClass) private var height

ExpressiveShortNavigationBar(
    selection: $tab, items: items,
    arrangement: height == .compact ? .centered : .equalWeight,
    iconPosition: height == .compact ? .leading : .top
)
```

`centered` gives three destinations 60% of the bar and each one more another 10%, so that six have 90%.
More than six fill it. A destination whose label needs more than the others takes it from the space at the
sides, up to an equal share of the bar.

## Geometry

| What | Value | From |
| --- | --- | --- |
| Bar | 64 | `NavigationBarTokens.ContainerHeight` |
| Pill, icon on top | 56 x 32 | `NavigationBarVerticalItemTokens` |
| Pill, icon beside | 40 high | `NavigationBarHorizontalItemTokens.ActiveIndicatorHeight` |
| Its ends to its contents | 16 | `ActiveIndicatorLeadingSpace` |
| Icon | 24 | `IconSize` |
| Bar's edge to pill, icon on top | 6 | `ContainerBetweenSpace` |
| Pill to label, icon on top | 4 | `TopIconIndicatorToLabelPadding` |
| Icon to label, icon beside | 4 | `ItemActiveIndicatorIconLabelSpace` |

An item is as wide as its share and as high as the bar, and all of it can be tapped. With larger text the
bar grows, and the icons stay in line.

## Colour

The colours are the [navigation bar's](NavigationBar.md#colour), but for one: a selected label beside its
icon is on the pill, and `onSecondaryContainer`.

## Motion

The pill widens on `defaultSpatial` and fades in on the same spring. It is a little slower than the taller
bar's. The colours do not fade: they change in the frame a destination is chosen.

## Accessibility

As the [navigation bar](NavigationBar.md#accessibility). Labels are always shown. An item without one
needs an `accessibilityLabel`.

## Different from Android

- A bar has one `iconPosition`. In Compose each item has its own, and Material wants them all alike.
- The icons are SF Symbols, which are not all the same width.
- The ripple has no sparkle, and starts where the finger is.
