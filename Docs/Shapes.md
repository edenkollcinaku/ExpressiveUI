# Shapes

Material 3 Expressive's thirty-five shapes, as SwiftUI `Shape`s.

![All thirty-five Material shapes](Images/shapes-overview.png)

```swift
Image("album")
    .resizable()
    .aspectRatio(1, contentMode: .fill)
    .frame(width: 56, height: 56)
    .clipShape(ExpressiveMaterialShapes.cookie9Sided)

ExpressiveMaterialShapes.heart
    .fill(.pink)
    .frame(width: 48, height: 48)
```

Each is an `ExpressiveRoundedPolygon`, which conforms to `Shape` — so anywhere SwiftUI takes a
shape, one of these goes.

## The set

| | | | |
| --- | --- | --- | --- |
| `circle` | `square` | `slanted` | `arch` |
| `semiCircle` | `oval` | `pill` | `triangle` |
| `arrow` | `fan` | `diamond` | `clamShell` |
| `pentagon` | `gem` | `sunny` | `verySunny` |
| `cookie4Sided` | `cookie6Sided` | `cookie7Sided` | `cookie9Sided` |
| `cookie12Sided` | `clover4Leaf` | `clover8Leaf` | `burst` |
| `softBurst` | `boom` | `softBoom` | `flower` |
| `puffy` | `puffyDiamond` | `ghostish` | `pixelCircle` |
| `pixelTriangle` | `bun` | `heart` | |

`ExpressiveMaterialShapes.all` is every one in the order Material's own reference image lays them
out, and `.named` pairs each with its name — both for building a gallery or a picker:

```swift
LazyVGrid(columns: Array(repeating: GridItem(), count: 5)) {
    ForEach(ExpressiveMaterialShapes.named, id: \.name) { entry in
        entry.shape
            .fill(.tint)
            .aspectRatio(1, contentMode: .fit)
    }
}
```

## Sizing

Every shape is **normalised**: moved and scaled to sit inside the unit square, centred in whichever
direction has room over. Two consequences:

- Swapping one shape for another never changes the size of what is drawn. That is the point of it —
  a component can change shape on press without changing footprint.
- A shape fills the frame it is given, in each direction separately. A heart in a 100×40 frame is a
  wide heart, not a heart with space either side. This is what Android's `RoundedPolygon.toShape`
  does too. Give it a square frame, or `.aspectRatio(1, contentMode: .fit)`, when you want the
  shape's own proportions.

A drawn shape sits a hair inside its frame rather than exactly on it. Normalisation works from the
box around the curves' control points, which is slightly wider than the box around the curves those
points steer. The same box is what is centred in the frame. Android does both, and matching it is
what puts every one of the thirty-five on the same pixels.

`approximateBounds()` gives that box, and `maxBounds()` the square a polygon stays inside however it
is turned about its centre, which is the room to leave for one that spins.

## Building your own

`ExpressiveRoundedPolygon` is the general type, and is public:

```swift
let chevron = ExpressiveRoundedPolygon(
    vertices: [
        CGPoint(x: 0, y: -1), CGPoint(x: 1, y: 0),
        CGPoint(x: 0, y: 1), CGPoint(x: 0.4, y: 0)
    ],
    rounding: ExpressiveCornerRounding(radius: 0.2, smoothing: 0.5)
).normalized()
```

with the same factories Android has — `.regular(sides:)`, `.circle(sides:)`, `.rectangle(width:height:)`,
`.star(pointsPerRadius:innerRadius:)` — and `.rotated(byDegrees:)`, `.scaled(x:y:)` and
`.normalized()` to arrange the result. `cubics` gives the outline as Bézier segments if you want to
draw or measure it yourself. Each is an `ExpressiveCubic`, with its two ends in `anchor0` and `anchor1`,
the controls between them in `control0` and `control1`, and `point(at:)` for a place along it.

An outline starts wherever its first corner is. That only matters to something drawn along it, such
as a trimmed stroke, and `shape(startAngle:)` turns the polygon until it starts where you say, in
degrees clockwise from the trailing edge:

```swift
ExpressiveMaterialShapes.cookie9Sided
    .shape(startAngle: 270)
    .trim(from: 0, to: progress)
    .stroke(.tint, lineWidth: 4)
```

A corner radius is an **absolute distance in the polygon's own coordinates**, not a fraction. The
factories build in a box from -1 to 1 about the origin, so a radius of `0.2` there is a tenth of the
width. Transforming a polygon scales its rounding along with it.

### Smoothing

`ExpressiveCornerRounding` takes a radius *and* a smoothing, from 0 to 1. At 0 the corner is a plain
circular arc between its two edges. Above that, the arc shortens and a flanking curve either side
carries the curvature out into the edges; at 1 there is no arc left and the two flanking curves meet
in the middle.

It is the squircle difference — whether a corner reads as "a circle was cut into this" or as one
continuous curve. Seven of Material's shapes ask for it: slanted, fan, arrow, diamond, gem,
ghost-ish and soft boom.

## How the shapes are built

These are not traced from the reference image. `MaterialShapes` describes each shape exactly — a
handful of vertices with per-corner radii and smoothing, repeated around the centre, or a star of so
many points at so deep an inner radius — and those figures are what is used here, fed through a port
of the same corner solver Android uses.

Two details of that solver change the silhouette and are worth naming:

- **Edges are shared between the corners at their ends.** Before any corner is drawn, each edge is
  asked whether it can hold what the corners at both ends want from it. If it cannot, rounding is
  served first and smoothing gets whatever is left — so a shape that is too tight loses its squircle
  before it loses its radius, and a deep star rounds cleanly instead of folding through itself.
- **The radius is set by the tighter of a corner's two sides**, with the looser side's slack going
  to smoothing rather than to a bigger arc. That keeps a corner symmetric when its two edges are not.

Material's numbers are hand-tuned rather than idealised, and the port keeps them that way: the
pentagon's three published points sit 0.509, 0.547 and 0.573 from the centre, so it is a pentagon
that is mirror-symmetric without being quite regular. Rounding that off would be drawing a different
shape.

## Morphing

![Three pairs of shapes morphing into one another](Images/shapes-morph.png)

Any shape turns into any other through an `ExpressiveMorph`:

```swift
private static let morph = ExpressiveMorph(
    from: ExpressiveMaterialShapes.circle,
    to: ExpressiveMaterialShapes.cookie9Sided
)

Self.morph
    .shape(progress: isPlaying ? 1 : 0)
    .fill(.tint)
    .frame(width: 96, height: 96)
    .animation(motion.defaultSpatial, value: isPlaying)
```

`shape(progress:)` is a SwiftUI `Shape` whose progress animates, so it can be filled, stroked or
clipped to. A spring that overshoots carries the outline a little past where it was going, as it does
on Android.

Pairing two outlines up takes about a millisecond and drawing them takes next to nothing, so make a
morph once and keep it, in a `static let` or in `@State`.

It is a port of `androidx.graphics.shapes`' `Morph`. Every corner is paired with the nearest on the
other shape that points the same way, in or out. The curves in between are cut until both outlines
have the same number, and from there each point has one straight line to travel along. Shapes with
different numbers of corners therefore open and close the ones left over, instead of wobbling through
something that is neither.

Give it normalised shapes: all of `ExpressiveMaterialShapes` are, and `.normalized()` does it for one
of your own. `cubics(at:)` gives any moment of a morph as Bézier segments, and `path(at:)` as a
`Path` in the unit square.
