// A port of `Morph.kt`, `FeatureMapping.kt`, `FloatMapping.kt` and `PolygonMeasure.kt` from
// androidx.graphics:graphics-shapes 1.0.1, Copyright 2022-2023 The Android Open Source Project,
// Apache License 2.0.

import CoreGraphics
import Foundation
import SwiftUI

/// The way from one shape to another — `androidx.graphics.shapes.Morph`.
///
/// Two outlines rarely have the same number of curves, so there is no telling which part of one
/// belongs to which part of the other. This works it out from their corners: each corner is paired
/// with the nearest one on the other shape that points the same way, in or out, and the curves
/// between are cut until both outlines have the same number. After that every point has one line to
/// travel along, and any moment of the change is a proper outline.
///
/// ```swift
/// private static let play = ExpressiveMorph(
///     from: ExpressiveMaterialShapes.circle,
///     to: ExpressiveMaterialShapes.cookie9Sided
/// )
///
/// Self.play
///     .shape(progress: isPlaying ? 1 : 0)
///     .fill(.tint)
///     .frame(width: 96, height: 96)
///     .animation(motion.defaultSpatial, value: isPlaying)
/// ```
///
/// Pairing the shapes up is the expensive part and drawing them is not, so make the morph once and
/// keep it, in a `static let` or in `@State`, rather than making one in `body`.
///
/// Give it normalised shapes. Everything in ``ExpressiveMaterialShapes`` is; call
/// ``ExpressiveRoundedPolygon/normalized()`` on one of your own.
public struct ExpressiveMorph: Hashable, Sendable {
    /// The shape at 0.
    public let start: ExpressiveRoundedPolygon
    /// The shape at 1.
    public let end: ExpressiveRoundedPolygon

    /// The two outlines cut to match, curve for curve.
    private let pairs: [Pair]

    private struct Pair: Hashable, Sendable {
        let start: ExpressiveCubic
        let end: ExpressiveCubic
    }

    /// - Parameters:
    ///   - start: the shape at a progress of 0.
    ///   - end: the shape at a progress of 1.
    public init(from start: ExpressiveRoundedPolygon, to end: ExpressiveRoundedPolygon) {
        self.start = start
        self.end = end
        self.pairs = Self.match(start, end)
    }

    /// The outline `progress` of the way from ``start`` to ``end``.
    ///
    /// Progress is not held to 0...1. A spring that overshoots carries the outline a little past
    /// the shape it was going to, as it does on Android.
    public func cubics(at progress: Double) -> [ExpressiveCubic] {
        // A progress that is no number has no outline; the start is the least surprising one.
        let progress = progress.isFinite ? Float(progress) : 0
        var outline = pairs.map { pair in
            ExpressiveCubic(
                ShapePoint.interpolate(pair.start.start, pair.end.start, by: progress),
                ShapePoint.interpolate(pair.start.startControl, pair.end.startControl, by: progress),
                ShapePoint.interpolate(pair.start.endControl, pair.end.endControl, by: progress),
                ShapePoint.interpolate(pair.start.end, pair.end.end, by: progress)
            )
        }
        if let first = outline.first?.start {
            outline[outline.count - 1].end = first
        }
        return outline
    }

    /// The outline `progress` of the way along, in the shapes' own coordinates — `Morph.toPath`.
    ///
    /// `startAngle` turns it about the middle of the unit square until it begins there, in degrees
    /// clockwise from the trailing edge. 0 leaves it as it is.
    public func path(at progress: Double, startAngle: Double = 0) -> Path {
        Path(outline: outline(at: progress, startAngle: startAngle))
    }

    func outline(at progress: Double, startAngle: Double = 0) -> [ExpressiveCubic] {
        cubics(at: progress).turned(toStartAt: startAngle, around: ShapePoint(0.5, 0.5))
    }

    /// The morph as a SwiftUI shape, which fills its frame and animates its progress.
    public func shape(progress: Double, startAngle: Double = 0) -> ExpressiveMorphShape {
        ExpressiveMorphShape(morph: self, progress: progress, startAngle: startAngle)
    }

