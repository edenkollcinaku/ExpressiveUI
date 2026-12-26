# Navigation drawer

Material 3's navigation drawers: a list of destinations along the leading edge, over the page, beside
it when wanted, or always there. They are Compose's `ModalNavigationDrawer`,
`DismissibleNavigationDrawer` and `PermanentNavigationDrawer`.

![A modal navigation drawer open, in light and dark](Images/navigation-drawer-overview.png)

```swift
@StateObject private var drawer = ExpressiveDrawerState()

ExpressiveModalNavigationDrawer(state: drawer) {
    InboxScreen(onMenu: { Task { await drawer.open() } })
} drawer: {
    ExpressiveDrawerSheet {
        ForEach(mailboxes) { mailbox in
            ExpressiveNavigationDrawerItem(mailbox.title, systemImage: mailbox.symbol, isSelected: mailbox == current) {
                current = mailbox
                Task { await drawer.close() }
            }
            .padding(.horizontal, 12)
        }
    }
}
```

Put it around the whole screen, navigation bar and all. It covers what is inside it and nothing else.

## Three kinds

| | The page | Use it on |
| --- | --- | --- |
| `ExpressiveModalNavigationDrawer` | Dimmed, underneath | A phone |
| `ExpressiveDismissibleNavigationDrawer` | Pushed aside, its width unchanged | A tablet, when there is not always room |
| `ExpressivePermanentNavigationDrawer` | Beside it, narrower | A large tablet, a Mac |

![A dismissible and a permanent drawer](Images/navigation-drawer-kinds.png)

`ExpressiveDrawerSheet` is the surface in all three. The drawer it is in decides its colour and
corners, so changing the kind does not mean changing the contents.

## Opening and closing

A drag towards the page anywhere on it opens the drawer, and one back closes it. It does not have to
start at the edge.

- Thrown faster than 400pt a second it goes that way.
- Slower, it has to have come half of its width.

`drawer.open()` and `drawer.close()` wait until the drawer has arrived, and return false if a finger
caught it on the way or is holding it already. `snap(to:)` moves it without a movement. A tap on the
dimmed page, the Escape key and VoiceOver's scrub close it, and `confirmValueChange` can refuse.

What is on the page comes first, as on Android. A horizontal scroll view and a slider keep the drags
that start on them, and so does a row with `swipeActions` in the direction it has any. The system's own
swipe back from the edge of the screen goes before the drawer too.

## Items

![Drawer items: selected, not selected, with a badge, without an icon](Images/navigation-drawer-items.png)

```swift
ExpressiveNavigationDrawerItem("Inbox", systemImage: "tray", selectedSystemImage: "tray.fill", badge: "24", isSelected: true) {
    open(.inbox)
}
```

`label:`, `icon:` and `badge:` take views where a symbol and a string are not enough. The 12pt on
either side are `NavigationDrawerItemDefaults.ItemPadding`, and Compose leaves them to the caller
too.

A headline and a divider are the caller's as well. These are the token's values:

```swift
Text("Mail")
    .expressiveTextStyle(\.titleSmall)
    .foregroundStyle(colors.onSurfaceVariant)
    .padding(.horizontal, 28)
    .frame(minHeight: 56)

ExpressiveDivider().padding(.horizontal, 28)
```

## Geometry

| Token | Value |
| --- | --- |
| `ContainerWidth` | 360 at most, never under 240 |
| `ContainerShape` | large on the page's side, 16; modal only |
| `ActiveIndicatorHeight` | 56 at least |
| `ActiveIndicatorShape` | full |
| Item padding | 16 before, 24 after |
| Icon, and the gap after it | 24, 12 |

## Colour

| Part | Selected | Not selected |
| --- | --- | --- |
| Item | `secondaryContainer` | none |
| Icon, label, badge | `onSecondaryContainer` | `onSurfaceVariant` |

The sheet is `surfaceContainerLow` in a modal drawer and `surface` in the others. None of them casts a
shadow. The colours of an item change at once when it is chosen, as they do on Android.

An item takes other ones with `colors:`. A badge follows its label unless it is given a colour too:

```swift
ExpressiveNavigationDrawerItem(
    "Spam", systemImage: "exclamationmark.octagon", isSelected: folder == .spam,
    colors: ExpressiveNavigationDrawerItemColors(
        selectedContainer: colors.errorContainer,
        selectedIcon: colors.onErrorContainer, selectedText: colors.onErrorContainer
    )
) {
    open(.spam)
}
```

The label is `bodyLarge`. The tokens name `labelLarge`, but Compose does not read that one and leaves
the label in the theme's default style.

## Motion

Opening is the default spatial spring and closing the fast effects one. A drawer that is thrown hard
enough to arrive coasts there and stops; one that is let go of slowly takes 256ms. The scrim is as
dark as the drawer is open, so it follows the finger.

## Accessibility

The drawer is a container named *Navigation menu*. VoiceOver goes to a modal one when it opens and
stays in it until it closes. The page behind is a button named *Close navigation menu*. A closed
drawer cannot be reached by VoiceOver or the keyboard. The current destination is read as selected.

The two names are Compose's own strings, in English. `labels: ExpressiveDrawerLabels(drawer: "Mailboxes",
scrim: "Close mailboxes")` on any of the three drawers replaces them, and looks its strings up in your app's
translations.

## Different from Android

- Android stretches the drawer as the finger that swipes back moves. iOS has no gesture that says how
  far a dismissal has come, so there is nothing to follow.
