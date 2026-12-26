# Dropdown menu

Material's baseline `DropdownMenu`: one card, with rows that run from edge to edge of it. It is what
opens behind the three dots of most Android apps.

![A dropdown menu with a disabled item, a divider and trailing text, in light and dark](Images/dropdown-menu-overview.png)

```swift
Button { showingMenu = true } label: { Image(systemName: "ellipsis") }
    .expressiveDropdownMenu(isPresented: $showingMenu, items: [
        .init("Edit", systemImage: "pencil") { edit() },
        .init("Settings", systemImage: "gearshape") { openSettings() },
        .divider,
        .init("Send feedback", systemImage: "envelope", trailingText: "F11") { sendFeedback() }
    ])
```

`ExpressiveDropdownMenu(items:)` is the same menu as an ordinary view.

Its items are the ones of the segmented [menu](Menu.md), with the same slots, the same submenus and the
same rules about what closes it. Checkable and selectable items are drawn as chips here too, in the
colour of a segmented group, because that is what Compose draws for them wherever they are put.

## Presenting it

It opens under the view with leading edges in line, and gives way at the edges of the window as the
segmented menu does, except that it may touch the sides. `offset` moves it from there.

A menu taller than the window scrolls, with the 8 above and below the items staying where it is.
`initialItem` is the item to have in view to begin with, which is how a long list opens at the current
choice. It takes the place of Compose's `scrollState`, and where the menu has been scrolled to since
cannot be read.

`width` makes the menu that wide whatever is in it.

## Geometry

| Token or constant | Value |
| --- | --- |
| `MenuTokens.ContainerShape` | 4 (`CornerExtraSmall`) |
| `DropdownMenuVerticalPadding` | 8 above and below the items |
| `MenuListItemContainerHeight` | 48 |
| `DropdownMenuItemContentPadding` | 12 at the sides |
| `DropdownMenuItemHorizontalPadding` | 12 between icon, label and trailing content |
| `ItemLeadingIconSize` / `ItemTrailingIconSize` | 24 |
| `DropdownMenuItemDefaultMinWidth` / `MaxWidth` | 112 to 280 |

## Colour

| Part | Colour |
| --- | --- |
| Card | `surfaceContainer`, at level 2 |
| Checkable or selectable item that is off | `surfaceContainerLow` |
| One that is on | `tertiaryContainer`, with `onTertiaryContainer` on it |
| Label | `onSurface` |
| Icons and trailing text | `onSurfaceVariant` |
| Disabled | `onSurface` at 38% |
| Divider | `outlineVariant`, from edge to edge |

`ExpressiveMenuColors` changes any of them, for the menu or for one item. A card with a `container` of
its own shows through the items that are off. The modifier also takes a `shape`, a `borderColor` and a
`borderWidth`.

## Motion and accessibility

As the segmented [menu](Menu.md#motion)'s.