    /// The box around both shapes — `Morph.calculateBounds`.
    public func approximateBounds() -> (minX: Double, minY: Double, maxX: Double, maxY: Double) {
        union(start.approximateBounds(), end.approximateBounds())
    }

    /// The box around both shapes however they are turned — `Morph.calculateMaxBounds`.
    public func maxBounds() -> (minX: Double, minY: Double, maxX: Double, maxY: Double) {
        union(start.maxBounds(), end.maxBounds())
    }

    private typealias Bounds = (minX: Double, minY: Double, maxX: Double, maxY: Double)

    private func union(_ a: Bounds, _ b: Bounds) -> Bounds {
        (min(a.minX, b.minX), min(a.minY, b.minY), max(a.maxX, b.maxX), max(a.maxY, b.maxY))
    }
}

/// An ``ExpressiveMorph`` part of the way through, as a shape that fills its frame.
///
/// The outline is centred in the frame at every step, as `path(in:)` does for the shapes it runs
/// between. Changing `progress` inside an animation morphs it.
public struct ExpressiveMorphShape: Shape {
    let morph: ExpressiveMorph
    var progress: Double
    let startAngle: Double

    public var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    public func path(in rect: CGRect) -> Path {
        Path(outline: morph.outline(at: progress, startAngle: startAngle).filling(rect))
    }
}

// MARK: - Matching

extension ExpressiveMorph {
    /// Angles closer than this are the same place. `androidx.graphics.shapes`' `AngleEpsilon`.
    private static let angleEpsilon: Float = 1e-6

    /// `Morph.match`: walk both outlines together, and wherever one has a joint and the other does
    /// not, cut the other there.
    private static func match(_ start: ExpressiveRoundedPolygon, _ end: ExpressiveRoundedPolygon) -> [Pair] {
        guard let first = MeasuredPolygon(start),
              let unturned = MeasuredPolygon(end),
              let mapper = ProgressMapper(first.corners, unturned.corners)
        else { return [] }

        // Turn the second outline to begin where the first one's beginning lands on it.
        let cut = mapper.map(0)
        let second = unturned.startingAt(cut)

        var pairs: [Pair] = []
        var index1 = 0
        var index2 = 0
        var segment1: MeasuredCubic? = first.segments[0]
        var segment2: MeasuredCubic? = second.segments[0]

        while let current1 = segment1, let current2 = segment2 {
            // Both ends measured along the first outline, the last of each being the very end.
            let end1 = index1 == first.segments.count - 1 ? 1 : current1.end
            let end2 = index2 == second.segments.count - 1
                ? 1 : mapper.mapBack(positiveModulo(current2.end + cut, 1))
            let nearest = min(end1, end2)

            let piece1: MeasuredCubic
            if end1 > nearest + angleEpsilon {
                let (before, after) = first.split(current1, at: nearest)
                (piece1, segment1) = (before, after)
            } else {
                piece1 = current1
                index1 += 1
                segment1 = index1 < first.segments.count ? first.segments[index1] : nil
            }

            let piece2: MeasuredCubic
            if end2 > nearest + angleEpsilon {
                let (before, after) = second.split(
                    current2, at: positiveModulo(mapper.map(nearest) - cut, 1)
                )
                (piece2, segment2) = (before, after)
            } else {
                piece2 = current2
                index2 += 1
                segment2 = index2 < second.segments.count ? second.segments[index2] : nil
            }

            pairs.append(Pair(start: piece1.cubic, end: piece2.cubic))
        }
        return pairs
    }
}

/// One curve of an outline, and how far round the outline it begins and ends, from 0 to 1.
private struct MeasuredCubic {
    var cubic: ExpressiveCubic
    var start: Float
    var end: Float
}

/// A corner, and how far round the outline the middle of it is.
private struct MeasuredCorner {
    let progress: Float
    let cubics: [ExpressiveCubic]
    let isConvex: Bool

    /// `featureDistSquared`. A corner that points out is never paired with one that points in,
    /// unless there is nothing else.
    func distanceSquared(to other: MeasuredCorner) -> Float {
        guard isConvex == other.isConvex else { return .greatestFiniteMagnitude }
        return (middle - other.middle).lengthSquared
    }

