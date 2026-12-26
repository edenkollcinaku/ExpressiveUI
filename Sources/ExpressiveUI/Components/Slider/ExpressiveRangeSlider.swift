import SwiftUI

/// Material 3 Expressive's range slider: the same track with a handle at each end of the selection.
///
/// ```swift
/// ExpressiveRangeSlider(range: $price, in: 0...500, step: 25)
/// ```
///
/// The extra handle adds a third run of track — unfilled before the first handle, filled between
/// them, unfilled after the second — so both of the track's ends now carry a stop indicator, and
/// each of them leaves with its run when a handle is dragged out to it.
///
/// The handles cannot cross. Whichever one the touch started nearest is the one that moves, and it
/// stops at its neighbour rather than pushing past it. When they are on top of one another the way
/// the finger moves decides, so a range that has been closed up opens in either direction.
public struct ExpressiveRangeSlider: View {
    /// One of the two handles. The start is the lower bound, whichever side that is on.
    public enum Handle: Hashable, Sendable {
        case start, end
    }

    @Binding private var range: ClosedRange<Double>
    private let bounds: ClosedRange<Double>
    private let step: Double?
    private let size: ExpressiveSliderSize
    private let colors: ExpressiveSliderColors
    private let startLabel: LocalizedStringKey
    private let endLabel: LocalizedStringKey
    private let onEditingChanged: (Bool) -> Void
    private var onHeldHandleChange: ((Handle?) -> Void)?

    /// A continuous range slider.
    ///
    /// - Parameters:
    ///   - startLabel: What VoiceOver calls the lower handle. Say what it is the start of if you can.
    ///   - endLabel: What it calls the upper one.
    ///   - onEditingChanged: Called with `true` when an edit starts and `false` when it ends.
    public init(
        range: Binding<ClosedRange<Double>>,
        in bounds: ClosedRange<Double> = 0...1,
        size: ExpressiveSliderSize = .extraSmall,
        colors: ExpressiveSliderColors = ExpressiveSliderColors(),
        startLabel: LocalizedStringKey = "Range start",
        endLabel: LocalizedStringKey = "Range end",
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self._range = range
        self.bounds = bounds
        self.step = nil
        self.size = size
        self.colors = colors
        self.startLabel = startLabel
        self.endLabel = endLabel
        self.onEditingChanged = onEditingChanged
    }

    /// A discrete range slider, stepping by `step`. See ``ExpressiveSlider``.
    public init(
        range: Binding<ClosedRange<Double>>,
        in bounds: ClosedRange<Double> = 0...1,
        step: Double,
        size: ExpressiveSliderSize = .extraSmall,
        colors: ExpressiveSliderColors = ExpressiveSliderColors(),
        startLabel: LocalizedStringKey = "Range start",
        endLabel: LocalizedStringKey = "Range end",
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self._range = range
        self.bounds = bounds
        self.step = step > 0 ? step : nil
        self.size = size
        self.colors = colors
        self.startLabel = startLabel
        self.endLabel = endLabel
        self.onEditingChanged = onEditingChanged
    }

    /// Calls `action` with the handle that is held, and with nil when it is let go.
    ///
    /// A handle is held from the moment a finger is on it, before that is an edit, and while a key or
    /// VoiceOver moves it. Compose tells the two apart by `startThumbInteractionSource` and
    /// `endThumbInteractionSource`.
    public func onHeldHandleChange(_ action: @escaping (Handle?) -> Void) -> ExpressiveRangeSlider {
        var slider = self
        slider.onHeldHandleChange = action
        return slider
    }

    public var body: some View {
        ExpressiveSliderCore(
            bounds: bounds,
            step: step,
            size: size,
            colors: colors,
            // Through the binding rather than through a closure of its own, so that a caller's
            // `$range.animation()` still animates.
            lower: $range[.lower, in: bounds, step: step],
            upper: $range[.upper, in: bounds, step: step],
            lowerLabel: startLabel,
            upperLabel: endLabel,
            onEditingChanged: onEditingChanged,
            onHeldHandleChange: onHeldHandleChange.map { action in
                { handle in action(handle.map { $0 == .lower ? .start : .end }) }
            }
        )
        .accessibilityElement(children: .contain)
    }
}

extension ClosedRange where Bound == Double {
    /// One end of a range, as something that can be set by itself. The ends never pass one another:
    /// the other one holds its ground.
    ///
    /// It is written along with the first, though, from where the slider shows it. A range that came in
    /// between two steps would otherwise go back out with one end on a step and the other still off it.
    subscript(handle: ExpressiveSliderHandle, in bounds: ClosedRange<Double>, step step: Double?) -> Double {
        get { handle == .lower ? lowerBound : upperBound }
        set {
            let shown = ExpressiveSliderValues(lower: lowerBound, upper: upperBound, in: bounds, step: step)
            let lower = shown[.lower]
            switch handle {
            case .lower: self = Swift.min(newValue, shown.upper)...shown.upper
            case .upper: self = lower...Swift.max(newValue, lower)
            }
        }
    }
}
