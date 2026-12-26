import CoreGraphics
import Foundation
import SwiftUI

/// A closed shape built from vertices with per-corner rounding —
/// `androidx.graphics.shapes.RoundedPolygon`.
///
/// This is the type all of Material's shapes are expressed in. A polygon is a ring of vertices;
/// each carries an ``ExpressiveCornerRounding`` saying how its corner is cut, and the result is
/// stored as a list of cubic Bézier segments: three per rounded corner — a flanking curve, an arc,
/// another flanking curve — and one straight run per edge between them. It also remembers which of
/// them make up a corner, which is what ``ExpressiveMorph`` pairs two shapes up by.
///
/// It conforms to `Shape`, so a polygon is usable anywhere SwiftUI wants one:
///
/// ```swift
/// Image("portrait")
///     .resizable()
///     .clipShape(ExpressiveMaterialShapes.clover4Leaf)
///
/// ExpressiveMaterialShapes.heart
///     .fill(.pink)
///     .frame(width: 48, height: 48)
/// ```
///
/// ## Space, and what a radius means
///
/// A corner radius is an absolute distance in the polygon's own coordinates, not a fraction of the
/// shape. The factories here build in a box from -1 to 1 about the origin, Android's convention, so
/// a radius of `0.2` there is a tenth of the width. Transforming a polygon scales its rounding with
/// it, so the proportions survive.
///
/// ``normalized()`` moves and scales a polygon to sit inside the unit square, centred in whichever
/// direction has room to spare. Every shape in ``ExpressiveMaterialShapes`` is normalised, and
/// drawing assumes it: `path(in:)` maps the unit square onto the rect it is given. That is Android's
/// behaviour too, and it means a shape stretches to the frame it is in rather than keeping its
/// aspect — put it in a square frame, or use `.aspectRatio(1, contentMode: .fit)`, to keep a heart
/// from becoming a wide heart.
public struct ExpressiveRoundedPolygon: Hashable, Sendable {
    /// The outline, in order, as cubic segments, each starting where the last one ended.
    ///
    /// It begins in the middle of the first corner's arc rather than at the edge of it, which is
    /// where Android begins, and it leaves out segments of no length: a sharp corner is simply where
    /// two edges meet.
    public let cubics: [ExpressiveCubic]

    /// The corners and the edges between them, in turn.
    let features: [ShapeFeature]

    let centrePoint: ShapePoint

    /// The point the shape is considered to be arranged around. Rotation turns about it, and it is
    /// what a morph matches shapes up by. It is not necessarily the centre of the bounding box: a
    /// shape like the arch is deliberately built off-centre.
    public var centre: CGPoint { centrePoint.cgPoint }

    init(features: [ShapeFeature], centre: ShapePoint) {
        self.features = features
        self.cubics = ShapeFeature.outline(of: features)
        self.centrePoint = centre
    }

    // MARK: - Building

    /// A polygon through `vertices`, each corner rounded by `perVertexRounding` if given and by
    /// `rounding` otherwise.
    ///
    /// Corners are solved together rather than one at a time, because two of them share the edge
    /// between: a corner is cut back only as far as its neighbour leaves room for. Rounding is
    /// served before smoothing throughout — a corner that cannot have both gets its full arc and as
    /// much smoothing as is left, which is why a deep star rounds cleanly instead of folding
    /// through itself.
    ///
    /// - Parameters:
    ///   - vertices: at least three, in order around the shape.
    ///   - rounding: applied to every corner that `perVertexRounding` does not name.
    ///   - perVertexRounding: one entry per vertex, or `nil` to use `rounding` throughout.
    ///   - centre: the point the shape is arranged around. Defaults to the mean of the vertices.
    public init(
        vertices: [CGPoint],
        rounding: ExpressiveCornerRounding = .unrounded,
        perVertexRounding: [ExpressiveCornerRounding]? = nil,
        centre: CGPoint? = nil
    ) {
        self.init(
            points: vertices.map(ShapePoint.init),
            rounding: rounding,
            perVertexRounding: perVertexRounding,
            centre: centre.map(ShapePoint.init)
        )
    }

