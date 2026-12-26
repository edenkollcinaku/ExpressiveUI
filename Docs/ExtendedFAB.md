# Extended floating action button

A [FAB](FAB.md) with room to say what it does. Material 3's `ExtendedFloatingActionButton`.

![The four sizes with an icon and without, in light and dark](Images/extended-fab-overview.png)

```swift
Button("Compose", systemImage: "pencil") { compose() }
    .buttonStyle(.expressiveExtendedFAB)

Button("Reroute") { reroute() }
    .buttonStyle(.expressiveExtendedFAB(.medium))
```

Give it a `Label` for an icon and a text, or a plain title for a text alone. Any other views are put in a
row, but only a `Label` can collapse.

## Collapsing it

![An extended FAB expanded and collapsed, in light and dark](Images/extended-fab-collapsed.png)

```swift
Button("Compose", systemImage: "pencil") { compose() }
    .buttonStyle(.expressiveExtendedFAB(isExpanded: isAtTop))
```

Collapsed, it is the plain FAB of the same height. `isExpanded` has no effect on a text alone, which
would leave nothing to show.

## Geometry

| | `.small` | `.medium` | `.large` | `.baseline` |
| --- | --- | --- | --- | --- |
| Height | 56 | 80 | 96 | 56 |
| Corner | `large`, 16 | `largeIncreased`, 20 | `extraLarge`, 28 | `large`, 16 |
| Text | `titleMedium` | `titleLarge` | `headlineSmall` | `labelLarge` |
| Icon | 24 | 28 | 36 | 24 |
| Before the icon | 16 | 26 | 28 | 16 |
| Between icon and text | 8 | 12 | 16 | 12 |
| After the text | 16 | 26 | 28 | 20 |
| Around a text alone | 16 | 26 | 28 | 20 |
| Least width | 56 | 80 | 96 | 80 |

The names run a step ahead of the plain FAB's: the small extended button is as tall as the baseline
FAB. `.baseline` is the button from before Expressive, for an app that has not moved on from it.

`ExtendedFabMediumTokens.IconLabelSpace` and the large one's say 16 and 20. Compose calls both
incorrect in its own source and uses 12 and 16, and so does this.

Colours, elevation and `shape:` are the plain FAB's. See [FAB.md](FAB.md).

## Motion

The width goes from one end to the other on `fastSpatial` and the text fades on `fastEffects`, so the
text is gone before the button has finished closing. Nothing in the button is squeezed. The text keeps
its own width and the edge of the container passes over it. The spring overshoots both ways: closing,
a small button dips to about 47 before it settles at 56.

The baseline size moves as Compose's older code has it, which is a different motion and not just a
different speed. It drops its padding in one frame, then closes on `defaultSpatial`. The icon jumps to
the edge as it starts and drifts back to the middle. Opening, it is 80 wide from the first frame.

Both run whatever changes `isExpanded`, with or without `withAnimation`.

## Accessibility

The title is the button's name whether or not there is room for it on screen.

Heights are minimums. The button grows with Dynamic Type, and a title that is too long for the screen
wraps.

## Differences from Android

- The same as for the [plain FAB](FAB.md): it can be disabled, its shadow is a little lighter, and its
  ripple has no sparkle.
- When a title with an icon has to wrap, Compose lays the button out as wide as the title would be on
  one line, and the icon ends up cut off at the edge. Here the icon stays where it belongs.
