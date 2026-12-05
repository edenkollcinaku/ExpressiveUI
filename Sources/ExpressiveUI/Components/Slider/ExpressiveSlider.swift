import SwiftUI

/// The measurements a Material slider is made of, every one a `SliderTokens` value.
///
/// They sit here rather than on the views because the one-handled and two-handled sliders are the
/// same control with a handle added, and a number that drifted between the two would show up as a
/// gap that does not match.
enum ExpressiveSliderMetrics {
    /// `InactiveTrackHeight` / `ActiveTrackHeight`. Sixteen points — Material 3 Expressive's slider
    /// is four times the thickness of the one before it, which is why a handle has to cut a gap
    /// rather than ride on top.
    static let trackHeight: CGFloat = 16
    /// `HandleWidth`. The handle is a 4pt bar, not a knob.
    static let thumbWidth: CGFloat = 4
    /// `HandleHeight`, which is also the control's height.
    static let thumbHeight: CGFloat = 44
    /// `PressedHandleWidth`: the handle narrows while it is held, rather than growing.
    static let pressedThumbWidth: CGFloat = 2
    /// `ActiveHandleLeadingSpace` / `ActiveHandleTrailingSpace`, both `MeasurementTokens.Space75`.
    static let gap: CGFloat = 6
    /// `TrackInsideCornerSize`.
    static let insideCorner: CGFloat = 2
    /// `StopIndicatorSize`, which `TickSize` shares.
    static let markSize: CGFloat = 4
}

/// The five colours a slider paints with, resolved for the state it is in.
///
/// Material names a role for every part in every state, so disabled is not the whole control at one
/// opacity the way the switch's is: the two tracks fade by different amounts — 38% for the active
/// one and 12% for the inactive — which keeps the filled part readable as the filled part.
struct ExpressiveSliderPalette {
    /// `HandleColor`, and `DisabledHandleColor` at `DisabledHandleOpacity`.
    let handle: Color
    /// `ActiveTrackColor`, and `DisabledActiveTrackColor` at `DisabledActiveTrackOpacity`.
    let activeTrack: Color
    /// `InactiveTrackColor`, and `DisabledInactiveTrackColor` at `DisabledInactiveTrackOpacity`.
    let inactiveTrack: Color
    /// `StopIndicatorColorSelected` — a mark that has the active track behind it.
    let activeMark: Color
    /// `StopIndicatorColor` — a mark on the inactive track, the end dot included.
    let inactiveMark: Color

    init(colors: ExpressiveColors, isEnabled: Bool) {
        if isEnabled {
            handle = colors.primary
            activeTrack = colors.primary
            inactiveTrack = colors.secondaryContainer
            activeMark = colors.onPrimary
            inactiveMark = colors.onSecondaryContainer
        } else {
            handle = colors.onSurface.opacity(0.38)
            activeTrack = colors.onSurface.opacity(0.38)
            inactiveTrack = colors.onSurface.opacity(0.12)
            // The roles are `DisabledActiveStopIndicatorContainerColor` and its inactive twin, whose
            // own opacity tokens are 1. At full strength a mark then outweighs the faded track it
            // sits on, so both take the 38% Compose gives a disabled tick.
            activeMark = colors.inverseOnSurface.opacity(0.38)
            inactiveMark = colors.onSurface.opacity(0.38)
        }
    }
}

/// The track, its stop indicators and its ticks — everything but the handles.
///
/// One `Canvas` rather than a stack of shapes: the runs overlap nothing, so there is no layering to
/// express, and the ticks are a loop whose count the call site does not know.
struct ExpressiveSliderTrackView: View {
    let geometry: ExpressiveSliderGeometry
    let lower: Double?
    let upper: Double
    let palette: ExpressiveSliderPalette