    init(
        points: [ShapePoint],
        rounding: ExpressiveCornerRounding = .unrounded,
        perVertexRounding: [ExpressiveCornerRounding]? = nil,
        centre: ShapePoint? = nil
    ) {
        precondition(points.count >= 3, "A polygon needs at least three vertices")
        precondition(
            perVertexRounding == nil || perVertexRounding?.count == points.count,
            "perVertexRounding must have one entry per vertex"
        )

        let count = points.count
        let corners = (0..<count).map { index -> RoundedCorner in
            RoundedCorner(
                previous: points[(index + count - 1) % count],
                vertex: points[index],
                next: points[(index + 1) % count],
                rounding: perVertexRounding?[index] ?? rounding
            )
        }

        // Each edge is shared by the corners at its two ends, so the two of them have to divide it.
        // For edge `index`, running from corner `index` to corner `index + 1`: how much of the
        // rounding each may take, and then how much of the smoothing. Rounding comes first and
        // smoothing only gets what rounding did not need, so a tight shape loses its squircle
        // before it loses its radius.
        let cutAdjustments = (0..<count).map { index -> (round: Float, cut: Float) in
            let next = (index + 1) % count
            let wantedRoundCut = corners[index].expectedRoundCut + corners[next].expectedRoundCut
            let wantedCut = corners[index].expectedCut + corners[next].expectedCut
            let edge = (points[index] - points[next]).length

            if wantedRoundCut > edge {
                return (wantedRoundCut > 0 ? edge / wantedRoundCut : 0, 0)
            } else if wantedCut > edge {
                return (1, (edge - wantedRoundCut) / (wantedCut - wantedRoundCut))
            } else {
                return (1, 1)
            }
        }

        var outline: [[ExpressiveCubic]] = []
        outline.reserveCapacity(count)
        for index in 0..<count {
            // One allowance per side of the corner: the edge coming in, then the edge going out.
            let allowed = (0...1).map { side -> Float in
                let adjustment = cutAdjustments[(index + count - 1 + side) % count]
                let corner = corners[index]
                return corner.expectedRoundCut * adjustment.round
                    + (corner.expectedCut - corner.expectedRoundCut) * adjustment.cut
            }
            outline.append(corners[index].cubics(allowedCut0: allowed[0], allowedCut1: allowed[1]))
        }

        // The corners, with a straight run joining each to the next.
        var features: [ShapeFeature] = []
        for index in 0..<count {
            let next = (index + 1) % count
            let arriving = points[index] - points[(index + count - 1) % count]
            let leaving = points[next] - points[index]
            features.append(.corner(outline[index], isConvex: arriving.turnsClockwise(to: leaving)))
            guard let from = outline[index].last, let to = outline[next].first else { continue }
            features.append(.edge(.straightLine(from.end, to.start)))
        }

        let resolvedCentre = centre ?? ShapePoint(
            points.reduce(0) { $0 + $1.x } / Float(count),
            points.reduce(0) { $0 + $1.y } / Float(count)
        )

        self.init(features: features, centre: resolvedCentre)
    }

    // MARK: - Factories

    /// A regular polygon of `sides` vertices at `radius` about `centre`, the first at the trailing
    /// edge and the rest anticlockwise — `RoundedPolygon(numVertices:)`.
    public static func regular(
        sides: Int,
        radius: Double = 1,
        centre: CGPoint = .zero,
        rounding: ExpressiveCornerRounding = .unrounded,
        perVertexRounding: [ExpressiveCornerRounding]? = nil
    ) -> ExpressiveRoundedPolygon {
        precondition(sides >= 3, "A polygon needs at least three vertices")
        let origin = ShapePoint(centre)
        let points = (0..<sides).map { index in
            ShapePoint.radial(radius: Float(radius), radians: shapePi / Float(sides) * 2 * Float(index)) + origin
        }
        return ExpressiveRoundedPolygon(
            points: points,
            rounding: rounding,
            perVertexRounding: perVertexRounding,
            centre: origin
        )
    }

