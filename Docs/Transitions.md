# Transitions

Material 3's patterns for getting from one thing on the screen to the next. Compose has no component
for them, so the numbers here are those of Google's transitions for Android views,
`com.google.android.material.transition`.

![A card growing into a page, and the page going back into the card](Images/transition-container-overview.png)

| Pattern | For | Here |
| --- | --- | --- |
| Container transform | A card, a list item, a FAB or a search box that opens into a page | `.expressiveContainerTransform` |
| Forward and backward | One step to the next, or a level down and up again | `ExpressiveSharedAxis`, `.expressiveSharedAxis()` |
| Top level | The destinations of a navigation bar | `ExpressiveFadeThrough`, `.expressiveFadeThrough` |
| Lateral | Pages side by side, such as those of a set of tabs | `.expressiveLateral` |
| Enter and exit within the screen | Something that opens out of an edge | `.expressiveExpand(from:)` |
| Enter and exit beyond the screen | A bar or a drawer that slides in | `.expressiveSlide(from:)` |
| Skeleton | Content that is still loading | [Skeleton](Skeleton.md) |

## Container transform

```swift
ArticleCard(article)
    .expressiveContainerTransform(isPresented: $isOpen, containerColor: colors.surfaceContainerHighest) {
        ArticlePage(article) { isOpen = false }
    }
```

The view stays where it is in the layout. While the page is out, the container is drawn over the
whole window and the view itself is hidden, so it is only ever in one of the two places.

![A FAB and a search box, each growing into a page](Images/transition-container-sources.png)

Tell it what the view looks like. `cornerRadius` is the theme's medium corner unless you say
otherwise, `containerColor` and `pageColor` are `surface`, and `elevation` is none:

```swift
Button("New", systemImage: "plus") { isOpen = true }
    .buttonStyle(.expressiveFAB)
    .expressiveContainerTransform(
        isPresented: $isOpen, cornerRadius: 16,
        containerColor: colors.primaryContainer, elevation: .level3
    ) {
        Compose { isOpen = false }
    }
```

Corners that are not all alike, such as those of the first row of a list, go in as a `shape`:
`ExpressiveCornerShape(top: 16, bottom: 4)`. The container starts out with them too.

The page fills the window and gets the safe areas as insets. Its text and icons are `onSurface`,
however the view it came from is coloured. It is laid out once, at its final size, and scaled to the
container's width. If that would leave it too short to fill the view it came from, it is scaled to the
height and cut off at the sides instead.

### Thresholds

Shares of the way there, or of the way back, with the curve already in them:

| Part | `ProgressThresholdsGroup` | Opening | Closing |
| --- | --- | --- | --- |
| Page fades | `fade` | 0 – 25% | 60 – 90% |
| Contents scale | `scale` | 0 – 100% | 0 – 100% |
| Container's height | `scaleMask` | 0 – 100% | 0 – 90% |
| Corners | `shapeMask` | 0 – 75% | 30 – 90% |
| Scrim, 32% | | 0 – 100% | 0 – 100% |
| Duration | | 500ms | 400ms |

Only the page fades. It covers the view it came from on the way there and uncovers it on the way
back, and the container's colour is behind both of them. The corners are scaled with the view they
belong to while they go square, so a FAB drawn at three times its size starts out with corners to match.

### Turning round

Set the binding back at any point. The container carries on from where it is, at the speed it has, and
does the journey it was on backwards. The binding can change again before it is home.

The page finds the view again when it closes, so the view may have scrolled, changed size or moved
because the phone was turned. It may even move in the change that closes the page, as a row does when
there is something new above it: the container follows it home.

### What to look out for

- The view is drawn a second time inside the container. What it keeps in its own `@State` starts
  afresh there, so keep what has to survive in your model.
- The page is over the window, not in a navigation stack. Close it with the binding; SwiftUI's
  `dismiss` does not know about it, and there is no swipe from the edge.
- While the page is there it takes every touch. From the moment it is closed the screen under it does,
  though the container is still on its way.

## Forward and backward

![Two screens sliding the same way while one fades out and the next fades in](Images/transition-shared-axis.png)

```swift
ExpressiveSharedAxis(value: step) { step in
    StepPage(step)
}
```

A larger value is further forward. Where the values have no order, say which way with `direction`.

Both screens go 30pt the same way, `mtrl_transition_shared_axis_slide_distance`, over 450ms. The old
one has faded out by 35% of the way, and only then does the next start to fade in, so the two are
never seen through each other.

