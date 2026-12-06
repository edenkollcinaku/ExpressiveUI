# Toolbar

A row of actions on whatever the screen is already showing. It comes in two versions: **docked**,
across the bottom edge, and **floating**, a capsule that hovers over the content.

![Docked and floating toolbars, light and dark](Images/toolbar-overview.png)

```swift
// Docked — Compose's FlexibleBottomAppBar
content
    .safeAreaInset(edge: .bottom, spacing: 0) {
        ExpressiveDockedToolbar(items: actions)
    }

// Floating — Compose's HorizontalFloatingToolbar
content
    .expressiveFloatingToolbar(alignment: .bottom) {
        ExpressiveFloatingToolbar(expanded: isEditing, items: actions)
    }
```

![A docked toolbar on the bottom edge of a screen, a floating one over the content, and one with a FAB](Images/toolbar-in-use.png)

Where a [navigation bar](NavigationBar.md) carries destinations, a toolbar carries actions. The two
are the same shape in the same place, which is why a screen has one or the other and never both.

Dock it when the actions should always be reachable — they are the screen's own. Float it when they
belong to the content and should get out of the way.

## Items

Both versions take the same list:

```swift
let actions: [ExpressiveToolbarItem] = [
    .init(systemImage: "arrow.uturn.backward", label: "Undo") { undo() },
    .init(systemImage: "arrow.uturn.forward", label: "Redo") { redo() },
    .init(systemImage: "bold", label: "Bold", isSelected: isBold) { toggleBold() },
    .init(systemImage: "square.and.arrow.up", label: "Share") { share() }
]
```

Toolbar buttons are icon-only, so `label` is never drawn — it is what VoiceOver reads, and it is
required rather than optional for exactly that reason.

`isSelected` is for an action that is on or off, like the bold button above, rather than one that
just happens. It paints the selected container behind the icon.

Pass views instead when an action needs to be something other than a button. `ExpressiveToolbarButton`
is the same button the items build, and it takes its colours from the toolbar around it:

```swift
ExpressiveFloatingToolbar(expanded: expanded) {
    ExpressiveToolbarButton(systemImage: "bold", label: "Bold", isSelected: isBold) { toggleBold() }
    Divider().frame(height: 24)
    ExpressiveToolbarButton(systemImage: "textformat", label: "Format") { showFormat() }
}
```

## Docked

```swift
ExpressiveDockedToolbar(items: actions, arrangement: .fixed)
```

Compose calls this one `FlexibleBottomAppBar` — flexible because it gave the old bottom app bar two
things it did not have: a say in how the content is spread, and a container that is 64pt rather than
80. `DockedToolbarTokens` is where it reads both from.

`arrangement` is that say:

| | |
| --- | --- |
| `.spaceBetween` | The default. First item on the leading padding, last on the trailing one, what is left split evenly between. Four or more actions want this. |
| `.fixed` | A fixed 32pt gap, centred. Two or three actions want this — spread, they would sit so far apart that they stop reading as one set. |

Give it to the screen as a bottom inset, so the content above keeps its own scrolling and nothing
has to be padded by hand:

```swift
content
    .safeAreaInset(edge: .bottom, spacing: 0) {
        ExpressiveDockedToolbar(items: actions)
    }
```

The bar measures 64pt of actions and its container paints on past that into the bottom safe area, so
the home indicator sits on the toolbar rather than on the page behind it. That is Compose's
`windowInsets` parameter; here it needs nothing at the call site.

## Floating

```swift
content
    .expressiveFloatingToolbar(alignment: .bottom) {
        ExpressiveFloatingToolbar(variant: .vibrant, items: actions)
    }
```

`expressiveFloatingToolbar(alignment:_:)` holds it off the edge by `ScreenOffset`, which is 16.

An overlay rather than an inset: a floating toolbar floats *over* the content, so it takes no room
from it. Which means long content can end up underneath — give the scrolling view its own bottom
padding of about 80pt where that matters, the way you would for a FAB.

`variant` picks between Material's two colour sets. They are not light and dark; each works in
either scheme. Standard sits on `surfaceContainer` like the rest of the page's chrome, and vibrant
takes `primaryContainer`, which makes the toolbar the accent on screen. Reach for vibrant when the
toolbar is the point of the screen — an editor, a camera, a player.

### Collapsing

![A floating toolbar expanded and collapsed, with and without a FAB, light and dark](Images/toolbar-states.png)

`expanded` drives what `leading` and `trailing` do. Collapsed, only `content` is left and the two
sides slide back under it:

```swift
ExpressiveFloatingToolbar(expanded: isEditing) {
    ExpressiveToolbarButton(systemImage: "bold", label: "Bold", isSelected: isBold) { toggleBold() }
    ExpressiveToolbarButton(systemImage: "italic", label: "Italic", isSelected: isItalic) { toggleItalic() }
} trailing: {
    ExpressiveToolbarButton(systemImage: "link", label: "Link") { insertLink() }
    ExpressiveToolbarButton(systemImage: "paintbrush", label: "Colour") { showColours() }
}
```

Content that must never leave goes in `content`; everything else goes to one of the sides. A toolbar
with no sides is unaffected by `expanded`, which is Compose's behaviour too.

The sides are revealed rather than squeezed — the buttons keep their size and their spacing
throughout, and the container's edge passes over them. That is `expandHorizontally` /
`shrinkHorizontally`, and it is done as one interpolated width the whole row is laid out from rather
than as several views each springing on their own, which is what keeps them from crossing each other
on the way.

Compose can drive the state from scrolling, through a `FloatingToolbarScrollBehavior` or
`Modifier.floatingToolbarVerticalNestedScroll`. There is no equivalent here, and nothing in this
library tracks a scroll for you: `expanded` is a plain `Bool` the call site owns, so whatever the
screen already knows — editing, selecting, a scroll offset it tracks itself — can decide it.