    /// A circle, as a polygon of `sides` vertices rounded until its edges close up —
    /// `RoundedPolygon.circle`.
    ///
    /// The vertices sit a little outside `radius` so that the arcs between them pass through it:
    /// the rounding is measured from the corner inward, so a polygon whose corners lie *on* the
    /// circle would round to something smaller than one.
    public static func circle(
        sides: Int = 8,
        radius: Double = 1,
        centre: CGPoint = .zero
    ) -> ExpressiveRoundedPolygon {
        precondition(sides >= 3, "A circle needs at least three vertices")
        let theta = shapePi / Float(sides)
        return regular(
            sides: sides,
            radius: Double(Float(radius) / Float(cos(Double(theta)))),
            centre: centre,
            rounding: ExpressiveCornerRounding(radius: radius)
        )
    }

    /// A rectangle about `centre`, corners rounded — `RoundedPolygon.rectangle`.
    ///
    /// `perVertexRounding`, when given, runs bottom-right, bottom-left, top-left, top-right, which
    /// is the order the vertices are built in.
    public static func rectangle(
        width: Double = 2,
        height: Double = 2,
        rounding: ExpressiveCornerRounding = .unrounded,
        perVertexRounding: [ExpressiveCornerRounding]? = nil,
        centre: CGPoint = .zero
    ) -> ExpressiveRoundedPolygon {
        let origin = ShapePoint(centre)
        let left = origin.x - Float(width) / 2
        let top = origin.y - Float(height) / 2
        let right = origin.x + Float(width) / 2
        let bottom = origin.y + Float(height) / 2
        return ExpressiveRoundedPolygon(
            points: [
                ShapePoint(right, bottom),
                ShapePoint(left, bottom),
                ShapePoint(left, top),
                ShapePoint(right, top)
            ],
            rounding: rounding,
            perVertexRounding: perVertexRounding,
            centre: origin
        )
    }

    /// A star: `pointsPerRadius` spikes at `radius`, dipping to `innerRadius` between them —
    /// `RoundedPolygon.star`.
    public static func star(
        pointsPerRadius: Int,
        radius: Double = 1,
        innerRadius: Double = 0.5,
        rounding: ExpressiveCornerRounding = .unrounded,
        innerRounding: ExpressiveCornerRounding? = nil,
        perVertexRounding: [ExpressiveCornerRounding]? = nil,
        centre: CGPoint = .zero
    ) -> ExpressiveRoundedPolygon {
        precondition(radius > 0 && innerRadius > 0, "Both star radii must be greater than zero")
        precondition(innerRadius < radius, "innerRadius must be less than radius")

        var rounds = perVertexRounding
        if rounds == nil, let innerRounding {
            rounds = (0..<pointsPerRadius).flatMap { _ in [rounding, innerRounding] }
        }

        let origin = ShapePoint(centre)
        var points: [ShapePoint] = []
        points.reserveCapacity(pointsPerRadius * 2)
        for index in 0..<pointsPerRadius {
            let step = shapePi / Float(pointsPerRadius)
            points.append(.radial(radius: Float(radius), radians: step * 2 * Float(index)) + origin)
            points.append(.radial(radius: Float(innerRadius), radians: step * (2 * Float(index) + 1)) + origin)
        }
        return ExpressiveRoundedPolygon(
            points: points,
            rounding: rounding,
            perVertexRounding: rounds,
            centre: origin
        )
    }

    // MARK: - Transforming

    func transformed(_ transform: (ShapePoint) -> ShapePoint) -> ExpressiveRoundedPolygon {
        ExpressiveRoundedPolygon(
            features: features.map { $0.transformed(transform) },
            centre: transform(centrePoint)
        )
    }

    /// The same shape, scaled about the origin.
    public func scaled(x: Double, y: Double) -> ExpressiveRoundedPolygon {
        transformed { ShapePoint($0.x * Float(x), $0.y * Float(y)) }
    }

