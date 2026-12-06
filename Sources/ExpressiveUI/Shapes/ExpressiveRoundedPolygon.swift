import CoreGraphics
import Foundation
import SwiftUI

/// A closed shape built from vertices with per-corner rounding —
/// `androidx.graphics.shapes.RoundedPolygon`.
///
/// This is the type all of Material's shapes are expressed in. A polygon is a ring of vertices;
/// each carries an ``ExpressiveCornerRounding`` saying how its corner is cut, and the result is
/// stored as a list of cubic Bézier segments: three per rounded corner — a flanking curve, an arc,
/// another flanking curve — and one straight run per edge between them.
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
    /// The outline, in order, as cubic segments. A sharp corner appears as a segment of zero
    /// length sitting on the vertex.
    public let cubics: [ExpressiveCubic]

    let centrePoint: ShapePoint

    /// The point the shape is considered to be arranged around. Rotation turns about it, and it is
    /// what a morph matches shapes up by. It is not necessarily the centre of the bounding box: a
    /// shape like the arch is deliberately built off-centre.
    public var centre: CGPoint { centrePoint.cgPoint }

    init(cubics: [ExpressiveCubic], centre: ShapePoint) {
        self.cubics = cubics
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
        let cutAdjustments = (0..<count).map { index -> (round: Double, cut: Double) in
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
            let allowed = (0...1).map { side -> Double in
                let adjustment = cutAdjustments[(index + count - 1 + side) % count]
                let corner = corners[index]
                return corner.expectedRoundCut * adjustment.round
                    + (corner.expectedCut - corner.expectedRoundCut) * adjustment.cut
            }
            outline.append(corners[index].cubics(allowedCut0: allowed[0], allowedCut1: allowed[1]))
        }

        // The corners, with a straight run joining each to the next.
        var cubics: [ExpressiveCubic] = []
        for index in 0..<count {
            cubics.append(contentsOf: outline[index])
            guard let from = outline[index].last, let to = outline[(index + 1) % count].first else { continue }
            cubics.append(.straightLine(from.end, to.start))
        }

        let resolvedCentre = centre ?? ShapePoint(
            points.reduce(0.0) { $0 + $1.x } / Double(count),
            points.reduce(0.0) { $0 + $1.y } / Double(count)
        )

        self.init(cubics: cubics, centre: resolvedCentre)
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
            ShapePoint.radial(radius: radius, radians: .pi / Double(sides) * 2 * Double(index)) + origin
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
        let theta = Double.pi / Double(sides)
        return regular(
            sides: sides,
            radius: radius / cos(theta),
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
        let left = origin.x - width / 2
        let top = origin.y - height / 2
        let right = origin.x + width / 2
        let bottom = origin.y + height / 2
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
            let step = Double.pi / Double(pointsPerRadius)
            points.append(.radial(radius: radius, radians: step * 2 * Double(index)) + origin)
            points.append(.radial(radius: innerRadius, radians: step * (2 * Double(index) + 1)) + origin)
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
            cubics: cubics.map { $0.transformed(transform) },
            centre: transform(centrePoint)
        )
    }

    /// The same shape, scaled about the origin.
    public func scaled(x: Double, y: Double) -> ExpressiveRoundedPolygon {
        transformed { ShapePoint($0.x * x, $0.y * y) }
    }

    /// The same shape, turned `degrees` clockwise about its ``centre``.
    ///
    /// This is what Android's `startAngle` does: the outline begins drawing somewhere else around
    /// the shape, which for a shape with a definite orientation means turning it.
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
        let bounds = approximateBounds()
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
        var minX = Double.greatestFiniteMagnitude
        var minY = Double.greatestFiniteMagnitude
        var maxX = -Double.greatestFiniteMagnitude
        var maxY = -Double.greatestFiniteMagnitude
        for cubic in cubics {
            let bounds = cubic.approximateBounds()
            minX = Swift.min(minX, bounds.minX)
            minY = Swift.min(minY, bounds.minY)
            maxX = Swift.max(maxX, bounds.maxX)
            maxY = Swift.max(maxY, bounds.maxY)
        }
        guard minX <= maxX else { return (0, 0, 0, 0) }
        return (minX, minY, maxX, maxY)
    }

    /// The outline in the polygon's own coordinates.
    public func path() -> Path {
        var path = Path()
        guard let first = cubics.first else { return path }
        path.move(to: first.anchor0)
        for cubic in cubics where !cubic.isZeroLength {
            path.addCurve(to: cubic.anchor1, control1: cubic.control0, control2: cubic.control1)
        }
        path.closeSubpath()
        return path
    }
}

extension ExpressiveRoundedPolygon: Shape {
    /// The outline drawn to fill `rect`.
    ///
    /// The unit square is mapped onto the rect — separately in each direction, so a shape in an
    /// oblong frame is stretched to it rather than fitted inside it, which is what Android's
    /// `RoundedPolygon.toShape` does. The result is then centred on the rect.
    public func path(in rect: CGRect) -> Path {
        guard rect.width > 0, rect.height > 0 else { return Path() }
        var path = path().applying(
            CGAffineTransform(scaleX: rect.width, y: rect.height)
        )
        let bounds = path.boundingRect
        guard !bounds.isEmpty else { return path }
        path = path.offsetBy(
            dx: rect.midX - bounds.midX,
            dy: rect.midY - bounds.midY
        )
        return path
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
    private let cornerRadius: Double
    private let smoothing: Double
    private let cosAngle: Double
    private let sinAngle: Double

    /// How far back along each edge the arc alone wants to start.
    ///
    /// From `tan(A/2) = sin A / (1 + cos A)` and `tan(A/2) = radius / cut`: the cut is where the
    /// circle of the given radius, sitting in the corner, touches the edge.
    let expectedRoundCut: Double

    /// How far back the arc *and* its smoothing want to start. Smoothing of 1 doubles the reach.
    var expectedCut: Double { (1 + smoothing) * expectedRoundCut }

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
        self.cornerRadius = rounding.radius
        self.smoothing = rounding.smoothing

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
    func cubics(allowedCut0: Double, allowedCut1: Double) -> [ExpressiveCubic] {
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
    private func actualSmoothing(allowedCut: Double) -> Double {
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
        actualRoundCut: Double,
        smoothing: Double,
        sideStart: ShapePoint,
        touch: ShapePoint,
        otherTouch: ShapePoint,
        arcCentre: ShapePoint,
        radius: Double
    ) -> ExpressiveCubic {
        let sideDirection = (sideStart - vertex).direction
        let curveStart = vertex + sideDirection * (actualRoundCut * (1 + smoothing))

        // How much of the arc the flanking curves take over, approximated by walking the touch
        // point toward the midpoint between the two: none at a smoothing of 0, all of it at 1.
        let target = interpolate(touch, (touch + otherTouch) / 2, by: smoothing)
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

    private func interpolate(_ start: ShapePoint, _ end: ShapePoint, by fraction: Double) -> ShapePoint {
        ShapePoint(
            start.x + (end.x - start.x) * fraction,
            start.y + (end.y - start.y) * fraction
        )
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
