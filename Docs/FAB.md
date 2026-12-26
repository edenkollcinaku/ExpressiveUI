# Floating action button

Material 3's `FloatingActionButton`, for the one thing a screen is there to do. A button style, so
anything that takes one can be a FAB: a `Button`, a `NavigationLink`, a `ShareLink`.

![The four sizes, in light and dark](Images/fab-overview.png)

```swift
Button("Compose", systemImage: "pencil") { compose() }
    .buttonStyle(.expressiveFAB)

Button("Add", systemImage: "plus") { add() }
    .buttonStyle(.expressiveFAB(.large, color: .tertiaryContainer))
```

Give it a `Label` and it draws the icon and leaves the title to VoiceOver. For a button that shows
its title see [ExtendedFAB.md](ExtendedFAB.md), and for one that opens a list of actions see
[FABMenu.md](FABMenu.md).

## Geometry

| Size | Compose | Container | Corner | Icon |
| --- | --- | --- | --- | --- |
| `.small` | `SmallFloatingActionButton` | 40 | `medium`, 12 | 24 |
| `.baseline` | `FloatingActionButton` | 56 | `large`, 16 | 24 |
| `.medium` | `MediumFloatingActionButton` | 80 | `largeIncreased`, 20 | 28 |
| `.large` | `LargeFloatingActionButton` | 96 | `extraLarge`, 28 | 36 |

The small one still takes up 48x48, so that it can be hit. Material's guidance now prefers the other
three to it.

`FabLargeTokens.IconSize` says 32. Compose calls that incorrect in its own source and draws 36, and so
does this.

All of these are minimums, as Compose's `defaultMinSize` is. A label that is a text rather than an icon
makes the button wider, though a text is better off in an extended FAB.

Corners come out of the theme's scale. Pass `shape:` for something else, such as `Circle()`.

## Colour

![The colours a FAB can take, in light and dark](Images/fab-colors.png)

Name a role and the content follows it, as Compose's `contentColorFor` has it.

| `color:` | Container | Content |
| --- | --- | --- |
| `.primaryContainer`, the default | `primaryContainer` | `onPrimaryContainer` |
| `.secondaryContainer` | `secondaryContainer` | `onSecondaryContainer` |
| `.tertiaryContainer` | `tertiaryContainer` | `onTertiaryContainer` |
| `.primary` | `primary` | `onPrimary` |
| `.secondary` | `secondary` | `onSecondary` |
| `.tertiary` | `tertiary` | `onTertiary` |
| `.surface` | `surface`, tinted | `onSurface` |

`surface` is the page's own colour, so it is tinted with `surfaceTint` by how high the button sits:
10.8% at the default elevation. That is Compose's `surfaceColorAtElevation`.

For another role, or for colours of your own:

```swift
.buttonStyle(.expressiveFAB(color: .role(\.surfaceContainerHigh, content: \.primary)))
.buttonStyle(.expressiveFAB(color: .init(container: brand, content: .white)))
```

Leave `content` out and a role still brings its own. Any other colour says nothing about what is legible
on it, so the content then takes the content colour of whatever the button lies on.

## Elevation

| `elevation:` | Compose | At rest | Pressed | Focused | Hovered |
| --- | --- | --- | --- | --- | --- |
| `.fab`, the default | `elevation()` | 3 | 3 | 3 | 4 |
| `.loweredFAB` | `loweredElevation()` | 1 | 1 | 1 | 2 |
| `.flatFAB` | `bottomAppBarFabElevation()` | 0 | 0 | 0 | 0 |

It is an `ExpressiveStateElevation`, as a card's is, so any other set of heights will do as well:

```swift
.buttonStyle(.expressiveFAB(elevation: .init(.level1, pressed: .level3)))
```

When several states apply at once the latest wins, so pressing a hovered button shows the press and
letting go returns to the hover. A state takes 120ms to come in and 150ms to go, or 120 after a hover.

## Showing and hiding it

```swift
Button("Compose", systemImage: "pencil") { compose() }
    .buttonStyle(.expressiveFAB)
    .expressiveFABVisibility(isAtTop)
```

This is `Modifier.animateFloatingActionButton`. The button shrinks to a fifth of its size towards its
bottom trailing corner on `fastSpatial`, and fades on `fastEffects`, which is quicker. Its space goes
at the end of the fade, and with it any chance of hitting it or hearing it read out. Its state is
kept, which an `if` around it would not do.

`alignment`, `hiddenScale` and the two animations are parameters.

## The toggle

![A medium toggle FAB off and on, in light and dark](Images/fab-toggle.png)

`ExpressiveToggleFAB` is the button of the [FAB menu](FABMenu.md) by itself, for opening something
else.

```swift
ExpressiveToggleFAB(isOn: $isOpen, size: .medium)
    .accessibilityLabel("Tools")
```

Whatever size it starts at, on it is the same round close button: 56 across with a 20pt icon, in
`primary` and `onPrimary`. Size, corner, icon and colour all move by one number on `fastSpatial`, and
the icon changes halfway. The button keeps the space it started with, so nothing around it moves.
`alignment` says which corner of that space it closes down into. A small one has less than 56 to begin
with, and stands out of its space by 8 on every side while it is on. Give it that much room.

Off, it is `primaryContainer` and `onPrimaryContainer`. `colors:` replaces any of the four, and what is in
between is mixed from them:

```swift
ExpressiveToggleFAB(
    isOn: $isOpen,
    colors: ExpressiveToggleFABColors(
        container: colors.tertiaryContainer, icon: colors.onTertiaryContainer,
        checkedContainer: colors.tertiary, checkedIcon: colors.onTertiary
    )
)
```

## Accessibility

A FAB is read as a button, by the title of its label. With a bare `Image` there is no title, so add an
`accessibilityLabel`. The toggle is read as a switch.

Neither the button nor its icon grows with Dynamic Type. Compose measures both in dp, which does not
follow the text size either.

## Differences from Android

- `.disabled(true)` works. Compose's FAB has no disabled state and Material's advice is to hide it
  instead. Here it takes the colours every other disabled button has, `onSurface` at 10% and 38%, and
  loses its shadow.
- The shadow is a little lighter than Android draws it. See [Theme.md](Theme.md).
- Android's ripple has a sparkle in it. This one does not.