    /// The same shape, turned `degrees` clockwise about its ``centre``.
    ///
    /// Not to be confused with a start angle, which turns a shape until its outline *begins* at a
    /// given angle, however far that is: see ``path(startAngle:)``.
    public func rotated(byDegrees degrees: Double) -> ExpressiveRoundedPolygon {
        guard degrees != 0 else { return self }
        let origin = centrePoint
        return transformed { $0.rotated(byDegrees: degrees, around: origin) }
    }

    /// The same shape, moved and scaled to sit inside the unit square, centred in whichever
    /// direction has space over — `RoundedPolygon.normalized`.
    ///
    /// Material's shapes are all stored this way, which is what makes them interchangeable: a
    /// component can swap one for another without the thing it draws changing size.
    public func normalized() -> ExpressiveRoundedPolygon {
        let bounds = cubics.controlBounds()
        let width = bounds.maxX - bounds.minX
        let height = bounds.maxY - bounds.minY
        let side = Swift.max(width, height)
        guard side > 0 else { return self }
        let offsetX = (side - width) / 2 - bounds.minX
        let offsetY = (side - height) / 2 - bounds.minY
        return transformed { ShapePoint(($0.x + offsetX) / side, ($0.y + offsetY) / side) }
    }

    // MARK: - Measuring and drawing

    /// The box around every anchor and control point of the outline.
    ///
    /// Looser than the tightest box around the curves themselves, because a control point sits off
    /// the curve it steers. It is deliberately this figure rather than the exact one:
    /// ``normalized()`` is defined in terms of it upstream, so using the tight box would place
    /// Material's own shapes a fraction differently from Android's.
    public func approximateBounds() -> (minX: Double, minY: Double, maxX: Double, maxY: Double) {
        let bounds = cubics.controlBounds()
        return (Double(bounds.minX), Double(bounds.minY), Double(bounds.maxX), Double(bounds.maxY))
    }

    /// The square, about ``centre``, that holds the shape however it is turned —
    /// `RoundedPolygon.calculateMaxBounds`.
    ///
    /// Something that spins a shape needs this rather than ``approximateBounds()``, or the shape
    /// leaves its box a quarter of the way round.
    public func maxBounds() -> (minX: Double, minY: Double, maxX: Double, maxY: Double) {
        let reach = Double(cubics.reduce(0) { furthest, cubic in
            Swift.max(
                furthest,
                (cubic.start - centrePoint).lengthSquared,
                (cubic.location(at: 0.5) - centrePoint).lengthSquared
            )
        }.squareRoot())
        let (x, y) = (Double(centrePoint.x), Double(centrePoint.y))
        return (x - reach, y - reach, x + reach, y + reach)
    }

    /// The outline in the polygon's own coordinates.
    public func path() -> Path {
        Path(outline: cubics)
    }

    /// The outline in the polygon's own coordinates, turned about its ``centre`` until it begins at
    /// `startAngle` — `RoundedPolygon.toPath(startAngle)`.
    ///
    /// The angle is in degrees clockwise from the trailing edge, so 270 begins at the top. It
    /// matters when the outline is drawn part of the way round, with `trim(from:to:)` say. As on
    /// Android, 0 means the shape is left as it is rather than turned to begin at the trailing edge.
    public func path(startAngle: Double) -> Path {
        Path(outline: cubics.turned(toStartAt: startAngle, around: centrePoint))
    }

    /// The polygon as a shape that begins drawing at `startAngle` and fills its frame —
    /// `RoundedPolygon.toShape(startAngle)`.
    public func shape(startAngle: Double) -> some Shape {
        ExpressiveOutlineShape(outline: cubics.turned(toStartAt: startAngle, around: centrePoint))
    }
}

/// An outline in the unit square, as a shape that fills its frame.
struct ExpressiveOutlineShape: Shape {
    let outline: [ExpressiveCubic]