`axis` is `.horizontal` unless you say otherwise. `.vertical` is for steps that are stacked, and
`.depth` for a level below: going in, the old screen grows to 110% and the new one comes up from 80%.

![The three axes, half way through the fade](Images/transition-shared-axis-axes.png)

With containers of your own, use the transition, and put the direction on what the screens are in:

```swift
ZStack {
    if step == 0 { Address().transition(.expressiveSharedAxis()) }
    else { Payment().transition(.expressiveSharedAxis()) }
}
.expressiveTransitionDirection(isGoingBack ? .backward : .forward)
```

It is not a parameter of the transition because SwiftUI lets a view leave with the transition it was
last drawn with, which is the one for the step before.

## Top level

![One screen fading out and another fading in as it grows](Images/transition-fade-through.png)

```swift
ExpressiveFadeThrough(value: destination) { destination in
    switch destination {
    case .home: HomePage()
    case .library: LibraryPage()
    }
}
```

A screen starts afresh each time it comes back, `@State` and scroll position included, so keep what
has to last in your model. The same goes for the steps of `ExpressiveSharedAxis`.

The same 35%, over the same 450ms. Nothing slides, because the destinations are not beside each
other. The new screen grows from 92%, and the old one keeps its size.

## Lateral

![Two pages side by side, sliding as one](Images/transition-lateral.png)

`.expressiveLateral` slides both pages their whole width, with no fade, over 500ms. Give each of them
all the width there is. For pages that follow a finger, use a paged `TabView`.

## Enter and exit

![A container unfolding from its top edge, and a bar sliding in](Images/transition-enter-exit.png)

```swift
if isOpen {
    Panel().transition(.expressiveExpand(from: .top, cornerRadius: 16))
}

if isOffline {
    OfflineBar().transition(.expressiveSlide(from: .bottom))
}
```

Within the screen, a container opens out of an edge and fades in over the first 30%. It is not scaled:
its contents are where they will be from the start, and more and more of them shows. Pick the edge
nearest the edge of the screen, or nearest whatever opened it.

Beyond the screen, it slides by its own length and the safe area it stands on, so the background it
draws under the status bar goes with it. Before iOS 17 and macOS 14 it slides by its own length alone,
and such a background goes when the rest has.

Both arrive in 400ms on emphasized decelerate and leave in 200ms on emphasized accelerate. A bar that
is only out of the way for now, as when it hides on scrolling, leaves with `isTemporary: true`: 500ms
on emphasized, the curve of something that is still there.

## Curves

Every transition brings its own curve, so it runs the same inside `withAnimation`, inside another
animation's, and in none at all. For what has to move along with one:

| Animation | Curve | Duration |
| --- | --- | --- |
| `.expressiveEmphasized` | Emphasized | 500ms |
| `.expressiveEmphasizedDecelerate` | Emphasized decelerate | 400ms |
| `.expressiveEmphasizedAccelerate` | Emphasized accelerate | 200ms |
| `.expressiveStandard` | Standard | 300ms |
| `.expressiveStandardDecelerate` | Standard decelerate | 250ms |
| `.expressiveStandardAccelerate` | Standard accelerate | 200ms |
| `.expressiveScreenChange` | Emphasized | 450ms |

```swift
withAnimation(.expressiveScreenChange) { step += 1 }
```

Emphasized is `m3_sys_motion_easing_emphasized`, which is made of two curves: 40% of the way in the
first sixth of the time, accelerating, and then the long way to a stop. `ExpressiveEasing.emphasized` is
the single curve Compose has in its place.

## Accessibility

- With Reduce Motion on, all of them are a cross-fade in place. The card of a container transform
  stays where it is under the page.
- The Escape key and VoiceOver's two-finger scrub close a container's page.
- VoiceOver is told that the screen has changed when the page has arrived, and goes back to the view
  the page came from when it closes.
- Read right to left, forward goes the other way, and so do the leading and trailing edges.

## Differences from Android

- Before iOS 17 and macOS 14 an animation cannot be made of two curves, and emphasized is Compose's
  single one. That is up to 17% of the way behind, most of all a quarter of the time in. The start, the
  end and the durations are the same.
- Container transform moves in a straight line, Android's default. There is no arc.
- Its scrim ends at the 32% black it is given. Android's sets the scrim's alpha afresh on every frame
  and loses the 32% in doing so, which takes the screen behind the container all the way to black.
- `.expressiveExpand` stands in for `MaterialFade`, which scales. Material now asks Android
  to open things out of an edge instead.
