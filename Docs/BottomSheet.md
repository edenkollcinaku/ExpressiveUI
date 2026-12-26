# Bottom sheet

Material 3's bottom sheets: one that comes up over the page and is dismissed, and one that is part of
the page and only ever shows more or less of itself. They are Compose's `ModalBottomSheet`,
`BottomSheet` and `BottomSheetScaffold`.

![A modal bottom sheet half open and fully open, in light and dark](Images/bottom-sheet-overview.png)

```swift
@State private var isShowingFilters = false

ResultsList()
    .expressiveBottomSheet(isPresented: $isShowingFilters) {
        Text("Filters").expressiveTextStyle(\.titleLarge).padding(.horizontal, 16)
        FilterList()
    }
```

It is not SwiftUI's `.sheet`. That one is a system card with its own corners, dimming, detents and
spring, none of which can be made Material's. This one covers the window itself, status bar and tab
bar included, so it can be presented from anywhere in the page.

## Positions

| Value | Where |
| --- | --- |
| `.hidden` | Off the bottom of the screen |
| `.partiallyExpanded` | Half the screen, or all of a sheet that is shorter than that |
| `.expanded` | As tall as the content, up to the whole screen |

A sheet opens partially expanded. To open it all the way at once, leave that value out:

```swift
@StateObject private var sheet = ExpressiveSheetState(enabledValues: [.hidden, .expanded])

page.expressiveBottomSheet(isPresented: $isOpen, state: sheet) { … }
```

A `ScrollView` takes all the height it is offered, so a sheet with one in it is as tall as the screen
however little it scrolls. `ViewThatFits(in: .vertical) { list; ScrollView { list } }` gives a sheet
that is only as tall as it needs to be. Compose's lazy column measures its content and does not have
the question.

## Dragging

The sheet can be dragged by any part of it, its handle or not.

- Thrown faster than 125pt a second it goes to the next position that way. Slower, it has to have
  come 56pt from the position behind it, or it goes back. `positionalThreshold` on the state is that
  distance.
- Let go of by a finger that has stopped, it goes to whichever position is nearer.
- It goes one position at a time, however hard the throw.
- Within 125pt of the bottom of the screen a downward throw is slowed, so that a flick on what is
  left of the sheet does not make it vanish.

With a `ScrollView` or a `List` in the sheet, the two share the finger as they do on Android. Upwards
the sheet opens fully before the list scrolls; downwards the list goes back to its top before the
sheet moves. The finger does not have to be lifted in between. A list thrown at its top stops there and
leaves the sheet where it is. A list with `refreshable` keeps the pull at its top for itself.

## Moving it from code

```swift
Button("Done") { Task { await sheet.hide() } }
```

`expand()`, `partialExpand()`, `show()` and `hide()` wait until the sheet has arrived. They return
false if it never did, because a finger caught it or something else sent it elsewhere. What a finger is
holding stays with the finger, as on Android: they return false at once, and the sheet settles by
itself when it is let go of.

`currentValue` is where the sheet last came to rest, `targetValue` where it is going, and `isVisible`
says whether it is nearer to being on the screen than off it.

`confirmValueChange` can refuse a value. A form with unsaved changes can keep its sheet:

```swift
sheet.confirmValueChange = { $0 != .hidden || !form.isDirty }
```

A drag still moves such a sheet, and it comes back when it is let go of.

## Dismissing

A drag to the bottom, a tap on the page behind, the handle, the Escape key and VoiceOver's scrub all
take the sheet off the screen and then set `isPresented` to false. Escape and the scrub stand in for
Android's back gesture, so they take a fully expanded sheet back to half first. Setting `isPresented`
to false yourself sends the sheet off before it is removed.

## A sheet that stays

```swift
ExpressiveBottomSheetScaffold(peekHeight: 128) {
    MapView()
} sheet: {
    Text("Nearby").expressiveTextStyle(\.titleLarge).padding(.horizontal, 16)
    PlaceList()
}
```

![A bottom sheet scaffold, at its peek height and expanded](Images/bottom-sheet-scaffold.png)