    func path(in rect: CGRect) -> Path {
        Path(outline: outline.filling(rect))
    }
}

extension Path {
    init(outline cubics: [ExpressiveCubic]) {
        self.init()
        guard let first = cubics.first else { return }
        move(to: first.anchor0)
        for cubic in cubics {
            addCurve(to: cubic.anchor1, control1: cubic.control0, control2: cubic.control1)
        }
        closeSubpath()
    }
}

extension Array where Element == ExpressiveCubic {
    /// The outline turned about `pivot` until it starts at `angle` degrees. An angle of 0 is
    /// Compose's way of asking for no turn at all.
    func turned(toStartAt angle: Double, around pivot: ShapePoint) -> [ExpressiveCubic] {
        guard angle != 0, let first else { return self }
        let turn = angle - Double((first.start - pivot).angleDegrees)
        return map { $0.transformed { $0.rotated(byDegrees: turn, around: pivot) } }
    }

    /// The unit square mapped onto `rect`, and the outline then centred on it.
    ///
    /// It is centred by the box around its control points and not by the tighter one around its
    /// curves, because that is the box Android's `Path.getBounds` gives. They differ enough to see
    /// on a shape that is not the same on both sides, such as the pentagon.
    func filling(_ rect: CGRect) -> [ExpressiveCubic] {
        guard rect.width > 0, rect.height > 0 else { return [] }
        let scaled = map { cubic in
            cubic.transformed { ShapePoint($0.x * Float(rect.width), $0.y * Float(rect.height)) }
        }
        let box = scaled.controlBounds()
        let offset = ShapePoint(
            Float(rect.midX) - (box.minX + box.maxX) / 2,
            Float(rect.midY) - (box.minY + box.maxY) / 2
        )
        return scaled.map { $0.transformed { $0 + offset } }
    }

    /// The box around every anchor and control point.
    func controlBounds() -> (minX: Float, minY: Float, maxX: Float, maxY: Float) {
        guard let first = first?.approximateBounds() else { return (0, 0, 0, 0) }
        return dropFirst().reduce(first) { box, cubic in
            let bounds = cubic.approximateBounds()
            return (
                Swift.min(box.minX, bounds.minX), Swift.min(box.minY, bounds.minY),
                Swift.max(box.maxX, bounds.maxX), Swift.max(box.maxY, bounds.maxY)
            )
        }
    }
}

/// A corner of a polygon, or the edge between two of them — `androidx.graphics.shapes.Feature`.
enum ShapeFeature: Hashable, Sendable {
    /// The curves of one corner, and whether it points out of the shape or into it.
    case corner([ExpressiveCubic], isConvex: Bool)
    case edge(ExpressiveCubic)

    var cubics: [ExpressiveCubic] {
        switch self {
        case .corner(let cubics, _): return cubics
        case .edge(let cubic): return [cubic]
        }
    }

    func transformed(_ transform: (ShapePoint) -> ShapePoint) -> ShapeFeature {
        switch self {
        case .corner(let cubics, let isConvex):
            return .corner(cubics.map { $0.transformed(transform) }, isConvex: isConvex)
        case .edge(let cubic):
            return .edge(cubic.transformed(transform))
        }
    }

    /// The features laid end to end: starting halfway round the first corner, without the segments
    /// that have no length, and closing exactly on the point it started from.
    static func outline(of features: [ShapeFeature]) -> [ExpressiveCubic] {
        guard let first = features.first?.cubics else { return [] }

        let ordered: [ExpressiveCubic]
        if first.count == 3 {
            let (arriving, leaving) = first[1].split(at: 0.5)
            ordered = [leaving, first[2]] + features.dropFirst().flatMap(\.cubics) + [first[0], arriving]
        } else {
            ordered = features.flatMap(\.cubics)
        }

        var outline: [ExpressiveCubic] = []
        for cubic in ordered {
            if !cubic.isZeroLength {
                outline.append(cubic)
            } else if !outline.isEmpty {
                outline[outline.count - 1].end = cubic.end
            }
        }
        if let start = outline.first?.start {
            outline[outline.count - 1].end = start
        }
        return outline
    }
}

