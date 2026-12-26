# Carousel

A row that scrolls sideways, and whose items change size as they pass through it. The list reads as
one object with a focus rather than as a strip of cards.

![The three layouts, in light and dark](Images/carousel-overview.png)

```swift
ExpressiveCarousel(photos, layout: .multiBrowse(preferredItemWidth: 186)) { photo in
    Image(photo.name).resizable().scaledToFill()
}
.frame(height: 205)
```

Give it a height; it takes the width it is offered.

## Layouts

| Layout | For | When you let go |
| --- | --- | --- |
| `.multiBrowse(preferredItemWidth:)` | Looking through many things: large items, a medium one, a small one | Lands on the next item |
| `.uncontained(itemWidth:)` | Items that must all be the same width, running past the edge | Glides and stops anywhere |
| `.centeredHero(preferredItemWidth:)` | A few things worth looking at one by one: a large item between two small ones | Lands on the next item |

`preferredItemWidth` is *preferred* because whole items have to fill the row exactly. 186pt in a 360pt
row stays 186. In a 402pt row it becomes 188.

A hero carousel without a preferred width gives the large item everything the small ones leave it.
Given one, a wide carousel fits several large items in the middle. With fewer than three items there is
no middle to speak of, and the large one sits at the start.

Two shorter initialisers cover the plain cases: `ExpressiveCarousel(photos, preferredItemWidth: 186)`
and `ExpressiveCarousel(photos, itemWidth: 186)`.

## Scrolling it from code

```swift
@StateObject private var carousel = ExpressiveCarouselState(currentItem: 2)

ExpressiveCarousel(photos, layout: .centeredHero(), state: carousel) { photo in
    Button { carousel.animateScrollToItem(photo.index) } label: { PhotoView(photo) }
        .buttonStyle(PhotoButtonStyle())
}

Stepper("Photo \(carousel.currentItem + 1)", value: $carousel.currentItem, in: 0...photos.count - 1)
```

`currentItem` is the item in focus, and setting it scrolls there. `scrollToItem(_:)` goes without the
animation. `isScrollInProgress` says whether it is moving, under a finger or by itself.

`currentItemOffsetFraction` is how far off its resting place the item is. It changes on every frame and
does not announce it, so a screen that holds the state is only drawn again for another item. Save both
numbers to bring a carousel back to exactly where it was.

The item stays in focus when the phone is turned. When the data shrinks past it, the last item takes
over. A state made before the data has loaded waits for it.

SwiftUI's `scrollDisabled(true)` leaves the scrolling to the state alone.

An item draws its own press. This is all it takes to give it Material's ripple, which is cut to the part
of the item that shows like the rest of it:

```swift
struct PhotoButtonStyle: ButtonStyle {
    @Environment(\.expressiveColors) private var colors

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .expressiveStateLayer(colors.onSurface, in: Rectangle(), isPressed: configuration.isPressed)
    }
}
```

## Letting go

`fling:` changes what happens then, for the few cases where the layout's own answer is wrong:

- `.singleAdvance` goes to the next item and no further, however hard the fling. A slow drag moves on
  once it has gone more than half an item, and goes back otherwise.
- `.multiBrowse` runs past as many items as the fling has the speed for, and lands on one.
- `.noSnap` glides to a stop.

The first two take a spring, `.singleAdvance(spring:)`, for how the item lands.

## Items that know their own size

An item is always laid out at its full width. It looks narrower because only the middle of it is
showing, so a photo is uncovered instead of squashed, and a caption in its corner is cut off. A second
argument to the content says what is showing:

```swift
ExpressiveCarousel(photos, layout: .multiBrowse()) { photo, item in
    PhotoView(photo)
        .overlay(alignment: .bottomLeading) {
            Text(photo.title)
                .padding(.leading, item.maskRect.minX + 16)
                .opacity(item.size > 100 ? 1 : 0)
        }
}
```

That is how the captions in the pictures on this page stay where they are. `size` is the width now,
`minSize` and `maxSize` are how far it goes, and `maskShape(_:)` fits any shape to the part that shows.

Items are clipped to `itemCornerRadius`. For another shape, set that to 0:

```swift
PhotoView(photo)
    .expressiveCarouselMaskClip(ExpressiveCornerShape(.full))
    .expressiveCarouselMaskBorder(colors.outline, in: ExpressiveCornerShape(.full))
```

## A row that is not a carousel

Items of different widths have no arrangement to be put in. They can still leave the way a carousel's
do, masked and drifting a little, in an ordinary scroll view:

```swift
ScrollView(.horizontal) {
    LazyHStack(spacing: 8) {
        ForEach(photos) { photo in
            PhotoView(photo).expressiveCarouselParallaxItem(width: photo.width, height: 205)
        }
    }
    .padding(.horizontal, 16)
}
.expressiveCarouselParallax()
.frame(height: 221)
```