The page is never dimmed and stays in use. It reaches down behind the sheet, with the peek height as
a safe area, so that a list on it scrolls clear. `topBar` goes above the page and behind the sheet.
`snackbar` takes an `ExpressiveSnackbarHost`, which rides on the sheet's top edge while the sheet is
partially expanded and lies over it otherwise.

Give the state `.hidden` among its values for a sheet that can be put away altogether.

`ExpressiveBottomSheet` is the sheet by itself: no scrim, no window of its own, drawn over whatever it
is placed on. The Escape key and the scrub put it away as they do a modal one, unless
`dismissesOnEscape` is false.

## The handle

![The sheet's drag handle, and the vertical one at rest and held](Images/drag-handle.png)

The bar at the top is an `ExpressiveSheetDragHandle`. It is also a button, for anyone who cannot drag:
it expands a sheet that is half open and dismisses one that is fully open. Held, it says its name in a
tooltip. Pass an `EmptyView` for a sheet without one.

`ExpressiveVerticalDragHandle` is its relative for the edge between two panes. It draws itself and
says nothing about the panes, so the page adds the gesture:

```swift
@GestureState private var isDragged = false

ExpressiveVerticalDragHandle(isDragged: isDragged)
    .gesture(
        DragGesture(coordinateSpace: .global)
            .updating($isDragged) { _, isDragged, _ in isDragged = true }
            .onChanged { width = start + $0.translation.width }
    )
```

| | Size | Shape | Colour |
| --- | --- | --- | --- |
| At rest | 4 x 48 | full | `outline` |
| Pressed, dragged | 12 x 52 | medium, 12 | `onSurface` |

The change is a snap on Android and is one here. `sizes:`, `shapes:` and `colors:` each take a value for
the handle at rest, pressed and dragged. What you leave out stays as in the table.

```swift
ExpressiveVerticalDragHandle(
    isDragged: isDragged,
    sizes: ExpressiveDragHandleSizes(draggedSize: CGSize(width: 16, height: 64)),
    colors: ExpressiveDragHandleColors(draggedColor: colors.primary),
    shapes: ExpressiveDragHandleShapes(draggedShape: ExpressiveCornerShape(8))
)
```

## Geometry

| Token | Value |
| --- | --- |
| `BottomSheetDefaults.SheetMaxWidth` | 640, centred |
| `DockedContainerShape` | extra large at the top, 28 |
| `DockedDragHandleWidth` / `Height` | 32 x 4 |
| `DragHandleVerticalPadding` | 22 above and below |
| `BottomSheetDefaults.SheetPeekHeight` | 56, measured from the bottom of the screen |

## Colour

| Part | Role |
| --- | --- |
| Container | `surfaceContainerLow` |
| Content | `onSurface` |
| Handle | `onSurfaceVariant` |
| Scrim | `scrim` at 32% |

A modal sheet casts no shadow. The one in a scaffold is at level 1, as on Android, which is a line
along its top edge.

## Motion

The sheet comes in, expands and settles on the default spatial spring, and goes out and down to half
on the fast effects one. Told to go somewhere it overshoots a little; let go of, it stops dead where
it is going. The scrim fades on the default effects spring. None of it is a SwiftUI animation: the
sheet is moved frame by frame, so a finger can take hold of it on the way and a movement cut short
passes its speed to the next.

## Accessibility

The handle is a button named *Drag handle*, with *Expand*, *Collapse* and *Dismiss bottom sheet* as
actions when there is something for them to do. The [scrim](Scrim.md) is a button named *Close sheet*,
unless `dismissesOnScrimTap` is false and there is nothing for it to do.
VoiceOver stays in a modal sheet while it is up, and cannot reach one that is hidden. The strings are
Compose's own and can be replaced with `labels`.

## Different from Android

- Setting `isPresented` to false animates the sheet away. Compose takes a sheet that leaves the
  composition off the screen at once, and asks the caller to `hide()` it first.
- A scaffold's sheet keeps its handle clear of the status bar when it is fully expanded, and its
  content and the snackbar clear of the home indicator. Compose leaves both to the caller, and on an iPhone the handle
  would be behind the camera.
- Android shrinks the sheet as the finger that swipes back moves. iOS has no gesture that says how far
  a dismissal has come, so there is nothing to follow.
