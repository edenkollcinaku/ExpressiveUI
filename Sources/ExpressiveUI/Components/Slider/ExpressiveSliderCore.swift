import SwiftUI

/// The whole of a slider except its public face: the one control behind ``ExpressiveSlider``,
/// ``ExpressiveVerticalSlider`` and ``ExpressiveRangeSlider``.
///
/// They are the same control with a handle added or a side turned up, and a number or a rule that
/// drifted between them would show up as two sliders on one screen that do not match.
struct ExpressiveSliderCore: View {
    @Environment(\.expressiveColors) private var theme
    @Environment(\.expressiveFocusIndication) private var focusIndication
    @Environment(\.expressiveMinimumInteractiveSize) private var minimum
    @Environment(\.expressiveSliderSlots) private var slots
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.layoutDirection) private var layoutDirection

    var axis = Axis.horizontal
    /// A vertical slider whose lower bound is at the bottom.
    var fillsUpwards = false
    var origin = ExpressiveSliderOrigin.start
    let bounds: ClosedRange<Double>
    let step: Double?
    let size: ExpressiveSliderSize
    let colors: ExpressiveSliderColors
    /// Nil on a slider with one handle.
    var lower: Binding<Double>?
    let upper: Binding<Double>
    /// What VoiceOver calls each handle. A slider with one handle is named by its caller.
    var lowerLabel: LocalizedStringKey?
    var upperLabel: LocalizedStringKey?
    let onEditingChanged: (Bool) -> Void
    /// Which handle is held, for whoever asks to know it. Nil when none is.
    var onHeldHandleChange: ((ExpressiveSliderHandle?) -> Void)?

    @State private var held: ExpressiveSliderHandle?
    @State private var touch: ExpressiveSliderTouch?
    @State private var hovered: ExpressiveSliderHandle?
    /// A key is down, and the edit it began has not been reported finished.
    @State private var isKeyDown = false
    /// For a label that stays. See ``ExpressiveSliderWindowReader``.
    @State private var windowWidth: CGFloat?
    /// `ImageRenderer` puts a warning sign where a platform view is, and what follows a finger or reads
    /// the window is one. A picture has neither, and is taken before the main queue comes round again.
    @State private var isOnScreen = false
    @FocusState private var focused: ExpressiveSliderHandle?

    private var isRange: Bool { lower != nil }

    private var handles: [ExpressiveSliderHandle] { isRange ? [.lower, .upper] : [.upper] }

    private var isReversed: Bool {
        axis == .horizontal ? layoutDirection == .rightToLeft : fillsUpwards
    }

    /// Read afresh each time rather than kept, because a drag can move twice before SwiftUI has
    /// drawn once.
    private var values: ExpressiveSliderValues {
        ExpressiveSliderValues(
            lower: lower?.wrappedValue, upper: upper.wrappedValue, in: bounds, step: step
        )
    }

    private var breadth: CGFloat {
        Swift.max(size.handleLength, size.trackHeight, minimum)
    }

    var body: some View {
        GeometryReader { proxy in
            content(
                ExpressiveSliderAxis(axis: axis, isReversed: isReversed, size: proxy.size),
                // Only for the label that needs it: this is news with every frame of a scroll.
                room: slots.keepsValueLabel ? room(at: proxy.frame(in: .global).minX) : nil
            )
        }
        .frame(
            minWidth: axis == .horizontal ? minimum : breadth,
            maxWidth: axis == .horizontal ? nil : breadth,
            minHeight: axis == .horizontal ? breadth : minimum,
            maxHeight: axis == .horizontal ? breadth : nil
        )
        // A drag turns animations off in here, and the page may start one of its own as the drag begins.
        .expressiveMovesAsOne()
        .onAppear { DispatchQueue.main.async { isOnScreen = true } }
        .onChange(of: focused) { [focused] _ in
            // The key that was down goes up somewhere else.
            if focused != nil { endKey() }
        }
        .onChange(of: isEnabled) { isEnabled in
            if !isEnabled { hovered = nil }
        }
        // The whole control rather than something in it, so that the caller's label is the slider's.
        .modifier(ExpressiveSliderElement(isElement: !isRange) { representation(of: .upper) })
    }

    /// How far the window reaches on either side, from a slider that starts at `x` in it.
    private func room(at x: CGFloat) -> ClosedRange<CGFloat>? {
        windowWidth.map { -x...Swift.max($0, 0) - x }
    }

    private func content(_ axis: ExpressiveSliderAxis, room: ClosedRange<CGFloat>?) -> some View {
        let geometry = geometry(along: axis)
        let values = values
        let isDragging = touch?.isDragging == true
        return ZStack {
            ExpressiveSliderDrawing(
                geometry: geometry,
                axis: axis,
                size: size,
                palette: ExpressiveSliderPalette(theme: theme, overrides: colors, isEnabled: isEnabled),
                slots: slots,
                values: values,
                layoutDirection: layoutDirection,
                active: isEnabled ? Set([touch?.handle, focused].compactMap { $0 }) : [],
                focused: focused,
                lower: values.lower.map { ExpressiveSliderScale.fraction(of: $0, in: bounds) },
                upper: ExpressiveSliderScale.fraction(of: values.upper, in: bounds)
            )

            ForEach(handles, id: \.self) { target($0, geometry: geometry, axis: axis) }

            if isOnScreen {
                ExpressiveSliderTouchSurface(
                    slop: ExpressiveSliderSlop(axis: axis.axis, isRange: isRange),
                    isEnabled: isEnabled,
                    onTouch: { follow($0, along: axis) },
                    onHover: { point in
                        let handle = point.flatMap { self.handle(under: $0, along: axis) }
                        if handle != hovered { hovered = handle }
                    }
                )
                .expressiveSliderPointer(isOverHandle: hovered != nil)
                .accessibilityHidden(true)
            }

            if slots.keepsValueLabel, let label = slots.valueLabel {
                if isOnScreen { ExpressiveSliderWindowReader { if windowWidth != $0 { windowWidth = $0 } } }
                ForEach(handles, id: \.self) { handle in
                    keptLabel(label(values[handle]), over: box(of: handle, geometry: geometry, axis: axis), in: room)
                }
            }
        }
        // A caller's animated binding is for a tap or a key. A drag is where the finger is.
        .transaction { if isDragging { $0.animation = nil } }
        // Everything in here is placed by coordinates that have been mirrored already.
        .environment(\.layoutDirection, .leftToRight)
        .background {
            ForEach(handles, id: \.self) { passingLabel($0, geometry: geometry, axis: axis) }
        }
    }

    // MARK: - Where things are

    private func geometry(along axis: ExpressiveSliderAxis) -> ExpressiveSliderGeometry {
        var geometry = ExpressiveSliderGeometry(
            length: axis.length - size.handleThickness,
            cornerSize: size.cornerSize,
            thumbWidth: size.handleThickness,
            gap: size.gap,
            insideCorner: size.insideCorner,
            tickFractions: ExpressiveSliderScale.tickFractions(in: bounds, step: step),
            isCentred: origin == .center,
            isMirrored: axis.axis == .horizontal && axis.isReversed && !isRange,
            // Compose shrinks the corners of every track but the two it draws by default: a
            // horizontal slider's with no corner size of its own, and any range slider's.
            shrinksCorners: !isRange && (axis.axis == .vertical || origin == .center || size.trackCorner != nil),
            hasStopIndicators: size.stopIndicatorSize > 0 && !slots.hasIcons
        )
        if focusIndication == .insetRing, isEnabled {
            geometry.lowerRing = focused == .lower ? ExpressiveSliderDrawing.ringPadding : 0
            geometry.upperRing = focused == .upper ? ExpressiveSliderDrawing.ringPadding : 0
        }
        return geometry
    }

    /// The handle's box, in the control's own coordinates.
    private func box(
        of handle: ExpressiveSliderHandle,
        geometry: ExpressiveSliderGeometry,
        axis: ExpressiveSliderAxis
    ) -> CGRect {
        let fraction = ExpressiveSliderScale.fraction(of: values[handle], in: bounds)
        return axis.box(
            at: size.handleThickness / 2 + geometry.x(at: fraction),
            along: size.handleThickness,
            across: size.handleLength
        )
    }

    private func handle(under point: CGPoint, along axis: ExpressiveSliderAxis) -> ExpressiveSliderHandle? {
        let geometry = geometry(along: axis)
        // The last of them is on top.
        return handles.last { box(of: $0, geometry: geometry, axis: axis).contains(point) }
    }

    // MARK: - Touch

    private func follow(_ event: ExpressiveSliderTouchEvent, along axis: ExpressiveSliderAxis) {
        // Where the handles are as far as a touch is concerned: the plain fraction of the track, even
        // on a stepped slider, whose drawing is inset.
        let geometry = geometry(along: axis)
        let start = geometry.thumbWidth / 2
        func x(_ handle: ExpressiveSliderHandle) -> CGFloat {
            start + geometry.length * ExpressiveSliderScale.fraction(of: values[handle], in: bounds)
        }
        func move(_ handle: ExpressiveSliderHandle, to distance: CGFloat) {
            let value = ExpressiveSliderScale.value(atFraction: geometry.fraction(atX: distance - start), in: bounds, step: step)
            set(handle, to: values.value(of: handle, at: value))
        }

        switch event {
        case let .pressed(point):
            let handle = isRange
                ? ExpressiveSliderTouch.handle(at: axis.distance(to: point), lowerX: x(.lower), upperX: x(.upper))
                : .upper
            touch = ExpressiveSliderTouch(handle: handle)
            hold(handle)

        case let .dragBegan(from, to, slop):
            var touch = touch ?? ExpressiveSliderTouch(handle: .upper)
            let from = axis.distance(to: from)
            let to = axis.distance(to: to)
            if isRange {
                touch.handle = ExpressiveSliderTouch.handle(
                    touch.handle, draggedFrom: from, to: to, lowerX: x(.lower), upperX: x(.upper), slop: slop
                )
            } else {
                touch.lag = to < from ? -slop : slop
            }
            touch.isDragging = true
            self.touch = touch
            hold(touch.handle)
            onEditingChanged(true)
            move(touch.handle, to: to - touch.lag)

        case let .dragged(point):
            guard let touch, touch.isDragging else { return }
            move(touch.handle, to: axis.distance(to: point) - touch.lag)

        case let .tapped(point):
            guard let touch else { return }
            onEditingChanged(true)
            move(touch.handle, to: axis.distance(to: point))
            onEditingChanged(false)

        case .ended:
            let wasDragging = touch?.isDragging == true
            touch = nil
            if wasDragging { onEditingChanged(false) }
            hold(nil)
        }
    }

    /// Two handles in one place are told apart by the drag, so a touch can change which one it holds.
    private func hold(_ handle: ExpressiveSliderHandle?) {
        guard handle != held else { return }
        held = handle
        onHeldHandleChange?(handle)
    }

    private func set(_ handle: ExpressiveSliderHandle, to value: Double) {
        guard value != values[handle] else { return }
        switch handle {
        case .lower: lower?.wrappedValue = value
        case .upper: upper.wrappedValue = value
        }
    }

    // MARK: - Keyboard and assistive technology

    /// What the keyboard focuses: the control, or on a range slider each handle, which VoiceOver finds
    /// one by one as well. A handle is as wide as `IncreaseHorizontalSemanticsBounds` makes it.
    @ViewBuilder private func target(
        _ handle: ExpressiveSliderHandle,
        geometry: ExpressiveSliderGeometry,
        axis: ExpressiveSliderAxis
    ) -> some View {
        let box = isRange
            ? box(of: handle, geometry: geometry, axis: axis).insetBy(dx: -10, dy: 0)
            : CGRect(origin: .zero, size: axis.size)
        Color.clear
            .frame(width: box.width, height: isRange ? axis.size.height : box.height)
            .modifier(ExpressiveSliderKeys(axis: self.axis, isReversed: isReversed) { move, isDown in
                press(move, on: handle, isDown: isDown)
            })
            .focused($focused, equals: handle)
            // Tab goes the way the page is read, and asks this view which way that is. Where the slider
            // itself is mirrored by coordinates, the handles would come in the wrong order.
            .environment(\.layoutDirection, layoutDirection)
            .modifier(ExpressiveSliderElement(isElement: isRange) { representation(of: handle) })
            // The start first, whichever side it is on and when the two are in one place.
            .accessibilitySortPriority(handle == .lower ? 1 : 0)
            .position(x: box.midX, y: axis.size.height / 2)
    }

    private func press(_ move: ExpressiveSliderMove, on handle: ExpressiveSliderHandle, isDown: Bool) {
        guard isDown else { return endKey() }
        if !isKeyDown {
            isKeyDown = true
            hold(handle)
            onEditingChanged(true)
        }
        set(handle, to: values.value(of: handle, after: move))
    }

    private func endKey() {
        guard isKeyDown else { return }
        isKeyDown = false
        onEditingChanged(false)
        hold(nil)
    }

    private func representation(of handle: ExpressiveSliderHandle) -> some View {
        let label = handle == .lower ? lowerLabel : upperLabel
        return Slider(
            value: Binding(
                get: { values[handle] },
                set: { adjust(handle, to: values.value(of: handle, at: $0)) }
            ),
            in: values.limits(of: handle)
        ) {
            if let label { Text(label) }
        }
        .accessibilityValue(slots.valueLabel?(values[handle]) ?? Self.spoken(values[handle]))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: adjust(handle, to: values.value(of: handle, adjustedForward: true))
            case .decrement: adjust(handle, to: values.value(of: handle, adjustedForward: false))
            @unknown default: break
            }
        }
    }

    /// To two places. `formatForSemantics`.
    private static func spoken(_ value: Double) -> Text {
        Text(value, format: .number.precision(.fractionLength(0...2)))
    }

    /// An adjustment is an edit from beginning to end, and one that changes nothing is not an edit.
    private func adjust(_ handle: ExpressiveSliderHandle, to value: Double) {
        guard value != values[handle] else { return }
        hold(handle)
        onEditingChanged(true)
        set(handle, to: value)
        onEditingChanged(false)
        hold(nil)
    }

    // MARK: - The value label

    private func keptLabel(_ text: Text, over box: CGRect, in room: ClosedRange<CGFloat>?) -> some View {
        Color.clear
            .overlay(alignment: .topLeading) {
                ExpressiveSliderValueLabel(text: text)
                    .environment(\.layoutDirection, layoutDirection)
                    // Against these guides rather than with `position`, which cannot ask the label how
                    // big it is.
                    .alignmentGuide(.leading) { -ExpressiveSliderValueLabel.x(of: $0.width, over: box, in: room) }
                    .alignmentGuide(.top) { $0.height + ExpressiveSliderValueLabel.spacing - box.minY }
            }
            .allowsHitTesting(false)
    }

    /// `Label` shows a tooltip while its thumb is held, dragged or hovered over, and it is there or
    /// not there: nothing fades.
    @ViewBuilder private func passingLabel(
        _ handle: ExpressiveSliderHandle,
        geometry: ExpressiveSliderGeometry,
        axis: ExpressiveSliderAxis
    ) -> some View {
        if isOnScreen, let label = slots.valueLabel, !slots.keepsValueLabel {
            let box = box(of: handle, geometry: geometry, axis: axis)
            Color.clear
                .expressivePopup(
                    isPresented: .constant(isEnabled && (touch?.handle == handle || hovered == handle)),
                    style: .passthrough(isInteractive: false),
                    exitDuration: 0,
                    placement: { popup in
                        ExpressivePopupPlacement(origin: ExpressiveSliderValueLabel.origin(
                            for: popup.popup,
                            over: box.offsetBy(dx: popup.anchor.minX, dy: popup.anchor.minY),
                            in: popup.window,
                            top: popup.safeArea.minY
                        ))
                    }
                ) {
                    ExpressiveSliderValueLabel(text: label(values[handle]))
                }
        }
    }
}