    private var middle: ShapePoint {
        guard let first = cubics.first, let last = cubics.last else { return .zero }
        return (first.start + last.end) / 2
    }
}

/// An outline measured by the angle it turns through about its centre — `MeasuredPolygon` with an
/// `AngleMeasurer`.
private struct MeasuredPolygon {
    let centre: ShapePoint
    private(set) var segments: [MeasuredCubic]
    let corners: [MeasuredCorner]

    /// `nil` when the polygon has no size, and so no angle to measure.
    init?(_ polygon: ExpressiveRoundedPolygon) {
        let centre = polygon.centrePoint
        var cubics: [ExpressiveCubic] = []
        var middles: [(cubic: Int, feature: Int)] = []
        for (index, feature) in polygon.features.enumerated() {
            if case .corner(let curves, _) = feature {
                middles.append((cubics.count + curves.count / 2, index))
            }
            cubics += feature.cubics
        }

        var measures = [Float(0)]
        for cubic in cubics {
            measures.append(measures[measures.count - 1] + Self.sweep(of: cubic, around: centre))
        }
        guard let total = measures.last, total > 0, total.isFinite else { return nil }
        let progress = measures.map { $0 / total }

        self.init(
            centre: centre,
            cubics: cubics,
            progress: progress,
            corners: middles.compactMap { middle in
                guard case .corner(let curves, let isConvex) = polygon.features[middle.feature] else { return nil }
                return MeasuredCorner(
                    progress: (progress[middle.cubic] + progress[middle.cubic + 1]) / 2,
                    cubics: curves,
                    isConvex: isConvex
                )
            }
        )
    }

    private init(
        centre: ShapePoint,
        cubics: [ExpressiveCubic],
        progress: [Float],
        corners: [MeasuredCorner]
    ) {
        self.centre = centre
        self.corners = corners

        // Curves that turn through nothing are left out, and their neighbours close the gap.
        var segments: [MeasuredCubic] = []
        var start: Float = 0
        for (index, cubic) in cubics.enumerated()
        where progress[index + 1] - progress[index] > shapeDistanceEpsilon {
            segments.append(MeasuredCubic(cubic: cubic, start: start, end: progress[index + 1]))
            start = progress[index + 1]
        }
        segments[segments.count - 1].end = 1
        self.segments = segments
    }

    /// The same outline, beginning at `cut`.
    func startingAt(_ cut: Float) -> MeasuredPolygon {
        guard cut >= shapeDistanceEpsilon,
              let target = segments.firstIndex(where: { $0.start <= cut && cut <= $0.end })
        else { return self }

        let count = segments.count
        let (before, after) = split(segments[target], at: cut)
        let cubics = [after.cubic]
            + (1..<count).map { segments[($0 + target) % count].cubic }
            + [before.cubic]
        let progress = [0]
            + (1...count).map { positiveModulo(segments[(target + $0 - 1) % count].end - cut, 1) }
            + [1]
        return MeasuredPolygon(
            centre: centre,
            cubics: cubics,
            progress: progress,
            corners: corners.map {
                MeasuredCorner(
                    progress: positiveModulo($0.progress - cut, 1),
                    cubics: $0.cubics,
                    isConvex: $0.isConvex
                )
            }
        )
    }

    func split(_ segment: MeasuredCubic, at progress: Float) -> (MeasuredCubic, MeasuredCubic) {
        let cut = min(max(progress, segment.start), segment.end)
        let along = (cut - segment.start) / (segment.end - segment.start)
        let sweep = Self.sweep(of: segment.cubic, around: centre)
        let (before, after) = segment.cubic.split(
            at: Self.fraction(of: segment.cubic, turningThrough: along * sweep, around: centre)
        )
        return (
            MeasuredCubic(cubic: before, start: segment.start, end: cut),
            MeasuredCubic(cubic: after, start: cut, end: segment.end)
        )
    }

    // MARK: The angle a curve turns through

    private static let fullTurn = 2 * shapePi

    private static func angle(_ point: ShapePoint, around centre: ShapePoint) -> Float {
        let offset = point - centre
        return (Float(atan2(Double(offset.y), Double(offset.x))) + fullTurn).truncatingRemainder(dividingBy: fullTurn)
    }

