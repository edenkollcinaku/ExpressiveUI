import CoreGraphics
import Foundation

/// A point, with the arithmetic the rounding maths needs — `androidx.graphics.shapes`' internal
/// `Point`.
///
/// `CGPoint` would do, but every one of these operations appears several times inside the corner
/// solver, and spelling them out there is what makes that code unreadable.
///
/// It is a `Float` because Android's is. Matching two symmetrical shapes for a morph comes down to
/// ties, corners at the same distance either way, and it is the last bit of a `Float` that settles
/// them. In `Double` the ties fall differently, and one morph in eight turns the other way.
struct ShapePoint: Hashable {
    var x: Float
    var y: Float

    init(_ x: Float, _ y: Float) {
        self.x = x
        self.y = y
    }

    init(_ point: CGPoint) {
        self.x = Float(point.x)
        self.y = Float(point.y)
    }

    static let zero = ShapePoint(0, 0)

    var cgPoint: CGPoint { CGPoint(x: Double(x), y: Double(y)) }

    var length: Float { lengthSquared.squareRoot() }
    var lengthSquared: Float { x * x + y * y }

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

    /// Whether the way from this direction to `other` is clockwise, on a screen where y runs down.
    func turnsClockwise(to other: ShapePoint) -> Bool { x * other.y - y * other.x > 0 }

    func dot(_ other: ShapePoint) -> Float { x * other.x + y * other.y }

    func rotated(byDegrees degrees: Double, around centre: ShapePoint = .zero) -> ShapePoint {
        rotated(byRadians: degrees * (.pi / 180), around: centre)
    }

    func rotated(byRadians radians: Double, around centre: ShapePoint = .zero) -> ShapePoint {
        let sine = Float(sin(radians))
        let cosine = Float(cos(radians))
        let offset = self - centre
        return ShapePoint(
            offset.x * cosine - offset.y * sine,
            offset.x * sine + offset.y * cosine
        ) + centre
    }

    /// The angle to this point from the origin, in degrees.
    var angleDegrees: Float { Float(atan2(Double(y), Double(x))) * 180 / shapePi }

    static func + (lhs: ShapePoint, rhs: ShapePoint) -> ShapePoint {
        ShapePoint(lhs.x + rhs.x, lhs.y + rhs.y)
    }

    static func - (lhs: ShapePoint, rhs: ShapePoint) -> ShapePoint {
        ShapePoint(lhs.x - rhs.x, lhs.y - rhs.y)
    }

    static func * (lhs: ShapePoint, rhs: Float) -> ShapePoint {
        ShapePoint(lhs.x * rhs, lhs.y * rhs)
    }

    static func / (lhs: ShapePoint, rhs: Float) -> ShapePoint {
        ShapePoint(lhs.x / rhs, lhs.y / rhs)
    }

    /// A point at `radius` from the origin, `radians` round from the trailing edge.
    static func radial(radius: Float, radians: Float) -> ShapePoint {
        ShapePoint(Float(cos(Double(radians))), Float(sin(Double(radians)))) * radius
    }

    static func interpolate(_ start: ShapePoint, _ end: ShapePoint, by fraction: Float) -> ShapePoint {
        start * (1 - fraction) + end * fraction
    }
}

/// Two points are the same within this distance. `androidx.graphics.shapes`' `DistanceEpsilon`,
/// chosen there so the error stays under a pixel on any sensible display.
let shapeDistanceEpsilon: Float = 1e-4

/// Pi, rounded to the nearest `Float` as Kotlin does. Swift's own `Float.pi` is rounded towards
/// zero and is one step smaller.
let shapePi = Float(Double.pi)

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
        location(at: Float(Swift.min(Swift.max(fraction, 0), 1))).cgPoint
    }

    func location(at t: Float) -> ShapePoint {
        let u = 1 - t
        return start * (u * u * u)
            + startControl * (3 * t * u * u)
            + endControl * (3 * t * t * u)
            + end * (t * t * t)
    }

    /// The curve cut in two at `t`, each half walking the same line as before.
    func split(at t: Float) -> (ExpressiveCubic, ExpressiveCubic) {
        let u = 1 - t
        let middle = location(at: t)
        return (
            ExpressiveCubic(
                start,
                start * u + startControl * t,
                start * (u * u) + startControl * (2 * u * t) + endControl * (t * t),
                middle
            ),
            ExpressiveCubic(
                middle,
                startControl * (u * u) + endControl * (2 * u * t) + end * (t * t),
                endControl * u + end * t,
                end
            )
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
            .interpolate(from, to, by: 1 / 3),
            .interpolate(from, to, by: 2 / 3),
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
        let bend = (2 * (1 - cosine)).squareRoot() - (1 - cosine * cosine).squareRoot()
        let control = radius * 4 / 3 * bend / (1 - cosine) * (clockwise ? 1 : -1)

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
    func approximateBounds() -> (minX: Float, minY: Float, maxX: Float, maxY: Float) {
        guard !isZeroLength else { return (start.x, start.y, start.x, start.y) }
        return (
            Swift.min(Swift.min(start.x, end.x), Swift.min(startControl.x, endControl.x)),
            Swift.min(Swift.min(start.y, end.y), Swift.min(startControl.y, endControl.y)),
            Swift.max(Swift.max(start.x, end.x), Swift.max(startControl.x, endControl.x)),
            Swift.max(Swift.max(start.y, end.y), Swift.max(startControl.y, endControl.y))
        )
    }
}
