# Menu

Material 3 Expressive's segmented menu: a stack of groups, each group a card, each item a chip inside
it, with the corners of both runs round at the ends and nearly square in the middle.

![A segmented menu with two groups, in light and dark](Images/menu-overview.png)

```swift
Button("Options") { showingMenu = true }
    .buttonStyle(.expressive(.tonal))
    .expressiveMenu(isPresented: $showingMenu, groups: [
        .init("Modification", items: [
            .init("Edit", systemImage: "pencil", supportingText: "Edit mode", isOn: $editing),
            .init("Settings", systemImage: "gearshape") { openSettings() }
        ]),
        .init("Navigation", items: [
            .init("Home", trailingSystemImage: "house") { goHome() }
        ])
    ])
```

`ExpressiveMenu(groups:)` is the same menu as an ordinary view, for a page or a panel of your own. The
older menu, one card with rows from edge to edge, is [`ExpressiveDropdownMenu`](DropdownMenu.md).

## Items

The initialiser you call picks the kind:

| This | Compose | What it does |
| --- | --- | --- |
| `.init(_:action:)` | `DropdownMenuItem` | Runs an action. |
| `.init(_:isOn:)` | `CheckableDropdownMenuItem` | Turns something on and off. |
| `.init(_:isSelected:action:)` | `SelectableDropdownMenuItem` | Is one choice of several. |
| `.init(_:submenu:)` | `DropdownMenuPopup` in an item | Opens another menu beside itself. |
| `.divider` | `HorizontalDivider` | Draws a rule. |
| `.custom { }` | any content | Draws a view of yours, as wide as the menu. |

An item takes a `systemImage`, a `supportingText` under its label, and a `trailingText` and a
`trailingSystemImage` at the far edge. `checkedSystemImage` and `checkedTrailingSystemImage` stand in
for the two icons while the item is on.

An item that can be on and has no icon shows a checkmark while it is. The checkmark opens sideways and
pushes the label along. The 8 beside it is there all the time, as in Compose, so the label of such an
item starts 8 further in. `showsCheckmark: false` does without both.

Strings are `LocalizedStringKey`. For text that is only known at run time, or for a view, use a slot:

```swift
ExpressiveMenuItem("", systemImage: "person") { open(person) }
    .labelContent { Text(verbatim: person.name) }
    .trailingContent { ExpressiveBadge(person.unread) }
```

`leadingContent`, `checkedLeadingContent`, `supportingContent` and, on a group, `labelContent` are the
others.

### What closes the menu

An action and a choice close it. A checkable item leaves it open, so that two can be ticked in one
visit. In Compose every `onClick` decides for itself; here it is `dismissesMenu:`.

## Submenus

![A submenu open beside its item, in light and dark](Images/menu-submenu.png)

```swift
.init("Align", systemImage: "text.alignleft", submenu: [
    ExpressiveMenuGroup(items: alignments.map { … })
])
```

A submenu opens after its item, with its top at the item's, or before it if there is no room. A press
opens it, and so does a pointer resting on the item, which keeps its hover tint while the pointer is in
the submenu. Pressing another item closes it, and a touch outside both menus closes both. Choosing
something in it closes both as well, unless the item says `dismissesMenu: false`.

One submenu is open at a time. In Compose's sample every item looks after its own, so there a pointer
can open a second over one that was pressed.

## Presenting it

| Parameter | |
| --- | --- |
| `anchorPosition` | `.below`, `.above`, `.leading`, `.trailing`, `.left`, `.right`, or `.custom(x:y:)` |
| `offset` | Moves the menu from there. The width counts from the leading edge. |
| `elevation` | How far each group floats. |
| `colors` | `.standard`, `.vibrant`, or your own. |
| `width` | Nil is as wide as the widest item. |

A position is a list of places to try, as Compose's `MenuAnchorPosition` is. `.below` tries under the
view with leading edges in line, then with trailing edges in line, then over the view, then across its
top edge. The first place that keeps the menu 48 (`MenuVerticalMargin`) from the top and bottom of the
window and 8 (`MenuHorizontalMargin`) from the sides is the one. If none does, the menu goes to the
nearer edge and stops at the margin.

A menu that is taller than the window has its margins too, up to the bars, and scrolls.

A touch outside closes the menu as soon as it lands and does nothing else. So do Escape and VoiceOver's
two-finger scrub.

To put something under the groups, pass views instead. They are stacked with nothing between them, all
as wide as the widest, and scroll together:

```swift
.expressiveMenu(isPresented: $showingMenu) {
    ExpressiveMenu(groups: groups)
    ReactionBar()
}
```

## The corner rule, twice

![The four radii: group ends 16pt, group seam 8pt, item ends 12pt, item seam 4pt](Images/menu-anatomy.png)

A run of groups, or of items inside a group, keeps its outer radius where it faces the outside and
takes a smaller one where it faces a sibling. Compose spells that out as eight cached shapes picked by
`MenuDefaults.groupShape(index:count:)` and `itemShape(index:count:)`.

