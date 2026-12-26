# Adaptive layouts

One page for a phone, a tablet and a Mac: as many panes as the window has room for, out of the same
code. They are what `androidx.compose.material3.adaptive` has on Android.

![A list-detail page in a compact, an expanded and a large window, in light and dark](Images/adaptive-overview.png)

```swift
@StateObject private var navigator = ExpressivePaneNavigator<Mail.ID>(startingAt: .list)

ExpressiveListDetailScaffold(navigator: navigator) {
    Inbox(selection: navigator.current.item) { mail in
        navigator.navigate(to: .detail, item: mail.id)
    }
} detail: { mail in
    if let mail { MailPage(mail) } else { Text("Pick a mail") }
}
```

## Window size classes

```swift
ContentView()
    .expressiveWindowSizeClass()

@Environment(\.expressiveWindowSizeClass) private var window

if window.width >= .expanded { Preview() }
```

| Width | From | Height | From |
| --- | --- | --- | --- |
| `.compact` | 0 | `.compact` | 0 |
| `.medium` | 600 | `.medium` | 480 |
| `.expanded` | 840 | `.expanded` | 900 |
| `.large` | 1200 | | |
| `.extraLarge` | 1600 | | |

It is the window that counts and not the device, safe area included. The class changes while a window
is being resized, and the page keeps its state when it does.

Put the modifier around the whole window, once. The scaffolds below measure for themselves if there is
none, which is as good as long as they fill the window. Beside something else they have less than the
window has, and Material wants the panes to go by the window.

## Two scaffolds

`ExpressiveListDetailScaffold` has a list, a detail and, if you give it one, an extra pane.
`ExpressiveSupportingPaneScaffold` has a main pane, a supporting one and an extra one. They are laid
out in that order from the leading side.

![A main and a supporting pane: one at a time, one under the other, side by side](Images/adaptive-supporting.png)

| Window | Panes | Gap | A pane's width |
| --- | --- | --- | --- |
| Compact, medium | 1 | | |
| Expanded | 2 | 24 | 360 |
| Large, extra large | 3 | 24 | 412 |

What is left over goes to the detail or the main pane. When there is too little, all of them are
narrower in the same proportion. Without an extra pane the other two share a large window.

One column in a window 900pt high or more has room for a second pane under the first. It is 420pt
high, or less so that the upper one has at least half. The supporting pane goes there by itself, and
`reflow: [.extra: .detail]` sends another one.

`sizes` gives a pane a width or a height of its own, in points or as a share of the scaffold. For two
columns from 600pt on, use the denser of Material's two directives, or make your own:

```swift
ExpressiveListDetailScaffold(
    navigator: navigator, directive: ExpressivePaneDirective.dense(for:), sizes: [.list: .init(width: .fraction(0.3))]
) { … }
```

## Going from pane to pane

`ExpressivePaneNavigator` keeps a history of destinations, each a pane and an item for it. The latest
ones have the first claim on the room, and what they leave goes to the primary, the secondary and the
tertiary pane in turn. So the same history is a detail on a phone and a list with its detail on a
tablet, and turning one into the other needs no code.

```swift
navigator.navigate(to: .extra, item: attachment.id)
navigator.current.item
navigator.isShown(.detail)
if navigator.canGoBack { Button("Back") { navigator.goBack() } }
```

How far `goBack()` goes is `backBehavior`:

| | Back to the last destination |
| --- | --- |
| `.untilPanesChange` | with other panes on the screen; the default |
| `.untilPaneChanges` | in another pane |
| `.untilItemChanges` | with another item, or other panes |
| `.latest` | there was |

With the default, the detail of a phone goes back to its list, and a list and detail side by side have
no back of their own. The Escape key, VoiceOver's scrub and a swipe from the leading edge go back too, as
long as `canGoBack` is true. When it is not, they are left to whatever the scaffold is in.

The swipe works beside a scroll view, and in a `NavigationStack` it closes the detail before the page.
A stack inside a pane goes first with what it has pushed. From iOS 26 on, a stack also goes back for a swipe
anywhere on its page. It does not while `canGoBack` is true, since that would take the page away with the
detail still open.

`history` is `Codable` when the item is, so an app can save it and start with `restoring:` the next
time.

A pane is built when it is first shown, and from then on it is kept. It is where it was scrolled to
and has what was typed in it when it comes back, whatever the window did in the meantime. While it is
away it is disabled, so it holds no keyboard and hears no shortcuts, and it does not get another
`onAppear`.

## Resizing