    static func sweep(of cubic: ExpressiveCubic, around centre: ShapePoint) -> Float {
        let sweep = positiveModulo(angle(cubic.end, around: centre) - angle(cubic.start, around: centre), fullTurn)
        // A hair under a full turn is a curve that went nowhere and lost the rounding.
        return sweep > fullTurn - shapeDistanceEpsilon ? 0 : sweep
    }

    /// How far along `cubic` it has turned through `sweep`, found by narrowing in on it.
    private static func fraction(
        of cubic: ExpressiveCubic, turningThrough sweep: Float, around centre: ShapePoint
    ) -> Float {
        let start = angle(cubic.start, around: centre)
        func miss(_ t: Float) -> Float {
            abs(positiveModulo(angle(cubic.location(at: t), around: centre) - start, fullTurn) - sweep)
        }
        var low: Float = 0
        var high: Float = 1
        while high - low > 1e-5 {
            let third = (2 * low + high) / 3
            let twoThirds = (2 * high + low) / 3
            if miss(third) < miss(twoThirds) {
                high = twoThirds
            } else {
                low = third
            }
        }
        return (low + high) / 2
    }
}

/// Which place on one outline belongs to which place on the other — `featureMapper` and
/// `FloatMapper`. The paired corners are fixed points, and everything between them is in
/// proportion.
private struct ProgressMapper {
    private let source: [Float]
    private let target: [Float]

    init?(_ corners1: [MeasuredCorner], _ corners2: [MeasuredCorner]) {
        guard !corners1.isEmpty, !corners2.isEmpty else { return nil }
        // Every corner of the simpler shape gets a partner; the richer one keeps some to itself.
        if corners1.count > corners2.count {
            source = Self.partners(of: corners2, in: corners1).map(\.progress)
            target = corners2.map(\.progress)
        } else {
            source = corners1.map(\.progress)
            target = Self.partners(of: corners1, in: corners2).map(\.progress)
        }
    }

    /// `doMapping`: the nearest corner for the first, and for each after that the nearest that keeps
    /// them in order and leaves enough for the rest.
    private static func partners(of few: [MeasuredCorner], in many: [MeasuredCorner]) -> [MeasuredCorner] {
        func nearest(to corner: MeasuredCorner, in range: ClosedRange<Int>) -> Int {
            var best = range.lowerBound
            var shortest = corner.distanceSquared(to: many[best % many.count])
            for index in range.dropFirst() {
                let distance = corner.distanceSquared(to: many[index % many.count])
                if distance < shortest { (best, shortest) = (index, distance) }
            }
            return best
        }

        let first = nearest(to: few[0], in: 0...(many.count - 1))
        var picked = [many[first]]
        var last = first
        for index in 1..<max(few.count, 1) {
            let furthest = first - (few.count - index)
            last = nearest(
                to: few[index],
                in: (last + 1)...(furthest > last ? furthest : furthest + many.count)
            )
            picked.append(many[last % many.count])
        }
        return picked
    }

    func map(_ progress: Float) -> Float { Self.interpolate(progress, source, target) }
    func mapBack(_ progress: Float) -> Float { Self.interpolate(progress, target, source) }

    /// `linearMap`.
    private static func interpolate(_ x: Float, _ xs: [Float], _ ys: [Float]) -> Float {
        let count = xs.count
        let start = xs.indices.first { index in
            let from = xs[index]
            let to = xs[(index + 1) % count]
            return to >= from ? (from...to).contains(x) : x >= from || x <= to
        } ?? 0
        let end = (start + 1) % count
        let spanX = positiveModulo(xs[end] - xs[start], 1)
        let spanY = positiveModulo(ys[end] - ys[start], 1)
        // Corners on top of one another have no room between them to be in proportion.
        let along = spanX < 0.001 ? 0.5 : positiveModulo(x - xs[start], 1) / spanX
        return positiveModulo(ys[start] + spanY * along, 1)
    }
}

private func positiveModulo(_ value: Float, _ modulus: Float) -> Float {
    (value.truncatingRemainder(dividingBy: modulus) + modulus).truncatingRemainder(dividingBy: modulus)
}
