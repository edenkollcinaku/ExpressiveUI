import CoreGraphics
import Foundation

/// One of the loading indicator's shapes, with its radius for every angle.
///
/// This came before ``ExpressiveRoundedPolygon`` and ``ExpressiveMorph``, when the only way to turn
/// one shape into another was to blend their radii. It is kept so that a sequence written with it
/// still works: each shape has the exact polygon behind it, and that is what is drawn and morphed.
/// For anything new use ``ExpressiveMaterialShapes``, which has all thirty-five.
///
/// The radius only describes a shape that is *star-shaped about its centre*, one whose outline a ray
/// from the middle crosses exactly once. The seven here all are.
public struct ExpressiveMaterialShape: Sendable {
    /// The shape itself.
    public let polygon: ExpressiveRoundedPolygon

    private let radius: @Sendable (_ angle: Double) -> Double

    private init(_ polygon: ExpressiveRoundedPolygon, radius: @escaping @Sendable (_ angle: Double) -> Double) {
        self.polygon = polygon
        self.radius = radius
    }

    /// How far the outline is from the centre at `angle`, in radians clockwise from the trailing
    /// edge, normalised so the shape's widest point is 1.
    public func radius(atAngle angle: Double) -> Double {
        radius(angle)
    }

    /// The radius-per-angle reading of a polygon, taken by walking its curves.
    static func polygon(_ polygon: ExpressiveRoundedPolygon) -> ExpressiveMaterialShape {
        var points: [CGPoint] = []
        for cubic in polygon.cubics where !cubic.isZeroLength {
            // Enough steps that the sampling error stays under the interpolation error — the
            // control polygon's length is a cheap upper bound on the curve's own.
            let span = distance(cubic.anchor0, cubic.control0)
                + distance(cubic.control0, cubic.control1)
                + distance(cubic.control1, cubic.anchor1)
            let steps = Swift.min(Swift.max(Int((span / 0.004).rounded(.up)), 1), 256)
            for step in 0..<steps {
                points.append(cubic.point(at: Double(step) / Double(steps)))
            }
        }
        return ExpressiveMaterialShape(polygon, radius: radii(of: points, centre: polygon.centre))
    }

    private static func distance(_ a: CGPoint, _ b: CGPoint) -> Double {
        Double(((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y)).squareRoot())
    }

    /// Built from a polyline: each point is turned into an angle and a radius, and the radii are
    /// scaled so the furthest is 1.
    private static func radii(
        of points: [CGPoint], centre: CGPoint
    ) -> @Sendable (_ angle: Double) -> Double {
        // Straight edges have to be walked, not just sampled at their ends: interpolating radius
        // between two vertices bows the edge outward, which is what turns a pentagon into a blob.
        var dense: [CGPoint] = []
        for (index, point) in points.enumerated() {
            let next = points[(index + 1) % points.count]
            let length = Double(((next.x - point.x) * (next.x - point.x) + (next.y - point.y) * (next.y - point.y)).squareRoot())
            let steps = Swift.max(Int((length / 0.004).rounded(.up)), 1)
            for step in 0..<steps {
                let t = CGFloat(Double(step) / Double(steps))
                dense.append(CGPoint(
                    x: point.x + (next.x - point.x) * t,
                    y: point.y + (next.y - point.y) * t
                ))
            }
        }

        var polar = dense.map { point -> (angle: Double, radius: Double) in
            let dx = Double(point.x - centre.x)
            let dy = Double(point.y - centre.y)
            var angle = atan2(dy, dx)
            if angle < 0 { angle += 2 * .pi }
            return (angle, (dx * dx + dy * dy).squareRoot())
        }
        polar.sort { $0.angle < $1.angle }

        let longest = polar.map(\.radius).max() ?? 1
        guard longest > 0, polar.count > 1 else { return { _ in 1 } }
        let normalised = polar.map { (angle: $0.angle, radius: $0.radius / longest) }

        return { angle in
            var query = angle.truncatingRemainder(dividingBy: 2 * .pi)
            if query < 0 { query += 2 * .pi }

            // The outline is a loop, so a query before the first sample falls between the last and
            // the first.
            var index = normalised.firstIndex { $0.angle >= query } ?? 0
            if index == 0 {
                let last = normalised[normalised.count - 1]
                let first = normalised[0]
                let span = first.angle + 2 * .pi - last.angle
                let along = span > 0 ? (query + (query < first.angle ? 2 * .pi : 0) - last.angle) / span : 0
                return last.radius + (first.radius - last.radius) * Swift.min(Swift.max(along, 0), 1)
            }
            index = Swift.min(index, normalised.count - 1)
            let before = normalised[index - 1]
            let after = normalised[index]
            let span = after.angle - before.angle
            let along = span > 0 ? (query - before.angle) / span : 0
            return before.radius + (after.radius - before.radius) * along
        }
    }

    /// The same shape, turned clockwise by `rotation` radians.
    public func rotated(by rotation: Double) -> ExpressiveMaterialShape {
        let radius = self.radius
        return ExpressiveMaterialShape(polygon.rotated(byDegrees: rotation * 180 / .pi)) { angle in
            radius(angle - rotation)
        }
    }
}

public extension ExpressiveMaterialShape {
    /// `MaterialShapes.Circle`. Given exactly rather than sampled — a circle's radius is its
    /// radius at every angle, and the ten-sided polygon Material builds it from is only an
    /// approximation of that.
    static let circle = ExpressiveMaterialShape(ExpressiveMaterialShapes.circle) { _ in 1 }

    /// `MaterialShapes.Oval`.
    static let oval = polygon(ExpressiveMaterialShapes.oval)

    /// `MaterialShapes.Pill`.
    static let pill = polygon(ExpressiveMaterialShapes.pill)

    /// `MaterialShapes.Pentagon`.
    static let pentagon = polygon(ExpressiveMaterialShapes.pentagon)

    /// `MaterialShapes.Sunny`.
    static let sunny = polygon(ExpressiveMaterialShapes.sunny)

    /// `MaterialShapes.Cookie4Sided`.
    static let cookie4Sided = polygon(ExpressiveMaterialShapes.cookie4Sided)

    /// `MaterialShapes.Cookie9Sided`.
    static let cookie9Sided = polygon(ExpressiveMaterialShapes.cookie9Sided)

    /// `MaterialShapes.SoftBurst`.
    static let softBurst = polygon(ExpressiveMaterialShapes.softBurst)

    /// `LoadingIndicatorDefaults.IndeterminateIndicatorPolygons`, in Material's own order.
    static let indeterminateSequence: [ExpressiveMaterialShape] = [
        .softBurst, .cookie9Sided, .pentagon, .pill, .sunny, .cookie4Sided, .oval
    ]

    /// `LoadingIndicatorDefaults.DeterminateIndicatorPolygons`: a circle opening into a soft burst.
    static let determinateSequence: [ExpressiveMaterialShape] = [.circle, .softBurst]
}

public extension Array where Element == ExpressiveMaterialShape {
    /// The path of `self[index]` morphed `progress` of the way into the next shape, drawn to fill
    /// `rect`. ``ExpressiveMorph`` does the same without working out the match again each time.
    func morphedPath(index: Int, progress: Double, in rect: CGRect) -> CGPath {
        guard !isEmpty else { return CGMutablePath() }
        let from = self[index % count].polygon
        let to = self[(index + 1) % count].polygon
        let side = Swift.min(rect.width, rect.height)
        return ExpressiveMorph(from: from, to: to)
            .shape(progress: progress)
            .path(in: CGRect(x: rect.midX - side / 2, y: rect.midY - side / 2, width: side, height: side))
            .cgPath
    }
}
