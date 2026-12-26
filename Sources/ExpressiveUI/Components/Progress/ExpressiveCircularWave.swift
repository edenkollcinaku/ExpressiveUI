// A port of the path work in `internal/CircularWavyProgressModifiers.kt` from
// androidx.compose.material3, Copyright 2024 The Android Open Source Project, Apache License 2.0.

import SwiftUI

/// The two outlines a wavy ring is a piece of — `CircularShapes`.
///
/// The track is a circle and the wave is a star, rounded until it ripples. Between the two, while
/// the wave comes and goes, the one morphs into the other.
struct ExpressiveCircularWave {
    /// How many crests go round. A whole number of them, so the wave meets itself without a seam.
    let crests: Int
    private let morph: ExpressiveMorph

    /// - Parameter radius: of the ring the wave runs along, in the middle of its stroke.
    static func crests(radius: CGFloat, wavelength: CGFloat) -> Int {
        guard radius > 0, wavelength > 0 else { return 5 }
        // `MinCircularVertexCount`, and an end to it: past this the crests are closer than a pixel.
        return Int(min(max(5, (2 * .pi * radius / wavelength).rounded()), 360))
    }

    init(crests: Int) {
        self.crests = crests
        morph = ExpressiveMorph(
            from: ExpressiveRoundedPolygon.circle(sides: crests).normalized(),
            to: ExpressiveRoundedPolygon.star(
                pointsPerRadius: crests,
                innerRadius: 0.75,
                rounding: ExpressiveCornerRounding(radius: 0.35, smoothing: 0.4),
                innerRounding: ExpressiveCornerRounding(radius: 0.5)
            ).normalized()
        )
    }

    /// The outline at `amplitude`, from twelve o'clock round, fitted into a ring whose stroke stays
    /// inside `size`.
    func outline(amplitude: Double, strokeWidth: CGFloat, in size: CGSize) -> ExpressiveOutlineMeasure {
        let side = max(min(size.width, size.height) - strokeWidth, 0)
        return ExpressiveOutlineMeasure(
            morph.outline(at: amplitude, startAngle: 270).filling(CGRect(
                x: (size.width - side) / 2, y: (size.height - side) / 2, width: side, height: side
            ))
        )
    }
}

/// A closed outline that can be cut by length, as Android's `PathMeasure` does it.
struct ExpressiveOutlineMeasure {
    private let cubics: [ExpressiveCubic]
    /// How long the outline is at each step along each curve.
    private let lengths: [CGFloat]
    private static let steps = 16

    var length: CGFloat { lengths.last ?? 0 }

    init(_ cubics: [ExpressiveCubic]) {
        self.cubics = cubics
        var lengths: [CGFloat] = [0]
        lengths.reserveCapacity(cubics.count * Self.steps + 1)
        for cubic in cubics {
            var previous = cubic.start
            for step in 1...Self.steps {
                let point = cubic.location(at: Float(step) / Float(Self.steps))
                lengths.append(lengths[lengths.count - 1] + CGFloat((point - previous).length))
                previous = point
            }
        }
        self.lengths = lengths
    }

    /// The stretch from one length to another. It may start anywhere up to once round, and may run
    /// past the end of the outline and on from its beginning.
    func path(from start: CGFloat, to end: CGFloat) -> Path {
        var path = Path()
        guard length > 0, end > start else { return path }
        let first = position(at: start)
        let last = position(at: end)
        for index in first.cubic...last.cubic {
            var piece = cubics[index % cubics.count]
            // The end is cut first, and the start then falls at a fraction of what is left.
            let from = index == first.cubic ? first.fraction : 0
            let to = index == last.cubic ? last.fraction : 1
            guard to > from else { continue }
            if to < 1 { piece = piece.split(at: to).0 }
            if from > 0 { piece = piece.split(at: from / to).1 }
            if path.isEmpty { path.move(to: piece.anchor0) }
            path.addCurve(to: piece.anchor1, control1: piece.control0, control2: piece.control1)
        }
        return path
    }

    /// The curve a length falls on, counted on past the last one when it has gone round, and how far
    /// into it.
    private func position(at distance: CGFloat) -> (cubic: Int, fraction: Float) {
        let turns = (distance / length).rounded(.down)
        let along = distance - turns * length
        var low = 0
        var high = lengths.count - 1
        while high - low > 1 {
            let middle = (low + high) / 2
            if lengths[middle] <= along { low = middle } else { high = middle }
        }
        let step = lengths[high] - lengths[low]
        let into = CGFloat(low % Self.steps) + (step > 0 ? (along - lengths[low]) / step : 0)
        return (
            low / Self.steps + Int(turns) * cubics.count,
            Float(min(into / CGFloat(Self.steps), 1))
        )
    }
}