`.expressiveCarouselParallax(.vertical)` is the same for a list or a grid. A tall item keeps a quarter
of its width on the way out, a square one a third and a wide one half.

## How it works

Items do not own their sizes. The **viewport** owns a list of keylines, which are positions with sizes
attached, and an item takes whichever size belongs to wherever it has scrolled to. That inversion is
the component.

The arrangement is searched for rather than chosen. A small item wants to be a third of a large one, a
medium item wants to be halfway between them, and Material tries every plausible count of each, fitting
the candidates to the row by bending the small items first, then the medium ones, then the large ones.
Whichever bent the large item least is the one you see.

### The ends

![The same five items at the start of the list, in the middle and at the end](Images/carousel-ends.png)

The default arrangement puts the large items at the start. Left alone, the last item could never be
large. So the strategy works out a *step* per keyline, each one moving a keyline from one side of the
large items to the other, and scrolling near either end goes from step to step. At the end of the list
the arrangement has turned itself around.

`contentPadding` belongs to the two ends as well. It is there before the first item and after the last
one, and in between items run to the edge.

## Geometry

| Compose | Value |
| --- | --- |
| `CarouselDefaults.MinSmallItemSize` | 40 |
| `CarouselDefaults.MaxSmallItemSize` | 56 |
| `CarouselDefaults.AnchorSize` | 10, the size of an item just out of view |
| `MediumLargeItemDiffThreshold` | 0.85, how close to a large item a medium one may get |
| `Shapes.extraLarge` | 28, the corners of an item |

The corners are circular arcs, and a narrow item gets half its width. The gap between items is 8 here.
Compose leaves it at 0 for the caller to set, and 8 is what its samples set it to.

## Motion

Nothing here uses the motion scheme, on Android or here: this is scrolling, not an animation.

| Movement | Physics |
| --- | --- |
| Gliding | Android's own friction, 0.015, and its spline. 1000pt per second goes 194pt in 0.56s |
| Landing on an item | A spring of stiffness 400 without a bounce, that stops the moment it arrives |
| `animateScrollToItem` | A spring of stiffness 1500 without a bounce, or the one you pass |
| Pulling past the end | Android's stretch: the row gets up to 3% wider and lets go with a spring of stiffness 608, damping 0.98 |

A fling is anything over 400pt per second. Items keep changing size all the way, because the size
follows the position and not the finger. A finger that lands on a moving carousel catches it where it
is, and the item underneath does not take that for a tap.

At its ends an iOS scroll view comes away from the edge. This one does what Android does: a finger that
goes on stretches the row a little, and a fling that gets there stops dead.

## Sharing the finger

A drag that starts out vertical goes to the page behind the carousel. In a pager, a carousel that has
reached its end lets the pager have the drag. A drag that starts on a button scrolls and does not press
it.

On a Mac and an iPad, a two-finger swipe on a trackpad scrolls. On a Mac, one notch of a sideways wheel
is one item, or 64pt when uncontained. A wheel without notches takes the row along, and the row lands on
an item when the wheel stops. The mouse can drag the row, which it cannot on Android.

## Accessibility

VoiceOver reads "Item 2 of 5" before each item, and `accessibilityItemLabel` changes the words. A swipe
with three fingers goes to the next item or back. When the keyboard moves to something inside an item
that is cut off, that item comes into focus.

Only the items in view and two either side of them are built, so a list of thousands costs what a list
of ten does. An item that does not read its own size is not evaluated again while it scrolls.

## Differences from Android

- Items are rounded by themselves. In Compose each item asks for `maskClip`.
- The vertical carousel is left out. Compose has one that is not public.
- In a right-to-left layout Compose masks the parallax row on the wrong side of an item. Here it is the
  side the item leaves by.
- Compose gives an item in a parallax row that is exactly square, or exactly 16:9, the mask of a tall one,
  because its ranges leave those two ratios out. Here they fall between their neighbours.
- Sent to the last of a row of uncontained items, Compose can stop with that item still cut off. Here the
  last item rests at the end of the row, as it does in the other two layouts.

## What was ported

From `androidx.compose.material3.carousel`, and the parts of `androidx.compose.foundation` and of
Android itself that its pager stands on:

| This | Compose |
| --- | --- |
| `CarouselArrangement` | `Arrangement` |
| `CarouselKeyline`, `CarouselKeylineList` | `Keyline`, `KeylineList` |
| `multiBrowseKeylineList`, `uncontainedKeylineList`, `heroKeylineList` | the functions of the same names |
| `CarouselStrategy` | `Strategy`, `getSnapPositionOffset` |
| `CarouselMetrics` | `Modifier.carouselItem`, `calculateFinalSnappingBound` |
| `CarouselDecay` | `FlingCalculator`, `AndroidFlingSpline` |
| `CarouselMotion` | `SpringSimulation`, `SnapFlingBehavior` |
| `CarouselStretch` | `android.widget.EdgeEffect` |
| `CarouselParallax` | `carouselParallaxScrollEffect` |
