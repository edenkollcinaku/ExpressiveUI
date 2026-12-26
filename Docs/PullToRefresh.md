# Pull to refresh

An indicator that comes down over the content when its top is pulled, and stays while it refreshes.

![Both indicators at 50, 75, 100 and 140 percent of the threshold, light and dark](Images/pull-to-refresh-overview.png)

```swift
List(messages) { MessageRow(message: $0) }
    .expressivePullToRefresh { await load() }
```

It goes on any `ScrollView`, `List` or `Form`, whether or not there is enough in it to scroll, and on
a view that has one somewhere in it, even one that comes later. Whatever is under the finger is what
is pulled, and a row that scrolls sideways is not.

The indicator stays for as long as the closure runs. When something else decides that, hand it the
state instead:

```swift
List(messages) { MessageRow(message: $0) }
    .expressivePullToRefresh(isRefreshing: isLoading) {
        Task { await load() }
    }
```

Letting go beyond the threshold calls the closure, and from there it is `isRefreshing` that counts:
while it is true the indicator spins at the threshold, and when it turns false it goes back up. Set
it without a pull, from a button or for a first load, and the indicator comes down on its own. If the
closure never sets it, the indicator goes straight back up.

## The indicators

There are two, and the second is Expressive's:

```swift
List(messages) { MessageRow(message: $0) }
    .expressivePullToRefresh(isRefreshing: isLoading) {
        Task { await load() }
    } indicator: { state in
        ExpressivePullToRefreshLoadingIndicator(state)
    }
```

| | `ExpressivePullToRefreshIndicator` | `ExpressivePullToRefreshLoadingIndicator` |
| --- | --- | --- |
| On the way down | an arc winds up and grows an arrowhead | a circle opens into the soft burst |
| Short of the threshold | at 30% | |
| Beyond it | at 100%, and turning | turning back on itself |
| Refreshing | a spinner, 16 across with a 2.5 stroke | [the loading indicator](LoadingIndicator.md) |
| Container | 40, `surfaceContainerHigh`, level 2 | 48, `primaryContainer`, flat |
| Colour | `onSurfaceVariant` | `onPrimaryContainer` |

Both take a `color` and a `containerColor`, and the second an `elevation`.

### One of your own

The closure is given an `ExpressivePullToRefreshState`: the `distanceFraction`, where 0 is out of
sight and 1 is the threshold, and `isRefreshing`. It is called again on every frame of an animation,
so whatever is worked out from the fraction moves with it.

`ExpressivePullToRefreshIndicatorBox` brings anything down the way Material's come:

```swift
ExpressivePullToRefreshIndicatorBox(state) {
    Image(systemName: "arrow.down")
        .rotationEffect(.degrees(state.distanceFraction * 180))
}
```

And it does not have to come down at all. This one fills a bar along the top edge:

```swift
.expressivePullToRefresh(isRefreshing: isLoading, onRefresh: refresh) { state in
    if state.isRefreshing {
        ExpressiveLinearProgressIndicator()
    } else {
        ExpressiveLinearProgressIndicator(progress: state.distanceFraction)
            .opacity(state.distanceFraction > 0 ? 1 : 0)
    }
}
```

### From the page around it

What is outside the indicator reads the pull from an `ExpressivePullToRefreshPosition`, which is Compose's
`rememberPullToRefreshState`:

```swift
@StateObject private var position = ExpressivePullToRefreshPosition()

List(messages) { MessageRow(message: $0) }
    .offset(y: position.distanceFraction * 80)
    .expressivePullToRefresh(position: position) { await load() }
```

The offset is on the list and not on the whole, which has the indicator in it: that would come down twice
as far.

`distanceFraction` is the same number the indicator is given. When the finger lets go it changes in an
animation, so an offset, a size or an opacity worked out from it goes along with the indicator, and
`isAnimating` is true until they are there.

It moves the indicator too: `animateToThreshold()`, `animateToHidden()` and `snap(to:)`. None of them
begins a refresh. Nothing can be pulled while the indicator is on its way, and after that a finger takes
over from where it is.

## The pull

| | Value | Parameter |
| --- | --- | --- |
| `PositionalThreshold` | 80, `ExpressivePullToRefreshDefaults.threshold` | `threshold` |
| `DragMultiplier` | 0.5 | |
| Furthest | twice the threshold | |

The indicator comes down half as fast as the finger, so it takes a pull of 160 to reach the
threshold. Beyond it the indicator slows, and after another 320 it stops at twice the threshold.

The content does not move. Compose hands the pull whatever the list has no use for, so a drag that
scrolls back to the top goes on into a pull, and one that turns round takes the pull back first and
then scrolls the list, all without lifting the finger. It is the same here. Under a large title the
title opens first, and the pull begins once it has.

Nothing can be pulled during a refresh, nor for the sixth of a second in which the indicator goes
back.

## Motion

Once the finger lets go the indicator moves on Compose's default spring: stiffness 1500, no bounce.
It is `ExpressivePullToRefreshDefaults.animation`; pass an `animation` for another. The arrow and the
spinner cross-fade, and the arrow darkens at the threshold, on `defaultEffects`.

There is no haptic, because Android has none.

## Accessibility

The indicator reads how far the pull has got, and that it is refreshing.

Someone who cannot pull needs another way, and nothing on screen says the gesture is there. VoiceOver
finds a "Refresh" button above the content, called whatever `accessibilityLabel` says. Android leaves
that to the app. A button in the toolbar is still kinder to everyone else.

## On the Mac

The indicator works, but there is nothing to pull: SwiftUI's own `refreshable` has no gesture there
either. Set `isRefreshing` from a button or a menu command.
