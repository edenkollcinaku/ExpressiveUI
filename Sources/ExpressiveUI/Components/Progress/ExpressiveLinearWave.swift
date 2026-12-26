// A port of the path work in `internal/LinearWavyProgressModifiers.kt` from
// androidx.compose.material3, Copyright 2024 The Android Open Source Project, Apache License 2.0.

import SwiftUI

/// The wave a wavy bar is a piece of: half waves one after another, each a single curve, down and
/// then up.
struct ExpressiveLinearWave {
    /// The height it has to fit in.
    let height: CGFloat
    let strokeWidth: CGFloat
    let wavelength: CGFloat

    /// How far the control point of each half wave is from the middle. The crest is half as far, so
    /// with its stroke the wave just fills the height.
    private var reach: CGFloat { height - strokeWidth }
    private var halfWave: CGFloat { wavelength / 2 }

    /// The piece of the wave from one place on the bar to another.
    ///
    /// - Parameters:
    ///   - shift: how far the wave has travelled, in points. It moves under the bar's ends, which
    ///     stay where they are.
    ///   - amplitude: how much of the wave shows, from 0 to 1.
    func path(from tail: CGFloat, to head: CGFloat, shift: CGFloat, amplitude: Double) -> Path {
        var path = Path()
        guard head > tail else { return path }
        let middle = height / 2

        // Crests less than a point apart run into a line anyway, and there would be no end of them.
        guard amplitude > 0, wavelength >= 1, wavelength < .infinity else {
            path.move(to: CGPoint(x: tail, y: middle))
            path.addLine(to: CGPoint(x: head, y: middle))
            return path
        }

        // The ends are measured along the wave and not along the bar, as if it were pulled straight:
        // that is how Compose cuts them, and it is why they bob a little as it passes.
        let first = (tail + shift) / halfWave
        let last = (head + shift) / halfWave
        for index in Int(first.rounded(.down))...Int(last.rounded(.down)) {
            let half = CGFloat(index)
            let start = first > half ? parameter(atLength: first - half) : 0
            let end = last < half + 1 ? parameter(atLength: last - half) : 1
            guard end > start else { continue }

            let depth = (index % 2 == 0 ? reach : -reach) * CGFloat(amplitude)
            func point(_ along: CGFloat, _ down: CGFloat) -> CGPoint {
                CGPoint(x: halfWave * (half + along) - shift, y: middle + depth * down)
            }
            if path.isEmpty { path.move(to: point(start, 2 * start * (1 - start))) }
            path.addQuadCurve(
                to: point(end, 2 * end * (1 - end)),
                control: point((start + end) / 2, start + end - 2 * start * end)
            )
        }
        return path
    }

    /// How far into the curve of a half wave its length has reached `fraction` of the whole.
    ///
    /// The curve moves along the bar at an even pace and climbs at `slope(t)`, so its length is the
    /// integral of `sqrt(halfWave² + slope²)`, which has the closed form below. Turning a length
    /// back into a slope takes a few steps of Newton's method.
    private func parameter(atLength fraction: CGFloat) -> CGFloat {
        let steepest = 2 * abs(reach)
        guard steepest > 0.0001 else { return fraction }

        func length(_ slope: CGFloat) -> CGFloat {
            let hypotenuse = (halfWave * halfWave + slope * slope).squareRoot()
            return (slope * hypotenuse + halfWave * halfWave * asinh(slope / halfWave)) / 2
        }
        let target = length(steepest) * (1 - 2 * fraction)
        var slope = steepest * (1 - 2 * fraction)
        for _ in 0..<8 {
            let step = (length(slope) - target) / (halfWave * halfWave + slope * slope).squareRoot()
            slope -= step
            if abs(step) < 0.0001 { break }
        }
        return min(max((1 - slope / steepest) / 2, 0), 1)
    }
}

/// Where the parts of a wavy bar are: `LinearProgressDrawingCache.updateDrawPaths`.
struct ExpressiveWavyBarLayout {
    /// The tail and the head of each bar, the ones with nothing to draw left out.
    private(set) var bars: [(tail: CGFloat, head: CGFloat)] = []
    /// The pieces of straight track around them.
    private(set) var track: [(start: CGFloat, end: CGFloat)] = []

    /// - Parameters:
    ///   - fractions: each bar from its tail to its head, the one furthest ahead first.
    ///   - capWidth: how far the caps reach past the ends of a line.
    init(fractions: [(from: Double, to: Double)], width: CGFloat, capWidth: CGFloat, gapSize: CGFloat) {
        guard width >= 2 * capWidth, let leading = fractions.first else { return }
        func place(_ position: CGFloat) -> CGFloat { min(max(position, capWidth), width - capWidth) }

        // The gap opens along with the first of the progress, so without any the track is whole.
        let leadingHead = CGFloat(leading.to) * width
        let spacing = leadingHead < capWidth
            ? 0 : min(leadingHead - capWidth, gapSize) + 2 * capWidth

        // The track is laid from its far end back, stepping over each bar.
        var trackEnd = width - capWidth
        for fraction in fractions where fraction.to > fraction.from {
            let tail = place(CGFloat(fraction.from) * width)
            let head = place(CGFloat(fraction.to) * width)
            if head > tail { bars.append((tail, head)) }
            if trackEnd > head + spacing {
                track.append((max(capWidth, head + spacing), trackEnd))
            }
            trackEnd = max(capWidth, tail - spacing)
        }
        if trackEnd > capWidth {
            track.append((capWidth, trackEnd))
        }
    }
}
