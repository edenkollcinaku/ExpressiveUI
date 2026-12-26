# Swipe to dismiss

Material 3's `SwipeToDismissBox`: a row that can be swiped away sideways, with something behind it that
shows as it goes.

![A row at rest, one swiped to the right, and one swiped to the left](Images/swipe-to-dismiss-overview.png)

```swift
ExpressiveSwipeToDismissBox(
    startToEndLabel: "Archive", endToStartLabel: "Delete",
    onDismiss: { direction in
        if direction == .startToEnd { archive(message) } else { delete(message) }
    }
) {
    ExpressiveListItem(Text(message.subject)) { open(message) }
} background: { swipe in
    HStack {
        Image(systemName: "archivebox.fill")
        Spacer()
        Image(systemName: "trash.fill")
    }
    .padding(.horizontal, 24)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(color(behind: swipe.dismissDirection))
}

func color(behind direction: ExpressiveSwipeToDismissValue) -> Color {
    switch direction {
    case .settled: return .clear
    case .startToEnd: return colors.primaryContainer
    case .endToStart: return colors.errorContainer
    }
}
```

The content can be any view. It should be opaque, because the background is always there behind it. A list item
has small round corners, and anything but `.clear` would show in them while the row is at rest.

## When it goes

| | |
| --- | --- |
| Let go at 56pt or more | it goes, `SwipeToDismissBoxDefaults.positionalThreshold` |
| Let go before that | it goes back |
| Flicked at 125pt a second or faster | it goes on in that direction, however little it had moved |
| Held still, then let go | the nearer end, halfway across |

A row that was on its way out and is pulled back is measured from the end it was going to. `positionalThreshold`
takes another distance, and is given the row's width for a distance that depends on it.

The last line is Compose's and easy to miss: 56pt counts for a finger that is still moving when it lifts.

From where the finger let go, the row takes 300ms to either end on `FastOutSlowIn`, whatever the speed of the
swipe. This is Compose's plain `tween()` and not one of the theme's springs.

## Afterwards

`onDismiss` is called when the row has gone, once. The box is still there with only its background showing.
Either take the row out of the list, or bring it back:

```swift
@StateObject private var swipe = ExpressiveSwipeToDismissState()

ExpressiveSwipeToDismissBox(state: swipe, onDismiss: { _ in
    markAsRead(message)
    swipe.reset()
}) { … } background: { _ in … }
```

To ask before it goes, use `confirmDismissal`. It is called as the finger lifts, and the row goes back if
it returns false. A question that takes time to answer is better asked in `onDismiss`, with a `reset()` if
the answer is no.

## The state

`ExpressiveSwipeToDismissState` moves the row from code and says where it is. The background is given it, so a
box needs one of its own only for the first.

| | |
| --- | --- |
| `dismiss(_:)`, `reset()` | moves the row, in 300ms |
| `snap(to:)` | moves it at once |
| `dismissDirection` | which way it has moved, from the first point on |
| `targetValue` | where it would be if it were let go and stood still, so it changes halfway |
| `settledValue` | where it last came to rest |
| `offset` | how far it has moved, positive in the reading direction |
| `progress` | from `settledValue` to `targetValue`, and 1 while they are the same |

`dismissDirection` is the one for choosing a colour or an icon. `progress` is Compose's and not what its name
promises: in a swipe it is 1, falls to a half in the middle, and rises again. For something that grows with
the swipe, use `offset`.

## Directions

`dismissesFromStart` and `dismissesFromEnd` turn a direction off. Start and end follow the reading direction:
in a right-to-left layout a swipe to the left is `startToEnd`. With `isGestureEnabled` off, only code moves
the row. `disabled(_:)` on the box does the same and also greys what is in it, while on the content alone it
leaves the row free to be swiped.

## In a scroll view

The box takes a drag that sets off sideways, in a direction that is turned on, and leaves the rest to
whatever is around it. That holds in a `ScrollView`, a `LazyVStack` and a `List`. A row that scrolls out of
sight on its way arrives at once.

From iOS 18 this is a UIKit pan recogniser. Before that, and on the Mac, it is a `DragGesture`, which needs
16pt of movement rather than 10 before it starts.

A `List` has swipe actions of its own, with buttons behind the row. They are the better choice when a row has
more than one thing to do in a direction, and they cannot be used together with this.

## Accessibility

Somebody who cannot swipe gets the same two things from VoiceOver's actions, for the directions that are
turned on. They are called "Swipe right" and "Swipe left" unless `startToEndLabel` and `endToStartLabel`
say what they do, and they should. Compose leaves these actions to the app.

The background is left out while it is covered. When the row has gone it can be reached, so an "Undo" in it
works, and the row is left out instead.

## Differences from Android

- A swipe in a direction that is turned off is left to the view behind, so that swiping back from a page still
  works. Compose takes it and does nothing. If nobody wants it, a row with an action counts it as a tap, as
  any button on iOS does.
- `confirmDismissal` is Compose's deprecated `confirmValueChange`, asked once for each swipe instead of all the
  way through it.