    var body: some View {
        Canvas { context, size in
            // Positions come out of the geometry measured from the track's start, which is half a
            // handle in from the component's edge.
            context.translateBy(x: geometry.thumbWidth / 2, y: 0)
            let centreY = size.height / 2

            for segment in geometry.inactiveSegments(lower: lower, upper: upper) {
                fill(segment, colour: palette.inactiveTrack, centreY: centreY, in: &context)
                if let indicator = segment.stopIndicator {
                    mark(at: indicator, colour: palette.inactiveMark, centreY: centreY, in: &context)
                }
            }

            if let active = geometry.activeSegment(lower: lower, upper: upper) {
                fill(active, colour: palette.activeTrack, centreY: centreY, in: &context)
            }

            for tick in geometry.ticks(lower: lower, upper: upper) {
                mark(
                    at: tick.x,
                    colour: tick.isOverActiveTrack ? palette.activeMark : palette.inactiveMark,
                    centreY: centreY,
                    in: &context
                )
            }
        }
    }

    private func fill(
        _ segment: ExpressiveSliderTrackSegment,
        colour: Color,
        centreY: CGFloat,
        in context: inout GraphicsContext
    ) {
        guard segment.width > 0 else { return }
        context.fill(
            Path(ExpressiveSliderGeometry.path(for: segment, height: geometry.trackHeight, centreY: centreY)),
            with: .color(colour)
        )
    }

    private func mark(
        at x: CGFloat,
        colour: Color,
        centreY: CGFloat,
        in context: inout GraphicsContext
    ) {
        let size = ExpressiveSliderMetrics.markSize
        context.fill(
            Path(ellipseIn: CGRect(x: x - size / 2, y: centreY - size / 2, width: size, height: size)),
            with: .color(colour)
        )
    }
}

/// A handle: a 4pt bar that narrows to 2pt while it is held.
struct ExpressiveSliderHandle: View {
    let isPressed: Bool
    let colour: Color

    var body: some View {
        Capsule()
            .fill(colour)
            .frame(
                width: isPressed ? ExpressiveSliderMetrics.pressedThumbWidth : ExpressiveSliderMetrics.thumbWidth,
                height: ExpressiveSliderMetrics.thumbHeight
            )
            // Named on the change rather than left ambient, so the handle's travel under a finger
            // stays unanimated: a spring on the position would lag the drag.
            .animation(ExpressiveMotion.fastSpatial, value: isPressed)
    }
}

