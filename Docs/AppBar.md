# Top app bar

Material 3's top app bars: the title of a screen, a way back, and what can be done with it. Compose has a
function for each. Here they are one view in six sizes.

![A small bar at the start of its content, with content under it, and with its title in the middle](Images/app-bar-overview.png)

```swift
@StateObject private var appBar = ExpressiveTopAppBarState()

ExpressiveScaffold { padding in
    ScrollView { Rows().padding(padding) }
        .expressiveScrollBehavior(appBar)
} topBar: {
    ExpressiveTopAppBar("Inbox", subtitle: "3 unread", scrollBehavior: .pinned(appBar)) {
        Button("Back", systemImage: "arrow.backward") { dismiss() }
    } actions: {
        Button("Search", systemImage: "magnifyingglass") { search() }
        Button("More", systemImage: "ellipsis") { showMenu() }
    }
}
```

The buttons are standard icon buttons, and stay round when they are pressed, as the ones in a bar do in Compose.
`.buttonStyle(.expressiveIcon)` on one gives it the corners that change. A closure with no label is the
navigation icon. For actions alone, write `actions:`.

A title that is not a `LocalizedStringKey` goes in a closure, and so can anything else:

```swift
ExpressiveTopAppBar(size: .large) {
    Text(verbatim: folder.name)
} actions: {
    Button("Search", systemImage: "magnifyingglass") { search() }
}
```

## Sizes

![The medium, large, medium flexible and large flexible bars](Images/app-bar-sizes.png)

| Size | Compose | Height | With a subtitle | Title | Subtitle |
| --- | --- | --- | --- | --- | --- |
| `.small` | `TopAppBar`, `CenterAlignedTopAppBar` | 64 | 64 | `titleLarge` | `labelMedium` |
| `.medium` | `MediumTopAppBar` | 112 | 112 | `headlineSmall` | `labelLarge` |
| `.large` | `LargeTopAppBar` | 152 | 152 | `headlineMedium` | `titleMedium` |
| `.mediumFlexible` | `MediumFlexibleTopAppBar` | 112 | 136 | `headlineMedium` | `labelLarge` |
| `.largeFlexible` | `LargeFlexibleTopAppBar` | 120 | 152 | `displaySmall` | `titleMedium` |
| `.twoRows` | `TwoRowsTopAppBar` | 112 | 136 | `headlineMedium` | `labelLarge` |

The flexible bars are the Expressive ones, and Material recommends them over the medium and the large.

`titleAlignment: .center` puts the title in the middle of the bar. That is the middle of the whole bar, not of
what the icons leave, and the title only moves over when an icon is in its way.

`collapsedHeight` and `expandedHeight` replace the heights. The bar grows beyond either when the title needs
more room, as it does with large text or over several lines. To keep a title to one line, put `.lineLimit(1)` on
the bar.

A bar of two rows can have a different title in each:

```swift
ExpressiveTopAppBar(expandedHeight: 180, scrollBehavior: .exitUntilCollapsed(appBar)) { isExpanded in
    if isExpanded { Artwork() } else { Text("Album") }
}
```

## Scrolling

The state is what the bar and the content have in common. The bar gets it inside a behaviour, and the
content through `expressiveScrollBehavior(_:)`, which goes on any vertical `ScrollView`, `List` or `Form`.

| Behaviour | What the bar does |
| --- | --- |
| `.pinned(appBar)` | Stays, and changes colour while there is content under it |
| `.enterAlways(appBar)` | Goes as the content moves on, and comes back as soon as it turns round |
| `.exitUntilCollapsed(appBar)` | Goes, and comes back once the content is at its start again |

![A large bar whole, on its way, and collapsed](Images/app-bar-collapse.png)

`.exitUntilCollapsed` is the one for the bars of two rows. Of those only the lower row goes. The large title
leaves with it and fades, and the small one appears at the very end.

A bar let go half way springs to the nearer end, after any speed it was thrown at has run out. `snaps: false`
and `flings: false` leave either out, and `canScroll` is asked whether the bar should take notice at all. The
bar can be dragged by itself too, and takes the content along.

