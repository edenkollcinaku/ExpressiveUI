# Scaffold

Material 3's `Scaffold`: it puts the parts of a screen in their places, and tells the content how much of it
they cover.

![A screen with a bar at both ends, a floating action button and a snackbar above it](Images/scaffold-overview.png)

```swift
ExpressiveScaffold { padding in
    ScrollView { Rows().padding(padding) }
} topBar: {
    ExpressiveTopAppBar("Inbox")
} bottomBar: {
    ExpressiveNavigationBar(selection: $tab, items: items)
} snackbarHost: {
    ExpressiveSnackbarHost(snackbars)
} floatingActionButton: {
    Button("Compose", systemImage: "pencil") { compose() }
}
```

Every part but the content can be left out. A button in `floatingActionButton` is drawn as one unless it has a
style of its own, so `.buttonStyle(.expressiveExtendedFAB)` works there too.

## The padding

The content has the whole screen, behind the bars and out to every edge. `padding` is what the bars and the safe
area cover of it. Give it to what scrolls and not to the scroll view, and the rows pass under the bars.

A `List` has no such place, so inset it from outside:

```swift
List(messages) { … }
    .expressiveContentPadding(padding)
```

That works for every scroll view, and also moves its scroll indicator out from behind the bars.

The padding is right the first time the content is drawn. It changes when a bar does: a bottom bar that leaves
as the content scrolls gives its room up. A top bar that collapses does not, because the content moves out of its
way by scrolling. See [Top app bar](AppBar.md).

## The floating action button

![The four positions](Images/scaffold-positions.png)

| Position | Compose |
| --- | --- |
| `.end` | `FabPosition.End`, the default |
| `.center` | `FabPosition.Center` |
| `.start` | `FabPosition.Start` |
| `.endOverlay` | `FabPosition.EndOverlay`, over the bottom bar |

It is 16 from the edge, and 16 above the bottom bar or, without one, the safe area. A snackbar goes above it, and
above the bar if there is no button.

## Colour

`containerColor` is `background` unless you say otherwise, and `contentColor` what is legible on it.

## The keyboard

The keyboard comes up over the bars and the button, as it does on Android. Only the content makes way for it.

## Accessibility

VoiceOver goes through the parts in Compose's order: the top bar, the content, the snackbar, the floating action
button, the bottom bar.

## Different from Android

- The safe area is `contentWindowInsets`. To leave an edge out, use `ignoresSafeArea` on the scaffold.
- When a bottom bar has left, the floating action button stops 16 above the safe area. In Compose the bar has the
  safe area in it and takes the button down over it.
- The snackbar host is kept 12 from everything around it. In Compose the snackbar brings that padding itself.
