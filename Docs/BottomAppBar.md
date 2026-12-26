# Bottom app bar

Material 3's `BottomAppBar`: a few actions at the bottom of a screen, and a floating action button for the one
that matters most.

![A bottom app bar with a floating action button, and one without](Images/bottom-app-bar-overview.png)

```swift
ExpressiveScaffold { padding in
    ScrollView { Rows().padding(padding) }
} bottomBar: {
    ExpressiveBottomAppBar {
        Button("Archive", systemImage: "archivebox") { archive() }
        Button("Edit", systemImage: "pencil") { edit() }
    } floatingActionButton: {
        Button("Add", systemImage: "plus") { add() }
    }
}
```

The actions are standard icon buttons unless you give them another style. The floating action button is painted
`secondaryContainer` and casts no shadow, since it lies on the bar. With one closure the bar lays out whatever is in
it in a row.

It also goes in a `safeAreaInset(edge: .bottom, spacing: 0)`.

## The flexible bar

The Expressive update has a lower bar in the place of this one, 64 high and without a floating action button.
Compose calls it `FlexibleBottomAppBar`, and Material's guidelines call it the docked toolbar, which is its name
here: see [`ExpressiveDockedToolbar`](Toolbar.md). It spreads its actions across the bar in one of four
arrangements, and takes the same scroll behaviour.

## Scrolling

```swift
@StateObject private var behavior = ExpressiveToolbarScrollBehavior()

ExpressiveScaffold { padding in
    ScrollView { Rows().padding(padding) }
        .expressiveScrollBehavior(behavior)
} bottomBar: {
    ExpressiveBottomAppBar(scrollBehavior: behavior) { … }
}
```

This is `exitAlwaysScrollBehavior()`. The bar leaves as the content goes on, comes back as soon as it turns
round, and springs to the nearer end on `fastSpatial` when it is let go half way. In a scaffold the content gets
the bar's room as it goes, and a floating action button above the bar moves down with it.

A view of your own that goes along with the bar observes `behavior.state`, for its `offset`, `offsetLimit` and
`collapsedFraction`. `behavior.isHidden` says when all of the bar has gone.

While VoiceOver is on the bar stays where it is, as it does on Android with TalkBack.

## Geometry

| Token | Value |
| --- | --- |
| `BottomAppBarTokens.ContainerHeight` | 80, and the safe area below it |
| `BottomAppBarDefaults.ContentPadding` | 4 at the top and at both ends |
| `FABHorizontalPadding` | the button ends 16 from the edge |
| `FABVerticalPadding` | the button starts 12 from the top |

## Colour

| Part | Role |
| --- | --- |
| Container | `surfaceContainer` |
| Actions | `onSurface` |
| Floating action button | `secondaryContainer`, `onSecondaryContainer` |

`containerColor` and `contentColor` replace the first two. A container colour that is one of the theme's roles
brings its content colour with it.

The token for the elevation says level 2, but `BottomAppBarDefaults.ContainerElevation` is 0, and that is what
Android draws.
