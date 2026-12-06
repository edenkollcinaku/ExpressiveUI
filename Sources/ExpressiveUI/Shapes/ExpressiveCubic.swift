import CoreGraphics
import Foundation

/// A point, in Double, with the arithmetic the rounding maths needs — `androidx.graphics.shapes`'
/// internal `Point`.
///
/// `CGPoint` would do, but every one of these operations appears several times inside the corner
/// solver, and spelling them out there is what makes that code unreadable.
struct ShapePoint: Hashable {
    var x: Double
    var y: Double

    init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }

    init(_ point: CGPoint) {
        self.x = Double(point.x)
        self.y = Double(point.y)
    }

    static let zero = ShapePoint(0, 0)

    var cgPoint: CGPoint { CGPoint(x: x, y: y) }

    var length: Double { (x * x + y * y).squareRoot() }
    var lengthSquared: Double { x * x + y * y }

    /// The unit vector pointing this way. Zero length has no direction, so it reports zero rather
    /// than a NaN — Android's `directionVector` throws here, and every caller in this file has
    /// already ruled the case out.
    var direction: ShapePoint {
        let length = self.length
        guard length > 0 else { return .zero }
        return ShapePoint(x / length, y / length)
    }

    /// Turned a quarter turn. Used to get a tangent from a radius, and to test which side of a
    /// line a point falls on.
    var rotated90: ShapePoint { ShapePoint(-y, x) }

    func dot(_ other: ShapePoint) -> Double { x * other.x + y * other.y }

    func rotated(byDegrees degrees: Double, around centre: ShapePoint = .zero) -> ShapePoint {
        let radians = degrees * .pi / 180
        let offset = self - centre
        return ShapePoint(
            offset.x * cos(radians) - offset.y * sin(radians),
            offset.x * sin(radians) + offset.y * cos(radians)
        ) + centre
    }

    /// The angle to this point from the origin, in degrees.
    var angleDegrees: Double { atan2(y, x) * 180 / .pi }

    static func + (lhs: ShapePoint, rhs: ShapePoint) -> ShapePoint {
        ShapePoint(lhs.x + rhs.x, lhs.y + rhs.y)
    }

    static func - (lhs: ShapePoint, rhs: ShapePoint) -> ShapePoint {
        ShapePoint(lhs.x - rhs.x, lhs.y - rhs.y)
    }

    static func * (lhs: ShapePoint, rhs: Double) -> ShapePoint {
        ShapePoint(lhs.x * rhs, lhs.y * rhs)
    }

    static func / (lhs: ShapePoint, rhs: Double) -> ShapePoint {
        ShapePoint(lhs.x / rhs, lhs.y / rhs)
    }

    /// A point at `radius` from the origin, `radians` round from the trailing edge.
    static func radial(radius: Double, radians: Double) -> ShapePoint {
        ShapePoint(cos(radians) * radius, sin(radians) * radius)
    }
}

/// Two points are the same within this distance. `androidx.graphics.shapes`' `DistanceEpsilon`,
/// chosen there so the error stays under a pixel on any sensible display.
let shapeDistanceEpsilon = 1e-4

/// One cubic Bézier segment of a polygon's outline — `androidx.graphics.shapes.Cubic`.
///
/// Every part of a rounded polygon is one of these: the arcs at its corners, the flanking curves
/// that smooth them, and the straight edges between, which are cubics with their controls laid a
/// third and two thirds of the way along. Keeping even the straight runs as curves is what lets a
/// whole outline be walked, measured and interpolated without case analysis.
public struct ExpressiveCubic: Hashable, Sendable {
    var start: ShapePoint
    var startControl: ShapePoint
    var endControl: ShapePoint
    var end: ShapePoint

    init(_ start: ShapePoint, _ startControl: ShapePoint, _ endControl: ShapePoint, _ end: ShapePoint) {
        self.start = start
        self.startControl = startControl
        self.endControl = endControl
        self.end = end
    }