extension ExpressiveRoundedPolygon: Shape {
    /// The outline drawn to fill `rect`.
    ///
    /// The unit square is mapped onto the rect — separately in each direction, so a shape in an
    /// oblong frame is stretched to it rather than fitted inside it, which is what Android's
    /// `RoundedPolygon.toShape` does. The result is then centred on the rect.
    public func path(in rect: CGRect) -> Path {
        Path(outline: cubics.filling(rect))
    }
}

// MARK: - The corner solver

/// One corner of a polygon, and the curves that round it — `RoundedPolygon`'s private
/// `RoundedCorner`.
///
/// Solving a corner happens in two passes, which is why this is a type and not a function: first it
/// works out how far back along its edges it *would like* to be cut, then the polygon tells it how
/// much of that the neighbouring corners have left it, and only then are the curves drawn.
struct RoundedCorner {
    let previous: ShapePoint
    let vertex: ShapePoint
    let next: ShapePoint

    /// Unit vectors from the vertex out along its two edges.
    private let toPrevious: ShapePoint
    private let toNext: ShapePoint
    private let cornerRadius: Float
    private let smoothing: Float
    private let cosAngle: Float
    private let sinAngle: Float

    /// How far back along each edge the arc alone wants to start.
    ///
    /// From `tan(A/2) = sin A / (1 + cos A)` and `tan(A/2) = radius / cut`: the cut is where the
    /// circle of the given radius, sitting in the corner, touches the edge.
    let expectedRoundCut: Float

    /// How far back the arc *and* its smoothing want to start. Smoothing of 1 doubles the reach.
    var expectedCut: Float { (1 + smoothing) * expectedRoundCut }

    init(previous: ShapePoint, vertex: ShapePoint, next: ShapePoint, rounding: ExpressiveCornerRounding) {
        self.previous = previous
        self.vertex = vertex
        self.next = next

        let toPreviousEdge = previous - vertex
        let toNextEdge = next - vertex
        let previousLength = toPreviousEdge.length
        let nextLength = toNextEdge.length

        guard previousLength > 0, nextLength > 0 else {
            // A repeated vertex: there is no corner here to round.
            self.toPrevious = .zero
            self.toNext = .zero
            self.cornerRadius = 0
            self.smoothing = 0
            self.cosAngle = 0
            self.sinAngle = 0
            self.expectedRoundCut = 0
            return
        }

        let unitPrevious = toPreviousEdge / previousLength
        let unitNext = toNextEdge / nextLength
        self.toPrevious = unitPrevious
        self.toNext = unitNext
        self.cornerRadius = Float(rounding.radius)
        self.smoothing = Float(rounding.smoothing)

        let cosine = unitPrevious.dot(unitNext)
        let sine = Swift.max(1 - cosine * cosine, 0).squareRoot()
        self.cosAngle = cosine
        self.sinAngle = sine
        self.expectedRoundCut = sine > 1e-3 ? cornerRadius * (cosine + 1) / sine : 0
    }

