# Loading indicator

A shape that spins while morphing through a sequence of others.

![The determinate indicator at 0%, 45% and 100%, and the contained variant, light and dark](Images/loading-indicator-overview.png)

```swift
ExpressiveLoadingIndicator()                 // spins until it goes away
ExpressiveLoadingIndicator(progress: 0.4)    // morphs by how far along you are
ExpressiveLoadingIndicator(contained: true)  // on a primaryContainer circle
```

Material suggests it for waits under five seconds. For anything longer, use
[a progress indicator](LinearProgressIndicator.md).

## The shapes

![The seven shapes: soft burst, cookie 9, pentagon, pill, sunny, cookie 4, oval](Images/loading-indicator-shapes.png)

Those seven are `LoadingIndicatorDefaults.IndeterminateIndicatorPolygons`, in Material's own order.
The determinate indicator uses two, a circle opening into the soft burst, so its shape *is* its
progress.

Pass your own sequence to either, from [Material's thirty-five](Shapes.md) or your own polygons:

```swift
ExpressiveLoadingIndicator(shapes: [ExpressiveMaterialShapes.heart, ExpressiveMaterialShapes.clover4Leaf])
```

## The morph

![One morph sampled at 0, 25, 50, 75 and 100 percent](Images/loading-indicator-morph.png)

Ten lobes become nine by pairing each with the nearest on the other shape and closing up the one left
over, which is why there is always a proper shape in between. It is an
[`ExpressiveMorph`](Shapes.md#morphing), the same one any view can use.

## The motion

Two things run at once, deliberately out of step:

| | Period | Curve |
| --- | --- | --- |
| Whole shape turns | 4666ms per revolution | linear |
| Next shape in the sequence | every 650ms | spring, damping 0.6, stiffness 200 |

Each morph also brings a quarter turn of its own, on the same spring. Because the spring settles
before the next morph starts, the indicator keeps arriving somewhere and setting off again, which is
what stops it reading as a mechanical spinner.

Compose lets that spring go as soon as it is within a tenth of where it is headed, which is 0.3
seconds in and just past it. The shape snaps the last of the way. It is cut off at the same place
here, since the small hitch is part of how the thing looks.

Determinate, there is no clock: the shape is placed in the sequence by its progress, and the whole
thing turns anticlockwise through half a revolution across the full run. It follows a changing
progress as it is; animate it with `ExpressiveProgressDefaults.animation` to have it glide.

## Geometry and colour

| Token | Value | Parameter |
| --- | --- | --- |
| `ContainerWidth` / `ContainerHeight` | 48 | `size` |
| `ActiveSize` | 38 | in proportion to the size |
| `ContainerShape` | full | `containerShape` |
| `ActiveIndicatorColor` | `primary` | `color` |
| `ContainedActiveColor` | `onPrimaryContainer` | `color` |
| `ContainedContainerColor` | `primaryContainer` | `containerColor` |

The shapes are drawn as large as they can be with the one that reaches furthest from its centre still
inside 38pt whichever way it is turned. For the seven that one is the oval, and the rest come out
about 33pt across.

## Accessibility

One element called "Loading" unless `accessibilityLabel` has something better, with its percentage
when determinate.

With Reduce Motion on, the spinning stops and the morphing continues: something still has to say the
app is working. Android has no such setting for it.

## The older shapes

`ExpressiveMaterialShape` is what a sequence was made of before shapes could be morphed properly. Its
seven values still work, in the initialiser that takes `shapes: [.pill, .sunny]`, and draw the same
polygons. Its `indeterminateSequence` and `determinateSequence` are the two sequences above, and
`morphedPath(index:progress:in:)` on an array of them draws one moment of a morph. That works the morph out
again on every call, which an `ExpressiveMorph` does once. New code can leave all of it alone.
