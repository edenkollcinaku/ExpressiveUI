import Foundation

/// The shared bones of both linear indicators: what the bars are doing at a given moment.
enum ExpressiveLinearProgressMotion {
    /// `LinearAnimationDuration`, and the four head and tail keyframes that run inside it.
    static let cycle: Double = 1.750

    static let firstHead = (delay: 0.0, duration: 1.0)
    static let firstTail = (delay: 0.25, duration: 1.0)
    static let secondHead = (delay: 0.65, duration: 0.85)
    static let secondTail = (delay: 0.9, duration: 0.85)

    /// The two bars, each from its tail to its head, as fractions of the track.
    struct Positions {
        let first: (from: Double, to: Double)
        let second: (from: Double, to: Double)

        /// The one that sets off first is ahead of the other for as long as both are there.
        var both: [(from: Double, to: Double)] { [first, second] }

        /// The pieces of track around the bars, each kept `gap` away from them. A piece that would
        /// have no room is left out.
        func track(gap: Double) -> [(from: Double, to: Double)] {
            var pieces: [(from: Double, to: Double)] = []
            // Ahead of the first bar.
            if first.to < 1 - gap {
                pieces.append((first.to > 0 ? first.to + gap : 0, 1))
            }
            // Between the two.
            if first.from > gap {
                pieces.append((
                    second.to > 0 ? second.to + gap : 0,
                    first.from < 1 ? first.from - gap : 1
                ))
            }
            // Behind the second.
            if second.from > gap {
                pieces.append((0, second.from < 1 ? second.from - gap : 1))
            }
            return pieces
        }
    }

    /// Where the two bars are, `time` seconds after the indicator appeared.
    static func positions(at time: Double) -> Positions {
        let now = time.truncatingRemainder(dividingBy: cycle)
        return Positions(
            first: (
                position(at: now, delay: firstTail.delay, duration: firstTail.duration),
                position(at: now, delay: firstHead.delay, duration: firstHead.duration)
            ),
            second: (
                position(at: now, delay: secondTail.delay, duration: secondTail.duration),
                position(at: now, delay: secondHead.delay, duration: secondHead.duration)
            )
        )
    }

    /// One keyframe: flat at 0 until its delay, eased to 1 over its duration, flat at 1 after.
    private static func position(at time: Double, delay: Double, duration: Double) -> Double {
        let elapsed = time - delay
        guard elapsed > 0 else { return 0 }
        guard elapsed < duration else { return 1 }
        return ExpressiveCubicBezier.emphasizedAccelerate(elapsed / duration)
    }
}

/// What a circular indeterminate indicator is doing at a given moment.
///
/// Its six seconds are not one motion but three laid over each other: the whole thing turns three
/// times, the arc's own start angle steps round in quarters, and the arc itself grows and shrinks.
/// The quarter-turns are the part that gives it its character, for it lunges, waits and lunges
/// again, and they are keyframes rather than a curve, so they are spelled out here.
enum ExpressiveCircularProgressMotion {
    /// `CircularAnimationProgressDuration`.
    static let cycle: Double = 6.0
    /// `CircularGlobalRotationDegreesTarget`: three full turns per cycle.
    static let globalRotation: Double = 1080
    /// `CircularAnimationAdditionalRotationDuration` and `...Delay`.
    static let stepDuration: Double = 0.3
    static let stepInterval: Double = 1.5
    /// `CircularIndeterminateMinProgress` and `...MaxProgress`.
    static let minimumSweep: Double = 0.1
    static let maximumSweep: Double = 0.87

    /// Where the arc's start sits, in degrees from the trailing edge, at `time` seconds into the
    /// loop.
    static func rotation(at time: Double) -> Double {
        let now = time.truncatingRemainder(dividingBy: cycle)
        let steady = now / cycle * globalRotation

        // Four quarter-turns, each taking 300ms and then holding until the next 1500ms mark. They
        // run at an even pace: the easing Compose names there belongs to the hold after the turn,
        // where nothing moves, because a keyframe's easing is for the stretch that it starts.
        let stepped = (0..<4).reduce(0.0) { turned, step in
            let elapsed = now - Double(step) * stepInterval
            return turned + 90 * min(max(elapsed / stepDuration, 0), 1)
        }
        return steady + stepped
    }

    /// How much of the circle the arc covers, as a fraction, at `time` seconds into the loop.
    static func sweep(at time: Double) -> Double {
        let now = time.truncatingRemainder(dividingBy: cycle)
        let half = cycle / 2
        if now <= half {
            return minimumSweep + (maximumSweep - minimumSweep) * (now / half)
        }
        let closing = ExpressiveCubicBezier.standard((now - half) / half)
        return maximumSweep - (maximumSweep - minimumSweep) * closing
    }
}
