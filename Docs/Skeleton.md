# Skeleton

Material 3's skeleton loader: the shapes of what is on its way, with a slow pulse across them.

![A card while it loads and once it has, in light and dark](Images/skeleton-overview.png)

```swift
ArticleRow(article ?? .placeholder)
    .expressiveSkeleton(article == nil)
```

It goes on any view. The shapes are SwiftUI's own redaction: text becomes bars of its own length,
and an image a block of its own size. Give the view something of about the right size to draw, such
as a placeholder of the same type.

Colours and shapes you draw yourself are left as they are. To keep a piece of text or an image as
well, mark it `.unredacted()`.

## The pulse

![The band at five points on its way across](Images/skeleton-pulse.png)

A band goes from the top left to the bottom right, and takes the shapes towards `surface` as it
passes: lighter in light, darker in dark. It is drawn over the shapes only, not over the gaps between
them. Read right to left, it starts at the top right.

Material describes the pulse and gives no numbers for it, so these are this library's:

| | |
| --- | --- |
| Time to cross | 1000ms, `ExtraLong4` |
| Rest before the next | 500ms, `Long2` |
| Width of the band | 60% of the diagonal |
| Strength | 60% `surface` at the middle |

It runs off the clock, so every skeleton on the screen pulses together, however late it came.

## Loaded

![The content fading in over the shapes](Images/skeleton-loaded.png)

The content fades in over the shapes in 250ms, on standard decelerate. The shapes only start to go
after 100ms, when the content all but covers them, so nothing behind the view shows through.

Redacted text is a little wider than the text itself, and can take one more line. The view is then as
tall as the shapes until it has loaded.

## Accessibility

- VoiceOver reads "Loading" in place of the shapes. Pass `label` to say what is loading:
  `.expressiveSkeleton(article == nil, label: Text("Loading the article"))`.
- With Reduce Motion on the shapes stay still, and the content still fades in.
- Nothing in the view takes a touch while it loads.

## Where to start the loading

The view is drawn twice while it loads, once as it will be and once as shapes. Start the loading from
outside it, since a `task` inside would run twice. What the view keeps in its own `@State` is the same
before and after.
