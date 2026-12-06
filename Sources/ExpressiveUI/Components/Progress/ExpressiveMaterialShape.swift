import CoreGraphics
import Foundation

/// One of Material's shapes, as a radius for every angle.
///
/// ``ExpressiveRoundedPolygon`` already holds every one of Material's shapes exactly, as cubic
/// curves. This is a second, lossy reading of the same thing, and it exists only for the loading
/// indicator's morph.
///
/// Android tweens between two shapes with `Morph`, which pairs up the cubics of one outline with
/// those of the other before interpolating them. Nothing like that exists here. What the shapes in
/// the indicator's sequence have in common instead is that each is *star-shaped about its centre*:
/// a ray from the middle crosses the outline exactly once. That makes each one expressible as
/// `radius(atAngle:)` — and it makes morphing between any two a straight interpolation of those
/// radii at matching angles, with no vertex matching to get wrong and no way for a shape to turn
/// inside out on the way.
///
/// Only the seven shapes the indicator uses are offered here, because only those seven are
/// star-shaped. A clover leaf or a bun overhangs its own centre and cannot be stored this way. For
/// anything that is drawn rather than morphed, use ``ExpressiveMaterialShapes``.
public struct ExpressiveMaterialShape: Sendable {
    let radius: @Sendable (_ angle: Double) -> Double

    init(radius: @escaping @Sendable (_ angle: Double) -> Double) {
        self.radius = radius
    }

    /// How far the outline is from the centre at `angle`, in radians clockwise from the trailing
    /// edge, normalised so the shape's widest point is 1.
    public func radius(atAngle angle: Double) -> Double {
        radius(angle)
    }

    /// The radius-per-angle reading of a polygon, taken by walking its curves.
    ///
    /// This is where the port stops being exact and starts being a representation: a shape that is
    /// not star-shaped about its centre loses whatever part of itself hides behind a nearer edge.
    /// Every shape used below is star-shaped, so nothing is lost for these.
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
        return outline(points, centre: polygon.centre)
    }

    private static func distance(_ a: CGPoint, _ b: CGPoint) -> Double {
        Double(((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y)).squareRoot())
    }

    /// Built from a polyline: each point is turned into an angle and a radius, and the radii are
    /// scaled so the furthest is 1 — which is what keeps a morph between two shapes a change of
    /// shape rather than a resize.
    static func outline(_ points: [CGPoint], centre: CGPoint) -> ExpressiveMaterialShape {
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
        guard longest > 0, polar.count > 1 else { return .circle }
        let normalised = polar.map { (angle: $0.angle, radius: $0.radius / longest) }

        return ExpressiveMaterialShape { angle in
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

    /// The same shape, turned by `rotation` radians.
    public func rotated(by rotation: Double) -> ExpressiveMaterialShape {
        let radius = self.radius
        return ExpressiveMaterialShape { angle in radius(angle - rotation) }
    }
}

public extension ExpressiveMaterialShape {
    /// `MaterialShapes.Circle`. Given exactly rather than sampled — a circle's radius is its
    /// radius at every angle, and the ten-sided polygon Material builds it from is only an
    /// approximation of that.
    static let circle = ExpressiveMaterialShape { _ in 1 }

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
    /// `rect`. Sampling both shapes at the same angles is what makes the tween well behaved: no
    /// vertex matching to get wrong, and a shape never turns inside out on its way to the next one.
    func morphedPath(index: Int, progress: Double, in rect: CGRect) -> CGPath {
        let path = CGMutablePath()
        guard !isEmpty else { return path }

        let from = self[index % count]
        let to = self[(index + 1) % count]
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        let scale = Swift.min(rect.width, rect.height) / 2
        let samples = 240

        var radii = (0..<samples).map { step -> Double in
            let angle = 2 * .pi * Double(step) / Double(samples)
            let start = from.radius(angle)
            return start + (to.radius(angle) - start) * progress
        }
        radii = Self.smoothedMidMorph(radii, progress: progress)

        for (step, radius) in radii.enumerated() {
            let angle = 2 * .pi * Double(step) / Double(samples)
            let point = CGPoint(
                x: centre.x + CGFloat(cos(angle) * radius) * scale,
                y: centre.y + CGFloat(sin(angle) * radius) * scale
            )
            if step == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        path.closeSubpath()
        return path
    }

    /// Rounds off the ripple that appears halfway through a morph between two shapes with different
    /// numbers of lobes.
    ///
    /// Nine lobes fading into ten do not line up, and their sum beats: the in-between shape grows
    /// small extra bumps that belong to neither end. Android does not have this problem because
    /// `Morph` matches the two outlines feature by feature before it tweens them. Blurring the
    /// radii instead is the cheap equivalent — and it is applied by how far into the morph we are,
    /// peaking in the middle and vanishing at both ends, so the shapes themselves are drawn exactly
    /// as defined and only the passage between them is softened.
    private static func smoothedMidMorph(_ radii: [Double], progress: Double) -> [Double] {
        let midway = sin(.pi * Swift.min(Swift.max(progress, 0), 1))
        guard midway > 0.001, radii.count > 8 else { return radii }

        let reach = Int((Double(radii.count) / 26 * midway).rounded())
        guard reach > 0 else { return radii }

        return radii.indices.map { index in
            var total = 0.0
            var weight = 0.0
            for offset in -reach...reach {
                // A triangular kernel, wrapped: the outline is a loop with no first or last point.
                let w = 1 - Double(abs(offset)) / Double(reach + 1)
                let i = ((index + offset) % radii.count + radii.count) % radii.count
                total += radii[i] * w
                weight += w
            }
            return total / weight
        }
    }
}