/// Material 3 Expressive's slider.
///
/// ```swift
/// ExpressiveSlider(value: $volume, in: 0...1)
/// ExpressiveSlider(value: $rating, in: 0...5, step: 1)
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
/// rather than drawn into each other.
///
/// ## What is not here
///
/// `VerticalSlider` and `CenteredTrack` — Compose's vertical and centre-origin variants — are not
/// implemented. Neither is the value indicator: Material names its colours and the space it keeps
/// above the handle, but not the size of its container, so there is nothing to build it from that
/// would not be a guess.
public struct ExpressiveSlider: View {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.layoutDirection) private var layoutDirection

    @Binding private var value: Double
    private let bounds: ClosedRange<Double>
    private let step: Double?
    private let onEditingChanged: (Bool) -> Void

    @State private var isDragging = false

    /// A continuous slider.
    ///
    /// - Parameter onEditingChanged: Called with `true` when a drag starts and `false` when it ends,
    ///   which is SwiftUI's spelling of Compose's `onValueChangeFinished`.
    public init(
        value: Binding<Double>,
        in bounds: ClosedRange<Double> = 0...1,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self._value = value
        self.bounds = bounds
        self.step = nil
        self.onEditingChanged = onEditingChanged
    }

    /// A discrete slider, stepping by `step`.
    ///
    /// Compose counts the ticks *between* the ends instead, so its `steps` is this one's
    /// `(upper - lower) / step - 1`. `step` is the familiar spelling here because it is the one
    /// SwiftUI's own `Slider` takes, and it does not have to be re-derived when the bounds change.
    ///
    /// A step that does not divide the range evenly is honoured rather than rounded: the ticks go
    /// where the values actually are, which leaves the last interval short.
    public init(
        value: Binding<Double>,
        in bounds: ClosedRange<Double> = 0...1,
        step: Double,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self._value = value
        self.bounds = bounds
        self.step = step > 0 ? step : nil
        self.onEditingChanged = onEditingChanged
    }

    public var body: some View {
        GeometryReader { proxy in
            content(width: proxy.size.width)
        }
        .frame(height: ExpressiveSliderMetrics.thumbHeight)
        .accessibilityRepresentation {
            if let step {
                Slider(value: $value, in: bounds, step: step)
            } else {
                Slider(value: $value, in: bounds)
            }
        }
    }

    private func content(width: CGFloat) -> some View {
        let geometry = ExpressiveSliderGeometry(
            length: width - ExpressiveSliderMetrics.thumbWidth,
            trackHeight: ExpressiveSliderMetrics.trackHeight,
            thumbWidth: ExpressiveSliderMetrics.thumbWidth,
            gap: ExpressiveSliderMetrics.gap,
            insideCorner: ExpressiveSliderMetrics.insideCorner,
            tickFractions: tickFractions
        )
        let palette = ExpressiveSliderPalette(colors: colors, isEnabled: isEnabled)
        let handleWidth = isDragging
            ? ExpressiveSliderMetrics.pressedThumbWidth
            : ExpressiveSliderMetrics.thumbWidth

        return ZStack(alignment: .leading) {
            ExpressiveSliderTrackView(geometry: geometry, lower: nil, upper: fraction, palette: palette)
            ExpressiveSliderHandle(isPressed: isDragging, colour: palette.handle)
                .offset(
                    x: ExpressiveSliderMetrics.thumbWidth / 2
                        + geometry.x(at: fraction)
                        - handleWidth / 2
                )
        }
        // A right-to-left slider is the same drawing mirrored, and every part of it is symmetrical,
        // so one flip here is the whole of it. The gesture is attached outside, and mirrors the
        // touch itself.
        .scaleEffect(x: layoutDirection == .rightToLeft ? -1 : 1, anchor: .center)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    if !isDragging {
                        isDragging = true
                        onEditingChanged(true)
                    }
                    set(from: drag.location.x, width: width, geometry: geometry)
                }
                .onEnded { drag in
                    set(from: drag.location.x, width: width, geometry: geometry)
                    isDragging = false
                    onEditingChanged(false)
                },
            // `isEnabled:` is iOS 18; `including:` reaches the package's deployment target and means
            // the same thing for a control that should not respond.
            including: isEnabled ? .all : .subviews
        )
    }

    /// A press anywhere on the track takes the handle there, which is what Compose does — the handle
    /// is 4pt wide, so a control that only responded to a touch on the handle itself would be
    /// unusable.
    private func set(from x: CGFloat, width: CGFloat, geometry: ExpressiveSliderGeometry) {
        let mirrored = layoutDirection == .rightToLeft ? width - x : x
        let onTrack = mirrored - ExpressiveSliderMetrics.thumbWidth / 2
        let newValue = value(atFraction: geometry.fraction(atX: onTrack))
        if newValue != value { value = newValue }
    }

    private var fraction: Double {
        ExpressiveSliderScale.fraction(of: value, in: bounds)
    }

    private var tickFractions: [Double] {
        ExpressiveSliderScale.tickFractions(in: bounds, step: step)
    }

    private func value(atFraction fraction: Double) -> Double {
        ExpressiveSliderScale.value(atFraction: fraction, in: bounds, step: step)
    }
}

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
/// stops at its neighbour rather than pushing past it.
public struct ExpressiveRangeSlider: View {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.layoutDirection) private var layoutDirection

    private enum Handle { case lower, upper }

    @Binding private var range: ClosedRange<Double>
    private let bounds: ClosedRange<Double>
    private let step: Double?
    private let onEditingChanged: (Bool) -> Void

    @State private var dragging: Handle?

    public init(
        range: Binding<ClosedRange<Double>>,
        in bounds: ClosedRange<Double> = 0...1,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self._range = range
        self.bounds = bounds
        self.step = nil
        self.onEditingChanged = onEditingChanged
    }

    public init(
        range: Binding<ClosedRange<Double>>,
        in bounds: ClosedRange<Double> = 0...1,
        step: Double,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self._range = range
        self.bounds = bounds
        self.step = step > 0 ? step : nil
        self.onEditingChanged = onEditingChanged
    }

    public var body: some View {
        GeometryReader { proxy in
            content(width: proxy.size.width)
        }
        .frame(height: ExpressiveSliderMetrics.thumbHeight)
        // SwiftUI has no two-handled slider to stand in for this one, so the representation is two
        // ordinary ones. Each is bound through the same clamp the drag uses, which is what stops
        // VoiceOver's adjustment from taking a handle past its neighbour.
        .accessibilityRepresentation {
            HStack {
                accessibilitySlider(for: lowerBinding, label: Text("Minimum"))
                accessibilitySlider(for: upperBinding, label: Text("Maximum"))
            }
        }
    }

    @ViewBuilder
    private func accessibilitySlider(for value: Binding<Double>, label: Text) -> some View {
        if let step {
            Slider(value: value, in: bounds, step: step) { label }
        } else {
            Slider(value: value, in: bounds) { label }
        }
    }

    private func content(width: CGFloat) -> some View {
        let geometry = ExpressiveSliderGeometry(
            length: width - ExpressiveSliderMetrics.thumbWidth,
            trackHeight: ExpressiveSliderMetrics.trackHeight,
            thumbWidth: ExpressiveSliderMetrics.thumbWidth,
            gap: ExpressiveSliderMetrics.gap,
            insideCorner: ExpressiveSliderMetrics.insideCorner,
            tickFractions: tickFractions
        )
        let palette = ExpressiveSliderPalette(colors: colors, isEnabled: isEnabled)

        return ZStack(alignment: .leading) {
            ExpressiveSliderTrackView(
                geometry: geometry,
                lower: lowerFraction,
                upper: upperFraction,
                palette: palette
            )
            handle(.lower, at: lowerFraction, geometry: geometry, palette: palette)
            handle(.upper, at: upperFraction, geometry: geometry, palette: palette)
        }
        .scaleEffect(x: layoutDirection == .rightToLeft ? -1 : 1, anchor: .center)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    let x = onTrack(drag.location.x, width: width)
                    if dragging == nil {
                        dragging = nearestHandle(toX: x, geometry: geometry)
                        onEditingChanged(true)
                    }
                    set(from: x, geometry: geometry)
                }
                .onEnded { drag in
                    set(from: onTrack(drag.location.x, width: width), geometry: geometry)
                    dragging = nil
                    onEditingChanged(false)
                },
            including: isEnabled ? .all : .subviews
        )
    }

    private func handle(
        _ which: Handle,
        at fraction: Double,
        geometry: ExpressiveSliderGeometry,
        palette: ExpressiveSliderPalette
    ) -> some View {
        let isPressed = dragging == which
        let width = isPressed
            ? ExpressiveSliderMetrics.pressedThumbWidth
            : ExpressiveSliderMetrics.thumbWidth
        return ExpressiveSliderHandle(isPressed: isPressed, colour: palette.handle)
            .offset(x: ExpressiveSliderMetrics.thumbWidth / 2 + geometry.x(at: fraction) - width / 2)
    }

    private func onTrack(_ x: CGFloat, width: CGFloat) -> CGFloat {
        let mirrored = layoutDirection == .rightToLeft ? width - x : x
        return mirrored - ExpressiveSliderMetrics.thumbWidth / 2
    }

    /// Nearest wins; a tie goes to the handle that has somewhere to go, so a selection collapsed
    /// onto one point can still be opened in either direction.
    private func nearestHandle(toX x: CGFloat, geometry: ExpressiveSliderGeometry) -> Handle {
        let toLower = abs(x - geometry.x(at: lowerFraction))
        let toUpper = abs(x - geometry.x(at: upperFraction))
        if toLower == toUpper {
            return x < geometry.x(at: lowerFraction) ? .lower : .upper
        }
        return toLower < toUpper ? .lower : .upper
    }

    private func set(from x: CGFloat, geometry: ExpressiveSliderGeometry) {
        let newValue = ExpressiveSliderScale.value(
            atFraction: geometry.fraction(atX: x),
            in: bounds,
            step: step
        )
        switch dragging {
        case .lower: setLower(newValue)
        case .upper: setUpper(newValue)
        case nil: break
        }
    }

    private func setLower(_ newValue: Double) {
        let clamped = Swift.min(newValue, range.upperBound)
        guard clamped != range.lowerBound else { return }
        range = clamped...range.upperBound
    }

    private func setUpper(_ newValue: Double) {
        let clamped = Swift.max(newValue, range.lowerBound)
        guard clamped != range.upperBound else { return }
        range = range.lowerBound...clamped
    }

    private var lowerBinding: Binding<Double> {
        Binding(get: { range.lowerBound }, set: { setLower($0) })
    }

    private var upperBinding: Binding<Double> {
        Binding(get: { range.upperBound }, set: { setUpper($0) })
    }

    private var lowerFraction: Double {
        ExpressiveSliderScale.fraction(of: range.lowerBound, in: bounds)
    }

    private var upperFraction: Double {
        ExpressiveSliderScale.fraction(of: range.upperBound, in: bounds)
    }

    private var tickFractions: [Double] {
        ExpressiveSliderScale.tickFractions(in: bounds, step: step)
    }
}

