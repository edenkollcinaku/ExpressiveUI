# Loading indicator

A shape that spins while morphing through a sequence of others.

![The determinate indicator at 0%, 45% and 100%, and the contained variant, light and dark](Images/loading-indicator-overview.png)

```swift
ExpressiveLoadingIndicator()                 // spins until it goes away
ExpressiveLoadingIndicator(progress: 0.4)    // morphs by how far along you are
ExpressiveLoadingIndicator(contained: true)  // on a primaryContainer circle
```

## The shapes

![The seven shapes: soft burst, cookie 9, pentagon, pill, sunny, cookie 4, oval](Images/loading-indicator-shapes.png)

Those seven are `LoadingIndicatorDefaults.IndeterminateIndicatorPolygons`, in Material's own order.
The determinate indicator uses two — a circle opening into the soft burst — so its shape *is* its
progress.

Pass your own sequence to either:

```swift
ExpressiveLoadingIndicator(shapes: [.pill, .sunny, .oval])
```

## How the shapes are built

Android builds these with `androidx.graphics.shapes`: a `RoundedPolygon` is a list of vertices with
per-corner rounding, and a `Morph` matches the cubic curves of two polygons so one can be tweened
into the other.

The first of those is ported in full. `ExpressiveRoundedPolygon` holds all thirty-five of Material's
shapes exactly, as cubic curves — see [Shapes.md](Shapes.md) — and the seven the indicator uses come
from there rather than being defined twice.

What is *not* ported is `Morph`, which pairs up the cubics of two outlines before interpolating
them. The seven shapes here get a second, lossy reading instead: each is stored as a radius for
every angle, which works because every one of them is **star-shaped about its centre** — a ray from
the middle crosses the outline exactly once. That is also what makes morphing a straight
interpolation of radii at matching angles. A shape with a dent deep enough to hide part of itself
from the centre could not be stored this way, which is why the other twenty-eight are not here.

`ExpressiveMaterialShape` exists only for this morph, and offers only these seven, because only
these seven are star-shaped. To *draw* a Material shape rather than tween one, use
`ExpressiveMaterialShapes` — it has all thirty-five, exactly, and they are SwiftUI `Shape`s:

```swift
ExpressiveMaterialShapes.sunny
    .fill(.pink)
    .frame(width: 48, height: 48)
```

## The morph

![One morph sampled at 0, 25, 50, 75 and 100 percent](Images/loading-indicator-morph.png)

Nine lobes fading into ten do not line up, and their sum beats: the in-between grows small extra
bumps belonging to neither end. Compose avoids this by matching features before tweening. Here the
radii are blurred instead, by how far into the morph they are — peaking in the middle, vanishing at
both ends — so each shape is drawn exactly as defined and only the passage between them is softened.

## The motion

Two things run at once, deliberately out of step:

| | Period | Curve |
| --- | --- | --- |
| Whole shape turns | 4666ms per revolution | linear |
| Next shape in the sequence | every 650ms | spring, damping 0.6, stiffness 200 |

Each morph also brings a quarter turn of its own, on the same spring. Because the spring settles
before the next morph starts, the indicator keeps arriving somewhere and setting off again — which
is what stops it reading as a mechanical spinner.

The spring is spelled out as its own closed-form position rather than handed to `Animation.spring`,
because the indicator is drawn from a clock rather than from a state change: at any instant it has
to be able to say where the morph is, overshoot included.

Determinate, there is no clock: the shape is placed in the sequence by progress, and the whole thing
turns counterclockwise through half a revolution across the full run.

## Reduce motion

With Reduce Motion on, the spinning stops and the morphing continues — something still has to say
the app is working.

## Geometry and colour

| Token | Value |
| --- | --- |
| `ContainerWidth` / `ContainerHeight` | 48 |
| `ActiveSize` | 38 |
| `ActiveIndicatorColor` | `primary` |
| `ContainedActiveColor` | `onPrimaryContainer` |
| `ContainedContainerColor` | `primaryContainer` |
