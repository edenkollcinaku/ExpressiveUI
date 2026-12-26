# Scrollbar

Material 3's scrollbar, over any SwiftUI view that scrolls.

![A vertical and a horizontal scrollbar, each with its track coloured in](Images/scrollbar-overview.png)

```swift
ScrollView {
    LazyVStack { rows }
}
.expressiveScrollbar()
```

It shows where the content is and how much there is. A finger cannot take hold of it, which is what
Compose's name for it says: `nonInteractiveScrollbar`.

The platform's own indicators on that axis are hidden. The bar runs down the trailing edge, or along the
bottom with `.expressiveScrollbar(.horizontal)`, inside the safe area. When the content fits there is no
bar, and nor is there when the track is too short to hold the shortest thumb.

## Geometry

| Parameter | Value | From `NonInteractiveScrollbarDefaults` |
| --- | --- | --- |
| `thickness` | 4 | `Thickness` |
| `thumbMinLength` | 24 | `ThumbMinLength` |
| `thumbMaxLengthFraction` | 0.9 of the track | `ThumbMaxLengthFraction` |
| `mainAxisTrackInset` | 2 at each end | `MainAxisTrackInset` |
| `crossAxisTrackInset` | 0 | `CrossAxisTrackInset` |

The thumb is to the track as the viewport is to the content, between those two limits. Its ends are
round. The track's are square.

## Colour

| Part | Role |
| --- | --- |
| Thumb | `outline` at 70% |
| Track | none |

Give the track a colour to see it. `surfaceContainerHighest` is what the picture uses.

## Motion

The bar appears at once when the content moves. 0.4 seconds after it stops, the bar fades out over 0.25
with `FastOutSlowInEasing`. A screen that opens part of the way down does not show it, because nothing
has moved yet. `fades: false` keeps it on screen.

## Accessibility

VoiceOver does not see the bar. It reads and scrolls the content itself.

## Different from Android

- Compose is handed the scroll state. Here the bar finds the scroll view it is put on: through
  `onScrollGeometryChange` from iOS 18 and macOS 15, and by watching the platform's scroll view before
  them. Content that scrolls across from the right is always watched, because SwiftUI adds the insets
  to its offset there.
- Content pulled past its end leaves the thumb at the end of the track. Android's content does not move
  past its end.
- A very short track can want a longest thumb that is shorter than the shortest. Compose throws. Here
  the shortest wins.
- In a lazy stack the platform guesses the length of rows it has not made, so the thumb can change length
  as they are. Compose's does the same with a lazy list.