    /// The curves for this corner, given how much room each of its two edges allows.
    ///
    /// Three curves when the corner is smoothed, one arc when it is not, and a zero-length segment
    /// parked on the vertex when it is sharp or has been squeezed to nothing.
    func cubics(allowedCut0: Float, allowedCut1: Float) -> [ExpressiveCubic] {
        // The radius is set by the tighter of the two sides; the looser side's slack goes to
        // smoothing rather than to a bigger arc, so the corner stays symmetric.
        let allowedCut = Swift.min(allowedCut0, allowedCut1)
        guard expectedRoundCut >= shapeDistanceEpsilon,
              allowedCut >= shapeDistanceEpsilon,
              cornerRadius >= shapeDistanceEpsilon
        else {
            return [.straightLine(vertex, vertex)]
        }

        let actualRoundCut = Swift.min(allowedCut, expectedRoundCut)
        let smoothing0 = actualSmoothing(allowedCut: allowedCut0)
        let smoothing1 = actualSmoothing(allowedCut: allowedCut1)
        let actualRadius = cornerRadius * actualRoundCut / expectedRoundCut

        let centreDistance = (actualRadius * actualRadius + actualRoundCut * actualRoundCut).squareRoot()
        let bisector = ((toPrevious + toNext) / 2).direction
        let arcCentre = vertex + bisector * centreDistance
        let touch0 = vertex + toPrevious * actualRoundCut
        let touch2 = vertex + toNext * actualRoundCut

        let flanking0 = flankingCurve(
            actualRoundCut: actualRoundCut,
            smoothing: smoothing0,
            sideStart: previous,
            touch: touch0,
            otherTouch: touch2,
            arcCentre: arcCentre,
            radius: actualRadius
        )
        let flanking2 = flankingCurve(
            actualRoundCut: actualRoundCut,
            smoothing: smoothing1,
            sideStart: next,
            touch: touch2,
            otherTouch: touch0,
            arcCentre: arcCentre,
            radius: actualRadius
        ).reversed()

        return [
            flanking0,
            .circularArc(centre: arcCentre, from: flanking0.end, to: flanking2.start),
            flanking2
        ]
    }

    /// Smoothing is whatever the edge has left once the arc has been served.
    private func actualSmoothing(allowedCut: Float) -> Float {
        if allowedCut > expectedCut {
            return smoothing
        } else if allowedCut > expectedRoundCut {
            return smoothing * (allowedCut - expectedRoundCut) / (expectedCut - expectedRoundCut)
        } else {
            return 0
        }
    }

    /// The curve carrying the straight edge into the corner's arc.
    ///
    /// It leaves the edge further out than the arc would have started — further the more smoothing
    /// is asked for — and lands on the arc tangentially, so the two read as one curve. At a
    /// smoothing of 1 it lands halfway round, where the curve from the other side lands too, and
    /// the arc between them has nothing left to cover.
    private func flankingCurve(
        actualRoundCut: Float,
        smoothing: Float,
        sideStart: ShapePoint,
        touch: ShapePoint,
        otherTouch: ShapePoint,
        arcCentre: ShapePoint,
        radius: Float
    ) -> ExpressiveCubic {
        let sideDirection = (sideStart - vertex).direction
        let curveStart = vertex + sideDirection * actualRoundCut * (1 + smoothing)

        // How much of the arc the flanking curves take over, approximated by walking the touch
        // point toward the midpoint between the two: none at a smoothing of 0, all of it at 1.
        let target = ShapePoint.interpolate(touch, (touch + otherTouch) / 2, by: smoothing)
        let curveEnd = arcCentre + (target - arcCentre).direction * radius

        // Land on the arc along its tangent, so there is no kink where the two meet.
        let tangent = (curveEnd - arcCentre).rotated90
        let anchorEnd = lineIntersection(
            origin0: sideStart, direction0: sideDirection,
            origin1: curveEnd, direction1: tangent
        ) ?? touch
        // Two thirds of the way to that intersection — the ratio design tools settled on.
        let anchorStart = (curveStart + anchorEnd * 2) / 3

        return ExpressiveCubic(curveStart, anchorStart, anchorEnd, curveEnd)
    }

    /// Where two lines given as a point and a direction cross, or `nil` if they are parallel.
    private func lineIntersection(
        origin0: ShapePoint, direction0: ShapePoint,
        origin1: ShapePoint, direction1: ShapePoint
    ) -> ShapePoint? {
        let normal = direction1.rotated90
        let denominator = direction0.dot(normal)
        guard abs(denominator) >= shapeDistanceEpsilon else { return nil }
        let numerator = (origin1 - origin0).dot(normal)
        guard abs(denominator) >= shapeDistanceEpsilon * abs(numerator) else { return nil }
        return origin0 + direction0 * (numerator / denominator)
    }
}
