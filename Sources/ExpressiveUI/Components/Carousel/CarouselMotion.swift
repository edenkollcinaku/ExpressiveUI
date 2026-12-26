import Foundation

/// A fling with nothing to stop it: Android's own scroll friction. A port of `FlingCalculator` and
/// `AndroidFlingSpline`, which are `android.widget.Scroller`.
///
/// It is not the exponential decay iOS scroll views use. How far and for how long both follow from
/// the velocity, and the way there is one fixed curve, so a fling here ends where it does on a phone.
struct CarouselDecay: Equatable {
    /// `ViewConfiguration.getScrollFriction()`.
    private static let friction = 0.015
    /// Earth's gravity in inches per second squared, at 160 points to the inch, times the 0.84 that
    /// `Scroller` calls "look and feel tuning".
    private static let physicalCoefficient = 9.80665 * 39.37 * 160 * 0.84
    private static let decelerationRate = log(0.78) / log(0.9)
    private static let inflection = 0.35
    /// `computeSplineInfo` fills a table with this curve, which is an ordinary cubic Bézier: the
    /// tension lines cross at 0.35, with a start tension of 0.5 and an end tension of 1.
    private static let spline = ExpressiveCubicBezier(x1: 0.175, y1: 0.5, x2: 0.35, y2: 1)

    /// Points, signed as the velocity is.
    let distance: CGFloat
    /// Seconds.
    let duration: TimeInterval

    init(velocity: CGFloat) {
        guard velocity.isFinite, velocity != 0 else {
            distance = 0
            duration = 0
            return
        }
        let resistance = Self.friction * Self.physicalCoefficient
        let deceleration = log(Self.inflection * abs(Double(velocity)) / resistance)
        let rate = Self.decelerationRate
        let length = resistance * exp(rate / (rate - 1) * deceleration)
        distance = CGFloat(length) * (velocity < 0 ? -1 : 1)
        duration = exp(deceleration / (rate - 1))
    }

    func travelled(at time: TimeInterval) -> CGFloat {
        guard duration > 0 else { return distance }
        return distance * CGFloat(Self.spline(time / duration))
    }

    func velocity(at time: TimeInterval) -> CGFloat {
        guard duration > 0, time < duration else { return 0 }
        // Compose reads the slope off its table of a hundred steps.
        let step = floor(max(time, 0) / duration * 100)
        let slope = (Self.spline((step + 1) / 100) - Self.spline(step / 100)) * 100
        return distance * CGFloat(slope / duration)
    }
}

extension ExpressiveSpring {
    /// How far a spring still is from its target, and how fast it is moving, `time` seconds after it
    /// was `displacement` away and moving at `velocity`. A port of `SpringSimulation.updateValues`.
    func displacement(from displacement: Double, velocity: Double, at time: TimeInterval) -> (value: Double, velocity: Double) {
        let frequency = stiffness.squareRoot()
        let decay = -dampingRatio * frequency

        if dampingRatio > 1 {
            let spread = frequency * (dampingRatio * dampingRatio - 1).squareRoot()
            let plus = decay + spread
            let minus = decay - spread
            let b = (minus * displacement - velocity) / (minus - plus)
            let a = displacement - b
            return (
                a * exp(minus * time) + b * exp(plus * time),
                a * minus * exp(minus * time) + b * plus * exp(plus * time)
            )
        }

        if dampingRatio == 1 {
            let b = velocity + frequency * displacement
            let value = (displacement + b * time) * exp(decay * time)
            return (value, value * decay + b * exp(decay * time))
        }

        let damped = frequency * (1 - dampingRatio * dampingRatio).squareRoot()
        let cosine = displacement
        let sine = (-decay * displacement + velocity) / damped
        let value = exp(decay * time) * (cosine * cos(damped * time) + sine * sin(damped * time))
        let slope = exp(decay * time) * damped * (sine * cos(damped * time) - cosine * sin(damped * time))
        return (value, value * decay + slope)
    }
}

/// A carousel moving with no finger on it, as a function of time. Being one, it can be asked where it
/// is at any moment, which is what lets a finger land on it without the content jumping.
struct CarouselMotion: Equatable {
    enum Curve: Equatable {
        /// Towards `target`. A spring that lands an item ends the moment it gets there, however fast it
        /// is still going; one asked for from code may swing past.
        case spring(ExpressiveSpring, target: CGFloat, stopsAtTarget: Bool)
        /// Slowing down, for `distance` at most.
        case decay(CarouselDecay, distance: CGFloat)
    }

    let curve: Curve
    let start: TimeInterval
    let origin: CGFloat
    let velocity: CGFloat

    var target: CGFloat {
        switch curve {
        case let .spring(_, target, _): return target
        case let .decay(_, distance): return origin + distance
        }
    }

    struct Sample: Equatable {
        var offset: CGFloat
        var velocity: CGFloat
        var isFinished: Bool
    }

    func sample(at time: TimeInterval) -> Sample {
        let elapsed = max(time - start, 0)
        switch curve {
        case let .spring(spring, target, stopsAtTarget):
            let ahead = spring.displacement(from: origin - target, velocity: velocity, at: elapsed)
            // An overshoot is the displacement changing sign, and a spring already at its target has
            // nowhere to go.
            let hasArrived = stopsAtTarget && (origin == target || (origin < target) != (ahead.value < 0))
            // 0.01 is Compose's default visibility threshold.
            let hasSettled = abs(ahead.value) < 0.01 && abs(ahead.velocity) < 1
            if hasArrived || hasSettled || !ahead.value.isFinite {
                return Sample(offset: target, velocity: hasArrived ? ahead.velocity : 0, isFinished: true)
            }
            return Sample(offset: target + ahead.value, velocity: ahead.velocity, isFinished: false)

        case let .decay(decay, distance):
            let travelled = decay.travelled(at: elapsed)
            let isFinished = abs(travelled) >= abs(distance) || elapsed >= decay.duration
            return Sample(
                offset: origin + (isFinished ? distance : travelled),
                velocity: decay.velocity(at: elapsed),
                isFinished: isFinished
            )
        }
    }
}

/// What Android does to a scroll view that is pulled past its end: it stretches, a few per cent at the
/// most, and stays where it is. A port of the parts of `android.widget.EdgeEffect` that say how far.
enum CarouselStretch {
    /// `NATURAL_FREQUENCY` and `DAMPING_RATIO`, for letting go.
    static let spring = ExpressiveSpring(dampingRatio: 0.98, stiffness: 24.657 * 24.657)

    /// How many times its own width a carousel is drawn at. `dampStretchVector`.
    ///
    /// The shader Android draws this with stretches the pulled edge a little more than the rest. Drawing
    /// the whole row that much wider is within 2 points of it.
    static func scale(pull: CGFloat, width: CGFloat) -> CGFloat {
        guard width > 0 else { return 1 }
        let distance = abs(Double(pull / width))
        return 1 + CGFloat(0.016 * distance + 0.016 * (1 - exp(-distance * M_E / 0.33)))
    }
}
