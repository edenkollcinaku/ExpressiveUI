import SwiftUI

/// Material 3 Expressive's slider.
///
/// ```swift
/// ExpressiveSlider(value: $volume, in: 0...1)
/// ExpressiveSlider(value: $rating, in: 0...5, step: 1)
/// ExpressiveSlider(value: $balance, in: -50...50, origin: .center, size: .medium)
/// ```
///
/// Not a tinted `Slider`. Material 3 Expressive rebuilt this control: the track is 16pt rather than
/// 4, the handle is a 4x44 bar rather than a knob, and the two do not overlap — a 6pt gap is cut out
/// of the track on each side of the handle, and the ends facing that gap are rounded to 2pt while
/// the track's outer ends stay fully round. A dot sits a corner's width in from the far end of the
/// track and disappears with the run it belongs to when the handle is dragged onto it.
///
/// Pass `step` to make it discrete. Every reachable value then gets a tick, the handle parks on
/// them, and the two that would collide with the end dot or sit under the handle's gap are dropped
/// rather than drawn into each other. A value between two steps is drawn on the nearer one.
///
/// Touching it changes nothing until the finger lifts or starts to move along it, so a page can be
/// scrolled by a finger that lands on a slider.
public struct ExpressiveSlider: View {
    @Binding private var value: Double
    private let bounds: ClosedRange<Double>
    private let step: Double?
    private let origin: ExpressiveSliderOrigin
    private let size: ExpressiveSliderSize
    private let colors: ExpressiveSliderColors
    private let onEditingChanged: (Bool) -> Void

    /// A continuous slider.
    ///
    /// - Parameters:
    ///   - origin: Where the track fills from.
    ///   - onEditingChanged: Called with `true` when a drag starts and `false` when it ends, however
    ///     it ends, which is SwiftUI's spelling of Compose's `onValueChangeFinished`. A tap, a key
    ///     and a VoiceOver adjustment each count as one.
    public init(
        value: Binding<Double>,
        in bounds: ClosedRange<Double> = 0...1,
        origin: ExpressiveSliderOrigin = .start,
        size: ExpressiveSliderSize = .extraSmall,
        colors: ExpressiveSliderColors = ExpressiveSliderColors(),
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self._value = value
        self.bounds = bounds
        self.step = nil
        self.origin = origin
        self.size = size
        self.colors = colors
        self.onEditingChanged = onEditingChanged
    }

    /// A discrete slider, stepping by `step`.
    ///
    /// Compose counts the ticks *between* the ends instead, so its `steps` is this one's
    /// `(upper - lower) / step - 1`. `step` is the familiar spelling here because it is the one
    /// SwiftUI's own `Slider` takes, and it does not have to be re-derived when the bounds change.
    ///
    /// A step that does not divide the range evenly is honoured rather than rounded: the ticks go
    /// where the values actually are, which leaves the last interval short. The upper bound can
    /// always be reached.
    ///
    /// The handle jumps from step to step. To have a tap or a key slide it there instead, animate the
    /// binding, as Google's vertical samples do: `$rating.animation(motion.fastEffects)`. A drag still
    /// keeps to the finger.
    public init(
        value: Binding<Double>,
        in bounds: ClosedRange<Double> = 0...1,
        step: Double,
        origin: ExpressiveSliderOrigin = .start,
        size: ExpressiveSliderSize = .extraSmall,
        colors: ExpressiveSliderColors = ExpressiveSliderColors(),
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self._value = value
        self.bounds = bounds
        self.step = step > 0 ? step : nil
        self.origin = origin
        self.size = size
        self.colors = colors
        self.onEditingChanged = onEditingChanged
    }

    public var body: some View {
        ExpressiveSliderCore(
            origin: origin,
            bounds: bounds,
            step: step,
            size: size,
            colors: colors,
            upper: $value,
            onEditingChanged: onEditingChanged
        )
    }
}

/// Material 3 Expressive's slider standing up. Compose's `VerticalSlider`.
///
/// ```swift
/// ExpressiveVerticalSlider(value: $level, in: 0...100, topToBottom: false)
///     .frame(height: 300)
/// ```
///
/// The same control as ``ExpressiveSlider`` with its axis turned: a 16pt wide track that fills the
/// height it is given, and a 44x4 handle across it. It is dragged up and down, so inside a page that
/// scrolls the same way it is the slider that moves and not the page.
public struct ExpressiveVerticalSlider: View {
    @Binding private var value: Double
    private let bounds: ClosedRange<Double>
    private let step: Double?
    private let topToBottom: Bool
    private let origin: ExpressiveSliderOrigin
    private let size: ExpressiveSliderSize
    private let colors: ExpressiveSliderColors
    private let onEditingChanged: (Bool) -> Void

    /// A continuous slider.
    ///
    /// - Parameters:
    ///   - topToBottom: Where the lower bound is. True, as Compose has it, puts it at the top and
    ///     fills downwards; false is what a volume control wants.
    ///   - size: Given for a slider lying down, so its `trackHeight` is this one's width.
    ///   - onEditingChanged: Called with `true` when an edit starts and `false` when it ends.
    public init(
        value: Binding<Double>,
        in bounds: ClosedRange<Double> = 0...1,
        topToBottom: Bool = true,
        origin: ExpressiveSliderOrigin = .start,
        size: ExpressiveSliderSize = .extraSmall,
        colors: ExpressiveSliderColors = ExpressiveSliderColors(),
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self._value = value
        self.bounds = bounds
        self.step = nil
        self.topToBottom = topToBottom
        self.origin = origin
        self.size = size
        self.colors = colors
        self.onEditingChanged = onEditingChanged
    }

    /// A discrete slider, stepping by `step`. See ``ExpressiveSlider``.
    public init(
        value: Binding<Double>,
        in bounds: ClosedRange<Double> = 0...1,
        step: Double,
        topToBottom: Bool = true,
        origin: ExpressiveSliderOrigin = .start,
        size: ExpressiveSliderSize = .extraSmall,
        colors: ExpressiveSliderColors = ExpressiveSliderColors(),
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self._value = value
        self.bounds = bounds
        self.step = step > 0 ? step : nil
        self.topToBottom = topToBottom
        self.origin = origin
        self.size = size
        self.colors = colors
        self.onEditingChanged = onEditingChanged
    }

    public var body: some View {
        ExpressiveSliderCore(
            axis: .vertical,
            fillsUpwards: !topToBottom,
            origin: origin,
            bounds: bounds,
            step: step,
            size: size,
            colors: colors,
            upper: $value,
            onEditingChanged: onEditingChanged
        )
    }
}