![The handle with the panes' own widths, dragged, and with the detail gone](Images/adaptive-handle.png)

```swift
ExpressiveListDetailScaffold(
    navigator: navigator, isResizable: true, anchors: [.firstPane(360), .fraction(0.5), .fraction(1)]
) { … }
```

Two panes side by side get an [`ExpressiveVerticalDragHandle`](BottomSheet.md) in the gap. It moves the line between them,
which runs down the middle of the gap. Dragged all the way to an edge the line closes the pane there, and
the handle stays half a gap from the edge, with 48pt of it to take hold of.

Let go of, the line goes to the nearest anchor, or thrown at 200pt a second or more to the next one that
way. Without anchors it stays where it is.

| `ExpressivePaneSplit` | The line is |
| --- | --- |
| `.fraction(0.5)` | at that share of the width |
| `.fromStart(300)`, `.fromEnd(300)` | that far from one edge |
| `.firstPane(360)` | where the first pane is that wide |

`navigator.split` says where the line has been put, or is on its way to, and
`navigator.setSplit(_:animated:)` puts it somewhere, or with nil back to the panes' own widths. Each pair of panes remembers a line of its own.

A pane narrower than what is in it does not squeeze it any further. The content is cut off at the pane's
trailing edge.

## Navigation suite

![A bar in a compact window, a bar with the labels beside the icons in a low one, and a rail in any other](Images/adaptive-navigation.png)

```swift
ExpressiveNavigationSuiteScaffold(selection: $tab, items: tabs) {
    page(for: tab)
} primaryAction: { type in
    Button("Compose", systemImage: "pencil", action: compose)
        .buttonStyle(.expressiveFAB)
        .padding(.leading, type == .wideRailCollapsed ? 20 : 0)
}
```

The items are the ones a [navigation bar](NavigationBar.md) takes. For icons that are not SF Symbols there
is a builder of `ExpressiveNavigationSuiteItem`s. Their `alwaysShowLabel` is for the `.rail` type, the only
one with that choice. The page is given the room that is left, and nothing covers it.

| `ExpressiveNavigationSuiteType` | What it is | Which window gets it |
| --- | --- | --- |
| `.shortBarCompact` | a [short bar](ShortNavigationBar.md) | compact width |
| `.shortBarMedium` | the same, with the labels beside the icons | compact height |
| `.wideRailCollapsed` | a closed [wide rail](NavigationRail.md) | any other |
| `.wideRailExpanded` | the same, open | |
| `.bar`, `.rail` | a bar 80pt high, and the narrow rail | |
| `.drawer` | a [drawer](NavigationDrawer.md) that is always there | |
| `.none` | nothing | |

The last five are for an app to ask for. Material recommends the short bar and the wide rail over `.bar`,
`.rail` and `.drawer`:

```swift
ExpressiveNavigationSuiteScaffold(
    selection: $tab, items: tabs,
    type: { $0.width >= .large ? .wideRailExpanded : .standard(for: $0) }
) { … }
```

The primary action is over the page, 16pt from the bar and from the trailing edge, or wherever
`primaryActionAlignment` puts it. In a rail or a drawer it is above the destinations. A rail gives it no
padding, which is why the closure is told the type. The destinations of a drawer keep 12pt from its edges.

To put the navigation away, hold its state:

```swift
@StateObject private var navigation = ExpressiveNavigationSuiteState()

ExpressiveNavigationSuiteScaffold(selection: $tab, items: tabs, state: navigation) { … }

Button("Read") { Task { await navigation.hide() } }
```

`show()`, `hide()` and `toggle()` move it, `snap(to:)` does not, and `currentValue`, `targetValue` and
`isAnimating` say where it is. The page grows as the navigation leaves. A primary action over a bar goes
down with it and stays, 16pt from the bottom of the window. The keyboard goes over the bar and does not lift it,
and the page ends where the keyboard begins.

A pane scaffold on the page still goes by the size of the window, not by what a rail has left of it.

## Motion

| | |
| --- | --- |
| A pane that stays | goes to its new frame |
| One that comes | slides in from outside the scaffold, on a side where nothing stands or leaves |
| The same, with something leaving there | sets off a tenth of the spring's time later |
| One that goes | slides out, under the others, on a side where nothing stands or arrives |
| With no way out on either side | narrows to nothing where it is |

All of it is a spring with a damping of 0.8 and a stiffness of 380, and so is the line on its way to an
anchor. Those are the numbers of the expressive scheme's default spatial spring, but as on Android they
are fixed and do not follow `expressiveMotion(_:)`.

The navigation comes and goes on a spring of its own, with a damping of 0.9 and a stiffness of 700.

A window that changes its class puts the panes in their places at once, and has its other navigation at
once. With Reduce Motion nothing slides.

## Accessibility

Destinations are read as they are in the bar, the rail or the drawer they are in, and not at all while they
are away.

Each pane is a container. A pane that is away cannot be reached, and VoiceOver looks at the screen anew when the
one it was in has gone. On a Mac, Tab goes through one pane and then through the next.

The handle is adjustable. Swiping up or down takes the line to the next anchor, or a tenth of the width
where there are none, and what is read is the first pane's share. Its name is *Resize panes* until
`handleLabel` says otherwise.

## Different from Android

- A pane cannot be levitated over the others. Compose's `AdaptStrategy.Levitate` is left out.
- The fold of a foldable phone is not looked at, nor tabletop posture.
- Back does not follow the finger. Android draws the panes part of the way while a swipe is under way; here
  the swipe counts when it is let go of.
- A pane that has been left keeps its item until it is sent another, so it does not go blank while it slides
  out. In Compose the page has to see to that.
- The names of the handle and of its steps, and that it steps by tenths without anchors, are this library's.
- The handle is not drawn while panes are changing places, and it is always an `ExpressiveVerticalDragHandle`.
  Compose takes any composable for it.
- The time a late pane waits is measured on a spring that has arrived within a third of a point, and the half
  that a pane keeps with another one under it is half of the whole height, gap included. What Compose takes for
  either was not looked up.
