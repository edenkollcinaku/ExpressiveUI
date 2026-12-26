# FAB menu

A floating action button that opens into a column of labelled actions. Material 3's
`FloatingActionButtonMenu`, and one view rather than a FAB you wire to a menu yourself: the two halves
share the state that makes it a menu.

![The FAB menu closed and open, in light and dark](Images/fab-menu-overview.png)

```swift
ExpressiveFABMenu(
    items: [
        .init(systemImage: "square.and.pencil", label: "Note") { compose(.note) },
        .init(systemImage: "camera", label: "Photo") { compose(.photo) }
    ]
)
```

Put it in an overlay pinned to the bottom trailing corner. Closed, it is the size of its FAB. It grows
upwards from there, so it never asks for the space its open state needs.

```swift
content
    .overlay(alignment: .bottomTrailing) {
        ExpressiveFABMenu(items: items)
            .padding(16)
    }
```

## Anatomy

![The parts of the FAB menu: FAB, menu item, item icon, item label](Images/fab-menu-anatomy.png)

1. **FAB**: any size of [FAB](FAB.md) closed. Open, it is a round close button.
2. **Menu item**: a 56pt pill as wide as its label.
3. **Item icon**: 24pt, before the label.
4. **Item label**: a `LocalizedStringKey`, so a literal at the call site is translated for free.

For a label that is only known at run time, or an icon that is not a symbol, an item also takes a
`Text` and a view:

```swift
ExpressiveFABMenuItem(label: Text(verbatim: account.name), action: { open(account) }) {
    Image("avatar").resizable()
}
```

## Geometry

| Part | Token | Value |
| --- | --- | --- |
| Item height, and least width | `ListItemContainerHeight` | 56 |
| Item corner | `ListItemContainerShape` | `full` |
| Before the icon, after the label | `ListItemLeadingSpace`, `ListItemTrailingSpace` | 24 |
| Icon | `ListItemIconSize` | 24 |
| Between icon and label | `ListItemIconLabelSpace` | 8 |
| Label | `titleMedium` | 16 |
| Between items | `ListItemBetweenSpace` | 4 |
| Between the last item and the FAB | `CloseButtonBetweenSpace` | 8 |
| FAB, open | `CloseButtonContainerHeight` | 56 |
| FAB icon, open | `CloseButtonIconSize` | 20 |

`size:` is the FAB's size while closed. A medium or large one closes down to 56 at the top of its own
space, on the side of `alignment:`, which is also the side the items line up on. A small one stands out of
its space by 8 on every side while the menu is open.

A label that wraps makes its item as wide as the longest line.

## Colour

| Part | Closed | Open |
| --- | --- | --- |
| FAB container | `primaryContainer` | `primary` |
| FAB icon | `onPrimaryContainer` | `onPrimary` |
| Item container | | `primaryContainer` |
| Item icon and label | | `onPrimaryContainer` |

The FAB trades places with its items. Closed it is as quiet as they are, and open it is the one that
stands out, because by then it is the way back. Only the FAB has a shadow.

`colors:` changes the FAB's, and `containerColor` and `contentColor` an item's.

## Motion

The FAB's size, corner, icon and colour move by one number on `fastSpatial`, and the icon changes
halfway.

The items come out one at a time from the FAB up, and go back from the top down. How many show is
itself a number on a spring, `slowEffects`, so a long menu takes about as long as a short one. The
first two at the top come together: the spring counts as finished once it is within one item of the
end.

Each item opens from the edge it is aligned to. Its width is on `fastSpatial` and it fades on
`fastEffects`. The label keeps its size throughout and the pill opens over it.

## Behaviour

Choosing an item closes the menu first and then runs its action, so a sheet or a navigation push never
animates on top of a menu that is still open.

A menu that is taller than its space scrolls, from the top, with the FAB lying over its last item.
There is enough room at the end to bring that item clear of the FAB.

Closed, the items cannot be hit and are not read out.

## Controlling it

Pass `isOpen` when something outside the menu has to close it, such as a tab change or a sheet:

```swift
ExpressiveFABMenu(isOpen: $menuOpen, items: items)
```

It moves the same way whatever changes the binding, with or without `withAnimation`. Without a binding
the menu owns its own state, which is what a screen with one FAB wants.

## Accessibility

The FAB is read first and then the items from the top. The last item has an action that closes the
menu, because by then the button that does is as far away as it gets. VoiceOver's escape gesture closes
it too, and while the menu is closed goes back from the screen as it does anywhere else.

The FAB's name changes with its state, and both names are parameters:

```swift
ExpressiveFABMenu(
    accessibilityLabel: "Add",
    closeAccessibilityLabel: "Close add menu",
    items: items
)
```

With a keyboard, Tab or the down arrow goes from the FAB to the top item, and Shift-Tab or the up arrow
goes back from it. Escape closes the menu. The arrows and Tab need iOS 17 or macOS 14.

Labels wrap and items grow with Dynamic Type.

## Differences from Android

- Compose builds a 16dp margin into the menu. Here the space around it is yours to give, so that the
  menu's size is the size of what it draws.
- Compose leaves it to the call site to close the menu when an item is chosen. Here the menu does it.
- Android's sample hangs a tooltip on the FAB. There is none here.