| Run | Ends | Seam | On its own |
| --- | --- | --- | --- |
| Groups | 16 (`CornerLarge`) | 8 (`CornerSmall`) | 16 |
| Items | 12 (`CornerMedium`) | 4 (`CornerExtraSmall`) | 4 (`ItemShape`) |

An item that is on leaves the run: it is 12 on all four corners wherever it sits, `ItemSelectedShape`.
A group that a pointer has been over and left is 8 on all four, `InactiveContainerShape`.

Dividers and custom views do not count towards the run.

## Geometry

| Token or constant | Value |
| --- | --- |
| `SegmentedMenuTokens.Item` | 44 high, in a slot of 48 |
| With supporting text | 64 high, in a slot of 68 |
| `DropdownMenuSelectableItemPadding` | 4 either side of an item |
| `DropdownMenuSelectableItemContentPadding` | 12 |
| `DropdownMenuItemHorizontalArrangement` | 8 between icon, label and trailing content |
| `ItemLeadingIconSize` / `ItemTrailingIconSize` | 20 |
| `DropdownMenuItemDefaultMinWidth` / `MaxWidth` | 112 to 280, so a menu is 120 to 288 wide |
| `DropdownMenuGroupDefaultMinHeight` | 32 for a group's label |
| `DropdownMenuGroupLabelHorizontalPadding` | 12 leading, 4 trailing |
| `HorizontalDividerPadding` | 12 at the sides, 2 above and below |
| `DropdownMenuGroupVerticalPadding` | 2 inside a group, top and bottom |
| `GroupSpacing` | 2 between groups |

Every group is as wide as the widest item of the whole menu. A longer label wraps.

## Colour

![The standard and vibrant colours, in light and dark](Images/menu-colors.png)

| Part | Standard | Vibrant |
| --- | --- | --- |
| Group | `surfaceContainerLow` | `tertiaryContainer` |
| Label, supporting text, group label | `onSurface` | `onTertiaryContainer` |
| Icons and trailing text | `onSurfaceVariant` | `onTertiaryContainer` |
| Item that is on | `tertiaryContainer` | `tertiary` |
| Everything on it | `onTertiaryContainer` | `onTertiary` |
| Disabled | `onSurface` at 38% | `onTertiaryContainer` at 38% |
| Divider | `outlineVariant` | `outlineVariant` |

A disabled item that is on is not filled.

Selection uses the third accent rather than `primary`. A menu is usually opened by something that is
already the accent, and Material does not want the two competing. Vibrant is for a menu that should
stand out, and it wears off if every menu does.

`ExpressiveMenuColors` has a field for each part, and nil takes it from the theme. It can be given to a
menu, a group (`group.colors`) or one item (`item.colors`):

```swift
var delete = ExpressiveMenuItem("Delete", systemImage: "trash") { delete() }
delete.colors = .init(text: colors.error, leadingIcon: colors.error)
```

Groups also take an `elevation`, a `shape`, an `inactiveShape`, a `contentPadding` and a
`borderColor`; items a `shape`, a `checkedShape` and a `contentPadding`.

## Elevation

Each group is at level 2, `MenuTokens.ContainerElevation`. The menu itself paints nothing, so the gap
between two groups is a gap, with whatever is behind the menu showing through it and a little of both
shadows in it. `elevation: .level0` takes the shadows away.

## Motion

| What | Spring |
| --- | --- |
| Scale, 0.8 to 1, out of the point nearest the view it opens from | `fastSpatial` |
| Fade | `fastEffects` |
| An item's corners | `fastSpatial` |
| An item's fill | `fastEffects` |
| The checkmark's width, inside the item | `fastSpatial` |
| The checkmark's fade | `fastEffects` |
| A group's corners | `fastSpatial` |

Closing is the same backwards. Text and icons change colour at once, as they do in Compose, and a menu
whose widest item gets a checkmark is wider at once.

## Accessibility

Actions are buttons, checkable items are toggles, and selectable items are buttons with the selected
trait. The label, supporting text and trailing text are read as one element. Icons given by name are not
read; a view in a slot is, unless it is hidden with `accessibilityHidden(_:)`. While a menu is open
VoiceOver stays inside it, and inside a submenu while one is.

Heights are minimums, so a menu grows with Dynamic Type, and scrolls when it no longer fits.

## Where it differs from Android

- `.left` and `.right` keep their side in a right-to-left layout. Compose says its own do, but they
  change over.
- Android's margins are measured inside the system bars. An iPhone's window runs under them, so the
  larger of the margin and the bar counts.
- A label that is too long wraps before it touches the trailing content. In Compose's segmented menu it
  squeezes the trailing content to nothing.
- There is no parameter for the space between the parts of an item, for tonal elevation or for the
  popup's own properties.
- Moving through the items with the arrow keys needs Full Keyboard Access, or Keyboard Navigation on a
  Mac.
