import Foundation

// The snapping, the limits and the key steps here are `SliderState`, `RangeSliderState` and
// `slideOnKeyEvents` from androidx.compose.material3's Slider.kt.

/// Which of a slider's handles. A slider with one has only the upper: the filled run ends at it.
enum ExpressiveSliderHandle: Hashable {
    case lower, upper
}

/// What a key asks a handle to do. `slideOnKeyEvents` in Slider.kt.
enum ExpressiveSliderMove: Equatable {
    /// One step, or a hundredth of a continuous slider.
    case step(forward: Bool)
    /// A tenth of the steps, and never fewer than one or more than ten. A tenth of a continuous slider.
    case page(forward: Bool)
    case toStart
    case toEnd
}

/// Where the handles stand, and where a touch, a key or an assistive adjustment would take them.
///
/// Compose's `SliderState` and `RangeSliderState`, less the part that is SwiftUI's to keep. The values
/// here have already been brought inside the bounds and onto a tick, so a binding holding something
/// in between is drawn where the slider would put it, and is not written to until the reader moves it.
struct ExpressiveSliderValues: Equatable {
    let bounds: ClosedRange<Double>
    let step: Double?
    /// Nil on a slider with one handle.
    let lower: Double?
    let upper: Double

    init(lower: Double? = nil, upper: Double, in bounds: ClosedRange<Double>, step: Double?) {
        self.bounds = bounds
        self.step = step
        let lower = lower.map { ExpressiveSliderScale.snapped($0, in: bounds, step: step) }
        self.lower = lower
        self.upper = Swift.max(ExpressiveSliderScale.snapped(upper, in: bounds, step: step), lower ?? bounds.lowerBound)
    }

    subscript(handle: ExpressiveSliderHandle) -> Double {
        handle == .lower ? lower ?? bounds.lowerBound : upper
    }

    /// How far a handle can go: to the end of the track on one side, and to its neighbour on the other.
    func limits(of handle: ExpressiveSliderHandle) -> ClosedRange<Double> {
        switch handle {
        case .lower: return bounds.lowerBound...upper
        case .upper: return (lower ?? bounds.lowerBound)...bounds.upperBound
        }
    }

    /// The value a handle takes when it is put at `value`.
    func value(of handle: ExpressiveSliderHandle, at value: Double) -> Double {
        let snapped = ExpressiveSliderScale.snapped(value, in: bounds, step: step)
        let limits = limits(of: handle)
        return Swift.min(Swift.max(snapped, limits.lowerBound), limits.upperBound)
    }

    func value(of handle: ExpressiveSliderHandle, after move: ExpressiveSliderMove) -> Double {
        let limits = limits(of: handle)
        switch move {
        case .toStart: return limits.lowerBound
        case .toEnd: return limits.upperBound
        case let .step(forward): return moved(handle, by: forward ? 1 : -1)
        case let .page(forward):
            let steps = step.map { ExpressiveSliderScale.intervals(in: bounds, step: $0) } ?? 100
            let page = Swift.min(Swift.max((steps / 10).rounded(.down), 1), 10)
            return moved(handle, by: forward ? page : -page)
        }
    }

    /// A swipe up or down under VoiceOver: a step, or a twentieth of where a continuous handle can go,
    /// which is what TalkBack moves a Compose slider by.
    func value(of handle: ExpressiveSliderHandle, adjustedForward isForward: Bool) -> Double {
        guard step == nil else { return moved(handle, by: isForward ? 1 : -1) }
        let limits = limits(of: handle)
        let delta = (limits.upperBound - limits.lowerBound) / 20
        return value(of: handle, at: self[handle] + (isForward ? delta : -delta))
    }

    /// Counted in steps rather than added in values, so that a short last interval is one step like
    /// any other.
    private func moved(_ handle: ExpressiveSliderHandle, by count: Double) -> Double {
        guard let step else {
            let delta = (bounds.upperBound - bounds.lowerBound) / 100
            return value(of: handle, at: self[handle] + count * delta)
        }
        let index = ExpressiveSliderScale.index(of: self[handle], in: bounds, step: step)
        return value(of: handle, at: ExpressiveSliderScale.value(atIndex: index + count, in: bounds, step: step))
    }
}