### With a FAB

```swift
ExpressiveFloatingToolbar(
    expanded: expanded,
    fab: .init(systemImage: "plus", label: "New") { compose() },
    items: actions
)
```

Collapsed, the toolbar is gone and the FAB has grown to medium; expanded, the FAB steps back to its
baseline size and the toolbar unrolls from it.

The pair keeps a constant footprint throughout — the FAB is anchored to the far edge of a box that
never changes size — so collapsing cannot drag the one control the user is reaching for across the
screen. `fabPosition` moves it to `.leading`, and the toolbar then collapses the other way.

The FAB is a description rather than a view because the toolbar owns its size. Compose says the same
thing the other way round: pass a view there and it must carry `Modifier.fillMaxSize()`.

#### Align it to a corner, not the centre

![A centred FAB toolbar drifting right of the screen's centre line when collapsed, against one aligned bottom-trailing](Images/toolbar-fab-placement.png)

That constant footprint is also why `.bottomTrailing` is the alignment to reach for here, and
`.bottom` is not. Centre the footprint and it looks right while the toolbar fills it — but collapsed,
the FAB is left at the far end of a box that is now mostly empty, and it sits a long way right of
the centre line it is supposed to be on. With three actions that is 72pt.

Aligning to the corner the FAB is already anchored to makes the empty half fall outside the screen
instead, so nothing moves and nothing looks misplaced.

Compose warns about the same thing, and takes the other way out: keep the toolbar centred, and give
it a `FloatingToolbarScrollBehavior` so the whole component leaves the screen rather than collapsing
in place. That behaviour is not in this library, so a corner is the answer here. Centre it only if
it never collapses.

### Accessibility

Compose keeps a floating toolbar expanded whenever a touch exploration service is running, on the
grounds that a control which hides itself cannot be found by one. Pass `expanded: true` when
`UIAccessibility.isVoiceOverRunning`, or leave a collapsing toolbar's actions reachable somewhere
else.

## Geometry

| Token | Value |
| --- | --- |
| `DockedToolbarTokens.ContainerHeight` | 64 |
| `DockedToolbarTokens.ContainerLeadingSpace` / `ContainerTrailingSpace` | 16 |
| `DockedToolbarTokens.ContainerMaxSpacing` | 32 — the `.fixed` gap |
| `DockedToolbarTokens.ContainerShape` | corner none |
| `FloatingToolbarTokens.HorizontalContainerHeight` | 64 |
| `FloatingToolbarTokens.ContainerShape` | corner full |
| `FloatingToolbarDefaults.ContentPadding` | 8, every edge |
| `FloatingToolbarDefaults.ScreenOffset` | 16 |
| `FloatingToolbarDefaults.FabSizeRange` | 56 expanded, 80 collapsed |
| `FloatingToolbarFabTokens.BetweenSpace` | 8 |
| Button | 48, around a 24pt icon |

Eight points around a 48pt button is what makes the floating container 64. The 48 is the minimum
touch target `ContentPadding` is documented against, and the 24 is `FabBaselineTokens.IconSize`.

## Colour

| Part | Standard | Vibrant |
| --- | --- | --- |
| Container | `surfaceContainer` | `primaryContainer` |
| Icon | `onSurfaceVariant` | `onPrimaryContainer` |
| Selected container | `secondaryContainer` | `surfaceContainer` |
| Selected icon | `onSecondaryContainer` | `onSurface` |
| FAB | `primaryContainer` | `tertiaryContainer` |
| FAB icon | `onPrimaryContainer` | `onTertiaryContainer` |

Vibrant inverts the selection: the toolbar is already the accent, so a chosen button steps *back* to
`surfaceContainer` to stand out against it. Same idea either way — selection is the contrast, not a
particular hue.

An unselected button still has a container; it is just the colour of what is behind it.
`StandardToolbarTokens.ButtonContainerColor` is `surfaceContainer`, the same token as the toolbar it
sits in, and the vibrant set repeats the trick with `primaryContainer`. So only the selected one is
painted.

Disabled drops the icon to `onSurface` at 38%, per item or for the whole toolbar.

The docked bar has one colour set. `DockedToolbarTokens` names shapes and spacings only, and
`FlexibleBottomAppBar` takes its container from `BottomAppBarDefaults.containerColor`, which is
`surfaceContainer`. Standard and vibrant are the floating toolbar's.

### Two places this follows the token over Compose

Both are spots where the Compose source carries a `TODO` saying to read the token it has not got
round to reading, so the token is the specification and what ships is the stopgap.

The **standard content colour** is `StandardToolbarTokens.IconColor`, which is `onSurfaceVariant`.
Compose derives it with `contentColorFor(surfaceContainer)` instead, which is `onSurface`, under a
TODO to use the toolbar tokens. `onSurfaceVariant` is also the tone every other icon-on-a-container
in this library uses, and the one the navigation bar's unselected icons already carry.

The **floating container's elevation** is `FloatingToolbarTokens.ContainerElevation`, which is level
3. `FloatingToolbarDefaults` does not read it: it hardcodes level 0 expanded and collapsed, level 1
expanded with a FAB, each under a `TODO read from token`. A floating toolbar with no shadow does not
float, so this casts level 3 in every state. The adjacent FAB carries its own level 3 either way —
Compose says outright that the toolbar's elevation does not affect it.

The docked bar casts nothing. `BottomAppBarDefaults.ContainerElevation` is set to 0 outright,
overriding the token's level 2, and it is the right answer anyway: a shadow along the bottom edge of
the screen has nothing to fall on.
