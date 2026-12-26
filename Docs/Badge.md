# Badge

A dot that says something is new, or a pill with a number or a word in it.

![A dot, 3, 24 and 999+ on icons, in light and dark](Images/badge-overview.png)

```swift
Image(systemName: "bell.fill")
    .expressiveBadge(unread, accessibilityLabel: "\(unread) new notifications")
```

`expressiveBadge` is Compose's `BadgedBox`. The view keeps its size and its place: the badge is drawn
over it and takes up no room, so a row of icons does not shift when one of them gets news.

## What goes in it

| Call | What it draws |
| --- | --- |
| `.expressiveBadge()` | The dot. Pass a `Bool` to show it only some of the time. |
| `.expressiveBadge(3)` | The number, and nothing at all for 0. |
| `.expressiveBadge("New")` | The word, and nothing for nil. |
| `.expressiveBadge { ... }` | A badge you build, usually an `ExpressiveBadge`. |

A number over `maximum` is that maximum and a plus sign, so 1200 is "999+". Material asks for four
characters at the most, and the plus sign is one of them.

`ExpressiveBadge` is the badge by itself, for a place that is not the corner of something, such as
the end of a row:

```swift
HStack {
    Text("Inbox")
    Spacer()
    ExpressiveBadge(24)
}
```

## Placement

![The dot 6 in and 6 down from the corner, the number 12 in and 14 down](Images/badge-placement.png)

Both distances are measured from the anchor's top trailing corner. One goes in to where the badge
starts, the other down to where it ends. A wide badge therefore grows outwards, away from the icon.
From right to left the whole arrangement is mirrored, and "99+" is set as "+99", as on Android.

## Geometry

| Token | Value |
| --- | --- |
| `Size` | 6 |
| `LargeSize` | 16, the least a badge with content measures either way |
| `Shape`, `LargeShape` | corner full |
| `BadgeWithContentHorizontalPadding` | 4 |
| `BadgeOffset` | 6 in, 6 down |
| `BadgeWithContentHorizontalOffset` | 12 |
| `BadgeWithContentVerticalOffset` | 14 |

Compose decides which pair of offsets to use from the badge's width, and so does this: anything wider
than 6 is placed as a badge with content.

## Colour

`error`, with its text in `onError`. Set `color` to another role of the theme and the text follows it
to the matching one. For a colour of your own set `contentColor` too; without it the text takes
whatever colour is in effect around the badge.

Text is `labelSmall`.

## Accessibility

Say what the badge means with `accessibilityLabel`. It is read in place of the number, which means
little on its own. On an icon in a button the two are read together: "Inbox, 3 unread". A dot
without a label is not read out at all, because there is nothing to say about it.

The text grows with the reader's font size and the pill grows around it. The dot stays 6pt.

A touch goes through the badge to what is beneath it.
