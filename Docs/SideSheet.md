# Side sheet

A panel along the trailing edge for what goes with the page: filters, details, a list to pick from.
Compose has none, so this one is drawn from Material's specification and moves as Compose's drawers
do.

![A modal side sheet and a standard one](Images/side-sheet-overview.png)

```swift
Gallery()
    .expressiveSideSheet("Filters", isPresented: $isFiltering) {
        FilterList()
    } actions: {
        Button("Apply", action: apply).buttonStyle(.expressive(.filled))
        Button("Reset", action: reset).buttonStyle(.expressive(.outlined))
    }
```

## Two kinds

A `.modal` sheet covers the page, which is dimmed until the sheet is dealt with. It is dragged back to
the edge, closed with its button, a tap on the page, or the Escape key.

A `.standard` sheet stands beside the page, which gives up the width and stays in use. Put the modifier
on the part of the screen that should make room.

`isDetached` lifts either off the edges of the screen by 16pt and rounds all of its corners.

`onBack` adds a back button before the headline, for a sheet with more than one step.

## Geometry

| Part | Value |
| --- | --- |
| Width | 256, and 400 at most |
| Corners, modal | large on the page's side, 16 |
| Corners, detached | large all round |
| Margin, detached | 16 |
| Padding | 24, and 16 before a leading icon |
| Between the parts of the header | 12 |
| Actions | 16 above, 24 below, from the leading side |

Actions that do not fit in a row, as with large text, go under each other.

The paddings are to the icons themselves. Each is in the middle of 48pt that can be touched.

## Colour

| Part | Standard | Modal |
| --- | --- | --- |
| Container | `surface` | `surfaceContainerLow` |
| Headline, icons | `onSurfaceVariant` | `onSurfaceVariant` |
| Divider | `outlineVariant`, along the page | `outlineVariant`, above the actions |
| Elevation | level 0 | level 1 |

The divider is optional. A standard sheet has one unless told otherwise, because it is the same colour
as the page. A modal one does not.

## Motion

In on the default spatial spring, out on the fast effects one. A modal sheet that is dragged follows
the thresholds of a [navigation drawer](NavigationDrawer.md), and its scrim follows the finger.

## Accessibility

The sheet is a container with the headline's name, and the headline is a header. VoiceOver stays in a
modal sheet while it is open, and its scrub closes it.

The buttons are named *Close* and *Back*, and the page behind a modal sheet *Close sheet*.
`labels: ExpressiveSideSheetLabels(close: "Close filters")` replaces any of them, and looks its strings up
in your app's translations.