    /// Where the curve begins.
    public var anchor0: CGPoint { start.cgPoint }
    /// The control point governing the slope at ``anchor0``.
    public var control0: CGPoint { startControl.cgPoint }
    /// The control point governing the slope at ``anchor1``.
    public var control1: CGPoint { endControl.cgPoint }
    /// Where the curve ends.
    public var anchor1: CGPoint { end.cgPoint }

    /// True when both ends sit on the same spot, which is how a sharp corner is carried: a curve of
    /// no length, parked on the vertex.
    public var isZeroLength: Bool {
        abs(start.x - end.x) < shapeDistanceEpsilon && abs(start.y - end.y) < shapeDistanceEpsilon
    }

    /// The point `fraction` of the way along, by de Casteljau.
    public func point(at fraction: Double) -> CGPoint {
        let t = Swift.min(Swift.max(fraction, 0), 1)
        let u = 1 - t
        let a = u * u * u
        let b = 3 * u * u * t
        let c = 3 * u * t * t
        let d = t * t * t
        return CGPoint(
            x: a * start.x + b * startControl.x + c * endControl.x + d * end.x,
            y: a * start.y + b * startControl.y + c * endControl.y + d * end.y
        )
    }

    /// The same curve, walked the other way.
    func reversed() -> ExpressiveCubic {
        ExpressiveCubic(end, endControl, startControl, start)
    }

    func transformed(_ transform: (ShapePoint) -> ShapePoint) -> ExpressiveCubic {
        ExpressiveCubic(
            transform(start),
            transform(startControl),
            transform(endControl),
            transform(end)
        )
    }

    /// A straight run between two points, with the controls a third and two thirds along.
    static func straightLine(_ from: ShapePoint, _ to: ShapePoint) -> ExpressiveCubic {
        ExpressiveCubic(
            from,
            ShapePoint(
                from.x + (to.x - from.x) / 3,
                from.y + (to.y - from.y) / 3
            ),
            ShapePoint(
                from.x + (to.x - from.x) * 2 / 3,
                from.y + (to.y - from.y) * 2 / 3
            ),
            to
        )
    }

    /// The cubic that best approximates the circular arc from `from` to `to` about `centre`, taking
    /// the shorter way round. Both ends are assumed to be the same distance from the centre, which
    /// is true everywhere this is called from.
    ///
    /// The control length is the exact one for a circular arc of this sweep rather than the usual
    /// 0.5523 constant, which is only right for a quarter turn.
    static func circularArc(centre: ShapePoint, from: ShapePoint, to: ShapePoint) -> ExpressiveCubic {
        let fromDirection = (from - centre).direction
        let toDirection = (to - centre).direction
        let fromTangent = fromDirection.rotated90
        let toTangent = toDirection.rotated90
        let clockwise = fromTangent.dot(to - centre) >= 0
        let cosine = fromDirection.dot(toDirection)
        // The two ends have met: there is no arc left to draw.
        if cosine > 0.999 { return straightLine(from, to) }

        let radius = (from - centre).length
        let control = radius * 4 / 3
            * ((2 * (1 - cosine)).squareRoot() - (1 - cosine * cosine).squareRoot())
            / (1 - cosine)
            * (clockwise ? 1 : -1)

        return ExpressiveCubic(
            from,
            from + fromTangent * control,
            to - toTangent * control,
            to
        )
    }

    /// The box around the four points, which contains the curve without being the tightest box that
    /// does. `normalized()` is defined in terms of this looser figure, so it is the one to use for
    /// anything that has to agree with Material's published shapes.
    func approximateBounds() -> (minX: Double, minY: Double, maxX: Double, maxY: Double) {
        guard !isZeroLength else { return (start.x, start.y, start.x, start.y) }
        return (
            Swift.min(Swift.min(start.x, end.x), Swift.min(startControl.x, endControl.x)),
            Swift.min(Swift.min(start.y, end.y), Swift.min(startControl.y, endControl.y)),
            Swift.max(Swift.max(start.x, end.x), Swift.max(startControl.x, endControl.x)),
            Swift.max(Swift.max(start.y, end.y), Swift.max(startControl.y, endControl.y))
        )
    }
}
