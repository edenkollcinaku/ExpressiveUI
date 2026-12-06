import Foundation

/// How a single corner of an ``ExpressiveRoundedPolygon`` is rounded —
/// `androidx.graphics.shapes.CornerRounding`.
///
/// A corner is one of three things:
///
/// - **Sharp**, at a radius of zero: the vertex itself is the outline.
/// - **A circular arc**, at a radius with no smoothing: the arc runs between the two edges and is
///   tangent to both.
/// - **Three curves**, at a radius with smoothing: a shorter arc in the middle, and a flanking
///   curve either side of it carrying the curvature out into the edges. At a smoothing of 1 the
///   middle arc vanishes and the two flanking curves meet.
///
/// Smoothing is what separates a corner that reads as "a circle was cut into the shape" from one
/// that reads as a continuous curve — the squircle difference. Seven of Material's own shapes ask
/// for it, so it is here rather than approximated away.
public struct ExpressiveCornerRounding: Hashable, Sendable {
    /// The radius of the circle the corner's inner arc is drawn from, in the polygon's own
    /// coordinates — not a fraction of anything. A polygon built in a -1...1 box takes radii in
    /// that scale, and rounding is scaled along with the shape when it is transformed.
    public let radius: Double

    /// How far the curve reaches past its arc and into the edges either side, from 0 (a plain arc)
    /// to 1 (no arc left at all, just the two flanking curves meeting in the middle).
    public let smoothing: Double

    public init(radius: Double = 0, smoothing: Double = 0) {
        self.radius = Swift.max(radius, 0)
        self.smoothing = Swift.min(Swift.max(smoothing, 0), 1)
    }

    /// A sharp corner: the vertex is used as it is.
    public static let unrounded = ExpressiveCornerRounding()
}