To bring a bar back for a screen that has turned to something else, set `appBar.heightOffset = 0`. For one that
starts out collapsed, make the state with `ExpressiveTopAppBarState(heightOffset: -.infinity)`.

`collapsedFraction` and `overlappedFraction` are there for drawing something of your own along with the bar. A
`@StateObject` or an `@ObservedObject` is drawn again with every step of it. A screen that only passes the state on
can keep it in `@State`, and is left alone while the bar moves.

### Where the bar goes

The bar lies over the content, and the content is inset by the whole of it. An
[`ExpressiveScaffold`](Scaffold.md) does that, and so does a safe area:

```swift
List(messages) { … }
    .expressiveScrollBehavior(appBar)
    .safeAreaInset(edge: .top, spacing: 0) {
        ExpressiveTopAppBar("Inbox", size: .large, scrollBehavior: .exitUntilCollapsed(appBar))
    }
```

A collapsing bar does not work above the scroll view in a `VStack`. It always takes up as much room as it does
when it is whole, and only looks shorter.

### In a navigation stack

The bar takes the place of the system's, so hide that one with `.toolbar(.hidden, for: .navigationBar)` and
give this bar a back button that calls `dismiss`. iOS switches the swipe back from the edge of the screen off
together with its own bar, whatever is there instead.

## Geometry

| Token | Value |
| --- | --- |
| `AppBarSmallTokens.ContainerHeight` | 64, also what two rows collapse to |
| `AppBarTokens.LeadingSpace` / `TrailingSpace` | 4 before the navigation icon and after the actions |
| `AppBarTokens.IconSize` | 24, in a target of 48 |
| `TopAppBarTitleInset` | the title starts at 16, or 56 after an icon |
| `MediumTitleBottomPadding` | 24 from the last baseline to the bottom |
| `LargeTitleBottomPadding` | 28 from the last baseline to the bottom |

The container paints on over the safe area above the bar and to its sides. Nothing in the bar goes there: a
title on its way out is cut off below the status bar.

## Colour

| Part | Role |
| --- | --- |
| Container | `surface` |
| Container with content under it | `surfaceContainer` |
| Navigation icon, title | `onSurface` |
| Actions, subtitle | `onSurfaceVariant` |

`ExpressiveTopAppBarColors` replaces any of the six. There is no shadow in either state.

A small bar changes colour as soon as there is content under it, on `defaultEffects`. A bar of two rows goes
from one colour to the other as it collapses, along `FastOutLinearInEasing`, so it does not animate by itself.

## Motion

The bar moves point for point with the content. What is left at the end is `settleAppBar`: the platform's
decay for as long as there is speed, and then `defaultEffects`, which does not overshoot.

The large title's opacity goes down evenly. The small title's follows `TopTitleAlphaEasing`, a curve that stays
near 0 until the bar is most of the way there, so the two are never both easy to read.

## Accessibility

The title is a heading. Of the two titles VoiceOver finds only one: the large one until the bar has collapsed
half way, and the small one from there on. The bar is a container, so its parts are read together.

## Different from Android

- A scroll view on iOS does not ask anyone before it moves. The bar follows it instead of taking the first of
  the movement for itself, which looks the same: the content is inset by the whole bar, and the bar's edge goes
  up with it.
- At its start the content bounces, where Android stretches it. The bar stays where it is meanwhile.
- When code scrolls to the start, a collapsed bar opens. Compose leaves it collapsed until someone drags the
  content.
- Content that is shorter than what a bar can give up lets it collapse only by the content's own height.
- The title is a heading to VoiceOver, as every bar's is on iOS. TalkBack reads it as text.
- `reverseLayout` is not there. SwiftUI has no list that starts at the bottom.
- A centred title of several lines has them all centred. In Compose they start at the same place, unless the
  text says otherwise.
- Two colours are mixed in sRGB and not in Oklab. Between two surface roles nobody can tell.