/// Stands a view in for this one, as far as assistive technology is concerned.
private struct ExpressiveSliderElement<Representation: View>: ViewModifier {
    let isElement: Bool
    @ViewBuilder let representation: () -> Representation

    @ViewBuilder func body(content: Content) -> some View {
        if isElement { content.accessibilityRepresentation(representation: representation) } else { content }
    }
}

// MARK: - Keys

/// Makes a slider, or one handle of it, something the keyboard can reach and move.
///
/// Arrows along the slider move a step, Page Up and Page Down ten, Home and End to either end.
/// SwiftUI only lets a view like this one take the focus from iOS 17. Before that it is reached with
/// Full Keyboard Access, as an adjustable element.
private struct ExpressiveSliderKeys: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled

    let axis: Axis
    let isReversed: Bool
    let perform: (_ move: ExpressiveSliderMove, _ isDown: Bool) -> Void

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 17.0, macOS 14.0, *) {
            content
                .focusable(isEnabled, interactions: .activate)
                .focusEffectDisabled()
                .onKeyPress(phases: .all) { press in
                    guard let move = ExpressiveSliderMove(press.key, axis: axis, isReversed: isReversed) else {
                        return .ignored
                    }
                    let isDown = press.phase != .up
                    later { perform(move, isDown) }
                    return .handled
                }
        } else {
            #if os(macOS)
            content
                .focusable(isEnabled)
                .onMoveCommand { direction in
                    guard let move = ExpressiveSliderMove(direction, axis: axis, isReversed: isReversed) else { return }
                    later {
                        perform(move, true)
                        perform(move, false)
                    }
                }
            #else
            content
            #endif
        }
    }

    /// While SwiftUI is handing out a key a `Binding` reads as it was last drawn, not as it was last
    /// written, so two quick presses would both start from the same value and one would be lost.
    private func later(_ move: @escaping @MainActor () -> Void) {
        DispatchQueue.main.async(execute: move)
    }
}