/// Values to fractions and back, and where the ticks are.
///
/// Shared by both sliders, and free functions rather than methods so the arithmetic can be tested
/// without a view.
enum ExpressiveSliderScale {
    static func fraction(of value: Double, in bounds: ClosedRange<Double>) -> Double {
        let span = bounds.upperBound - bounds.lowerBound
        guard span > 0 else { return 0 }
        return Swift.min(Swift.max((value - bounds.lowerBound) / span, 0), 1)
    }

    static func value(atFraction fraction: Double, in bounds: ClosedRange<Double>, step: Double?) -> Double {
        let span = bounds.upperBound - bounds.lowerBound
        let raw = bounds.lowerBound + Swift.min(Swift.max(fraction, 0), 1) * span
        guard let step, step > 0 else { return raw }
        let snapped = bounds.lowerBound + ((raw - bounds.lowerBound) / step).rounded() * step
        return Swift.min(Swift.max(snapped, bounds.lowerBound), bounds.upperBound)
    }

    /// Past this many intervals the ticks stop being drawn. They would be a solid line of dots
    /// well before it, and the count is the caller's arithmetic rather than a fixed number, so this
    /// is the ceiling that keeps a step of `1e-9` from asking for a billion of them. The value is
    /// still snapped — only the marks go.
    static let tickLimit = 1000

    /// Every value the slider can be set to, as a fraction, both ends included.
    ///
    /// The ends are in the list because the drawing needs to know which ticks they are in order to
    /// leave them out: the far one is already drawn as the stop indicator.
    static func tickFractions(in bounds: ClosedRange<Double>, step: Double?) -> [Double] {
        guard let step, step > 0 else { return [] }
        let span = bounds.upperBound - bounds.lowerBound
        guard span > 0 else { return [] }

        // Counted rather than accumulated: adding the step repeatedly drifts, and a tick a fraction
        // of a point off the value it stands for is a tick the handle does not land on.
        let intervals = Int((span / step).rounded(.up))
        guard intervals > 0, intervals <= tickLimit else { return [] }

        // A step that divides the range unevenly leaves the last interval short rather than
        // overshooting the end, so the final tick is the upper bound itself.
        var fractions = (0..<intervals).map { Swift.min(Double($0) * step / span, 1) }
        fractions.append(1)
        return fractions
    }
}