/// Values to fractions and back, and where the ticks are.
///
/// Shared by every slider, and free functions rather than methods so the arithmetic can be tested
/// without a view.
enum ExpressiveSliderScale {
    static func fraction(of value: Double, in bounds: ClosedRange<Double>) -> Double {
        let span = bounds.upperBound - bounds.lowerBound
        guard span > 0, !value.isNaN else { return 0 }
        return Swift.min(Swift.max((value - bounds.lowerBound) / span, 0), 1)
    }

    static func value(atFraction fraction: Double, in bounds: ClosedRange<Double>, step: Double?) -> Double {
        let fraction = Swift.min(Swift.max(fraction, 0), 1)
        // The bound itself rather than the sum, which can miss it by a rounding error.
        let raw = fraction == 1
            ? bounds.upperBound
            : bounds.lowerBound + fraction * (bounds.upperBound - bounds.lowerBound)
        return snapped(raw, in: bounds, step: step)
    }

    /// `value` inside the bounds and on the nearest tick, the lower of two that are as near.
    /// `SliderState.calculateSnappedValue`.
    static func snapped(_ value: Double, in bounds: ClosedRange<Double>, step: Double?) -> Double {
        guard !value.isNaN else { return bounds.lowerBound }
        let clamped = Swift.min(Swift.max(value, bounds.lowerBound), bounds.upperBound)
        guard let step, step > 0, bounds.upperBound > bounds.lowerBound else { return clamped }
        let index = index(of: clamped, in: bounds, step: step)
        return self.value(atIndex: index, in: bounds, step: step)
    }

    /// How many steps the range takes, the last of them short if it does not divide evenly. Held as a
    /// `Double` because a caller's step can be small enough to ask for more of them than fit in an
    /// `Int`.
    ///
    /// The tolerance is for a step that does divide the range and whose quotient comes out a hair
    /// over, as 0.3 into 0.1...0.4 does.
    static func intervals(in bounds: ClosedRange<Double>, step: Double) -> Double {
        let count = (bounds.upperBound - bounds.lowerBound) / step
        return Swift.max((count - 1e-9 * Swift.max(count, 1)).rounded(.up), 1)
    }

    /// The tick a value is nearest to, counted from the lower bound.
    static func index(of value: Double, in bounds: ClosedRange<Double>, step: Double) -> Double {
        let last = intervals(in: bounds, step: step)
        let below = Swift.min(((value - bounds.lowerBound) / step).rounded(.down), last)
        let above = Swift.min(below + 1, last)
        let toBelow = value - self.value(atIndex: below, in: bounds, step: step)
        let toAbove = self.value(atIndex: above, in: bounds, step: step) - value
        return toAbove < toBelow ? above : below
    }

    /// The value of a tick. The last is the upper bound itself, whatever the step adds up to.
    static func value(atIndex index: Double, in bounds: ClosedRange<Double>, step: Double) -> Double {
        if index <= 0 { return bounds.lowerBound }
        if index >= intervals(in: bounds, step: step) { return bounds.upperBound }
        return bounds.lowerBound + index * step
    }

    /// Past this many intervals the ticks stop being drawn. They would be a solid line of dots
    /// well before it, and the count is the caller's arithmetic rather than a fixed number, so this
    /// is the ceiling that keeps a step of `1e-9` from asking for a billion of them. The value is
    /// still snapped — only the marks go.
    static let tickLimit = 1000.0

    /// Every value the slider can be set to, as a fraction, both ends included.
    ///
    /// The ends are in the list because the drawing needs to know which ticks they are in order to
    /// leave them out: the far one is already drawn as the stop indicator.
    static func tickFractions(in bounds: ClosedRange<Double>, step: Double?) -> [Double] {
        guard let step, step > 0 else { return [] }
        let span = bounds.upperBound - bounds.lowerBound
        guard span > 0 else { return [] }

        let intervals = intervals(in: bounds, step: step)
        guard intervals > 0, intervals <= tickLimit else { return [] }

        // Counted rather than accumulated: adding the step repeatedly drifts, and a tick a fraction
        // of a point off the value it stands for is a tick the handle does not land on.
        var fractions = (0..<Int(intervals)).map { Swift.min(Double($0) * step / span, 1) }
        fractions.append(1)
        return fractions
    }
}