extension ExpressiveSliderMove {
    /// Along a horizontal slider an arrow goes the way it points and Page Up is always more. Along a
    /// vertical one Page Up goes up, like the arrow. `slideOnKeyEvents`.
    init?(_ key: KeyEquivalent, axis: Axis, isReversed: Bool) {
        // By character, because keys only compare from iOS 17.
        func matches(_ other: KeyEquivalent) -> Bool { key.character == other.character }
        let isHorizontal = axis == .horizontal

        if matches(.home) {
            self = .toStart
        } else if matches(.end) {
            self = .toEnd
        } else if matches(isHorizontal ? .rightArrow : .downArrow) {
            self = .step(forward: !isReversed)
        } else if matches(isHorizontal ? .leftArrow : .upArrow) {
            self = .step(forward: isReversed)
        } else if matches(.pageDown) {
            self = .page(forward: isHorizontal ? false : !isReversed)
        } else if matches(.pageUp) {
            self = .page(forward: isHorizontal ? true : isReversed)
        } else {
            return nil
        }
    }

    #if os(macOS)
    init?(_ direction: MoveCommandDirection, axis: Axis, isReversed: Bool) {
        let key: KeyEquivalent
        switch direction {
        case .left: key = .leftArrow
        case .right: key = .rightArrow
        case .up: key = .upArrow
        case .down: key = .downArrow
        @unknown default: return nil
        }
        self.init(key, axis: axis, isReversed: isReversed)
    }
    #endif
}

// MARK: - Pointer

private extension View {
    /// `pointerHoverIcon(PointerIcon.Hand)`. An iPad's pointer has no hand to turn into.
    @ViewBuilder func expressiveSliderPointer(isOverHandle: Bool) -> some View {
        #if os(macOS)
        modifier(ExpressiveSliderPointer(isOverHandle: isOverHandle))
        #else
        self
        #endif
    }
}

#if os(macOS)
import AppKit

private struct ExpressiveSliderPointer: ViewModifier {
    let isOverHandle: Bool

    @State private var isPushed = false

    func body(content: Content) -> some View {
        content
            .onChange(of: isOverHandle) { isOver in isOver ? push() : pop() }
            .onDisappear(perform: pop)
    }

    private func push() {
        guard !isPushed else { return }
        isPushed = true
        NSCursor.pointingHand.push()
    }

    private func pop() {
        guard isPushed else { return }
        isPushed = false
        NSCursor.pop()
    }
}
#endif
