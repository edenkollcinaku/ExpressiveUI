import SwiftUI

// Ported from Compose Material3's `TimePicker.kt`: `ClockFace`, `ClockDialNode`, `ClockText`,
// `drawSelector` and the gestures of `AnalogTimePickerState`.

/// Turns the hand and sets the time as a finger says. `AnalogTimePickerState`.
@MainActor
final class TimePickerClockModel: ObservableObject {
    /// `delay(100)` in `onTap`: the hand rests on the hour before the minutes come.
    private static let rest: TimeInterval = 0.1

    @Published private(set) var hand: TimePickerHand
    @Published private(set) var isTurning = false

    let state: ExpressiveTimePickerState
    /// The value the hand was last put at, to tell a change that came from somewhere else.
    private var shown: Int
    private var arrival: Task<Void, Never>?
    private var isDragging = false

    /// `MotionSchemeKeyTokens.DefaultSpatial`, or nil for a hand that is where it should be at once.
    var spring: ExpressiveSpring? = ExpressiveMotionScheme.expressive.defaultSpatialSpring
    /// Whether choosing an hour goes on to the minutes. Not for someone who is not looking at the dial,
    /// or is going round it with the keyboard.
    var switchesToMinute = true

    init(state: ExpressiveTimePickerState) {
        self.state = state
        shown = state.value(of: state.selection)
        hand = TimePickerHand(at: Self.angle(in: state))
    }

    deinit { arrival?.cancel() }

    private static func angle(in state: ExpressiveTimePickerState) -> Double {
        TimePickerDial.angle(of: state.value(of: state.selection), state.selection)
    }

    /// The ring the hand reaches to.
    var ring: TimePickerDial.Ring {
        state.is24Hour && state.selection == .hour && state.isPM ? .inner : .outer
    }

    // MARK: The finger

    func tap(at point: CGPoint, on dial: TimePickerDial, date: Date = Date()) {
        guard !hand.isBusy(at: date) else { return }
        let angle = TimePickerDial.tapAngle(dial.angle(of: point), state.selection)
        set(angle, ring: dial.ring(at: point))
        turn(to: angle, at: date, switches: switchesToMinute)
    }

    /// The hand is straight under the finger, between two hours if that is where it is, and the time is
    /// the nearest there is.
    func drag(to point: CGPoint, on dial: TimePickerDial, date: Date = Date()) {
        guard !hand.isBusy(at: date) else { return }
        isDragging = true
        let angle = dial.angle(of: point)
        set(angle, ring: dial.ring(at: point))
        stop()
        hand.move(to: angle)
    }

    func endDrag(switches: Bool = true, date: Date = Date()) {
        guard isDragging else { return }
        isDragging = false
        if switches, switchesToMinute, state.selection == .hour {
            state.selection = .minute
            // `selectionChanged` turns it on to there.
        } else {
            turn(to: Self.angle(in: state), at: date, isProtected: true)
        }
    }

    /// A number chosen without a finger on the dial, by VoiceOver or the keyboard: the hand is there at
    /// once.
    func choose(_ number: TimePickerDial.Number, switches: Bool) {
        set(number.angle, ring: number.ring)
        hand.move(to: number.angle)
        wait(for: 0, thenSwitches: switches && switchesToMinute)
    }

    private func set(_ angle: Double, ring: TimePickerDial.Ring) {
        var value = TimePickerDial.value(at: angle, state.selection)
        if state.selection == .hour {
            value = TimePickerDial.hour(value, ring: ring, is24Hour: state.is24Hour, isPM: state.isPM)
        }
        shown = value
        // Only what is new: each is a change that the views and the caller hear of.
        switch state.selection {
        case .hour: if state.hourInput != value { state.hour = value }
        case .minute: if state.minuteInput != value { state.minute = value }
        }
    }

    // MARK: Everyone else

    /// The other half of the time is being chosen. `animateToCurrent`.
    func selectionChanged(date: Date = Date()) {
        shown = state.value(of: state.selection)
        let angle = Self.angle(in: state)
        // It may be there, or on its way there already.
        guard !hand.isHeaded(for: angle) else { return }
        turn(to: angle, at: date, isProtected: true)
    }

    /// The time has been changed, perhaps by the caller. Compose leaves its hand behind there.
    func timeChanged() {
        let value = state.value(of: state.selection)
        guard value != shown else { return }
        shown = value
        let angle = Self.angle(in: state)
        // From AM to PM the hand stays.
        guard !hand.isHeaded(for: angle) else { return }
        stop()
        hand.move(to: angle)
    }

    // MARK: Turning

    private func turn(to angle: Double, at date: Date, isProtected: Bool = false, switches: Bool = false) {
        if let spring {
            hand.turn(to: angle, at: date, spring: spring, isProtected: isProtected)
        } else {
            hand.move(to: angle)
        }
        wait(for: hand.duration, thenSwitches: switches)
    }

    /// Waits for the hand to arrive, and then for the minutes to be due.
    private func wait(for duration: TimeInterval, thenSwitches switches: Bool) {
        stop()
        isTurning = duration > 0
        arrival = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.rest()
            guard switches else { return }
            try? await Task.sleep(nanoseconds: UInt64(Self.rest * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.state.selection = .minute
        }
    }

    /// A timeline that is paused goes by the last moment it drew, which is a little before the end.
    private func rest() {
        hand.move(to: hand.target)
        isTurning = false
    }

    private func stop() {
        arrival?.cancel()
        arrival = nil
        isTurning = false
    }
}

// MARK: - The face

/// The face of the clock with its numbers and its hand, for the half of the time that is being chosen.
struct TimePickerClockFace: View {
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn
    @Environment(\.accessibilitySwitchControlEnabled) private var isSwitchControlOn

    @StateObject private var model: TimePickerClockModel
    @ObservedObject private var state: ExpressiveTimePickerState
    private let palette: TimePickerPalette
    private let strings: ExpressiveTimePickerStrings
    private let focus: FocusState<TimePickerFocus?>.Binding
    private let takesFocus: Bool

    init(
        state: ExpressiveTimePickerState, palette: TimePickerPalette, strings: ExpressiveTimePickerStrings,
        focus: FocusState<TimePickerFocus?>.Binding, takesFocus: Bool
    ) {
        self.state = state
        self.palette = palette
        self.strings = strings
        self.focus = focus
        self.takesFocus = takesFocus
        _model = StateObject(wrappedValue: TimePickerClockModel(state: state))
    }

    var body: some View {
        GeometryReader { proxy in
            let dial = TimePickerDial(diameter: min(proxy.size.width, proxy.size.height))
            ZStack {
                Circle().fill(palette.clockDial)

                TimelineView(.animation(minimumInterval: nil, paused: !model.isTurning)) { timeline in
                    TimePickerHandLayers(
                        dial: dial, angle: model.hand.angle(at: timeline.date), ring: model.ring, palette: palette,
                        numbers: numbers(on: dial, color: palette.clockDialContent),
                        selectedNumbers: numbers(on: dial, color: palette.clockDialSelectedContent)
                    )
                }

                TimePickerDialFocus(
                    dial: dial, state: state, color: palette.clockDialContent, focus: focus, isFocusable: takesFocus,
                    choose: { model.choose($0, switches: false) }
                )

                // Over all that is drawn, and draws nothing itself.
                TimePickerDialTouch(isEnabled: isEnabled) { event in
                    switch event {
                    case let .tapped(point): model.tap(at: point, on: dial)
                    case let .dragged(point): model.drag(to: point, on: dial)
                    case .ended: model.endDrag()
                    case .cancelled: model.endDrag(switches: false)
                    }
                }
                .accessibilityHidden(true)

                TimePickerDialElements(dial: dial, state: state, strings: strings, isEnabled: isEnabled) {
                    model.choose($0, switches: true)
                }
            }
            .frame(width: dial.diameter, height: dial.diameter)
        }
        // A clock goes round the same way everywhere.
        .environment(\.layoutDirection, .leftToRight)
        .onAppear(perform: follow)
        .onChange(of: motion) { _ in follow() }
        .onChange(of: reduceMotion) { _ in follow() }
        .onChange(of: isVoiceOverOn) { _ in follow() }
        .onChange(of: isSwitchControlOn) { _ in follow() }
        .onChange(of: state.selection) { _ in model.selectionChanged() }
        .onChange(of: state.hour) { _ in model.timeChanged() }
        .onChange(of: state.minute) { _ in model.timeChanged() }
    }

    private func follow() {
        model.spring = reduceMotion ? nil : motion.defaultSpatialSpring
        model.switchesToMinute = !isVoiceOverOn && !isSwitchControlOn
    }

    /// The hours and the minutes, one of them faded out. `Crossfade`.
    private func numbers(on dial: TimePickerDial, color: Color) -> TimePickerFaces {
        TimePickerFaces(dial: dial, selection: state.selection, is24Hour: state.is24Hour, color: color)
    }
}

/// The numbers, the hand over them, and what is under the end of it in another colour.
///
/// Compose cuts the end of the hand out of the numbers and fills in behind what is left. Drawing them
/// twice and clipping each comes to the same thing.
private struct TimePickerHandLayers: View {
    let dial: TimePickerDial
    let angle: Double
    let ring: TimePickerDial.Ring
    let palette: TimePickerPalette
    let numbers: TimePickerFaces
    let selectedNumbers: TimePickerFaces

    var body: some View {
        let end = dial.point(at: angle, on: ring)
        let handle = TimePickerDial.handleDiameter * dial.scale
        let circle = CGRect(x: end.x - handle / 2, y: end.y - handle / 2, width: handle, height: handle)

        ZStack {
            numbers.clipShape(Except(circle: circle), style: FillStyle(eoFill: true))

            ZStack {
                Path { path in
                    path.move(to: dial.center)
                    path.addLine(to: CGPoint(
                        x: end.x - handle / 2 * CGFloat(cos(angle)), y: end.y - handle / 2 * CGFloat(sin(angle))
                    ))
                }
                .stroke(palette.selector, lineWidth: TimePickerDial.trackWidth)
                Path { path in
                    let radius = TimePickerDial.centerDiameter / 2
                    path.addEllipse(in: CGRect(origin: dial.center, size: .zero).insetBy(dx: -radius, dy: -radius))
                    path.addEllipse(in: circle)
                }
                .fill(palette.selector)
            }
            .compositingGroup()
            .opacity(palette.selectorOpacity)

            selectedNumbers.clipShape(Path(ellipseIn: circle))
        }
    }

    private struct Except: Shape {
        let circle: CGRect

        func path(in rect: CGRect) -> Path {
            var path = Path(rect)
            path.addEllipse(in: circle)
            return path
        }
    }
}

/// Both faces of the clock, in one colour.
struct TimePickerFaces: View, Equatable {
    @Environment(\.expressiveMotion) private var motion

    let dial: TimePickerDial
    let selection: ExpressiveTimePickerSelection
    let is24Hour: Bool
    let color: Color

    nonisolated static func == (one: TimePickerFaces, other: TimePickerFaces) -> Bool {
        one.dial == other.dial && one.selection == other.selection && one.is24Hour == other.is24Hour
            && one.color == other.color
    }

    var body: some View {
        ZStack {
            face(.hour)
            face(.minute)
        }
        .foregroundStyle(color)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private func face(_ field: ExpressiveTimePickerSelection) -> some View {
        ZStack {
            ForEach(TimePickerDial.numbers(field, is24Hour: is24Hour)) { number in
                Text(number.value, format: .number.grouping(.never))
                    .expressiveTextStyle(\.bodyLarge)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(width: TimePickerDial.handleDiameter, height: TimePickerDial.handleDiameter)
                    .position(dial.point(at: number.angle, on: number.ring))
            }
        }
        .opacity(field == selection ? 1 : 0)
        .animation(motion.defaultEffects, value: selection)
    }
}

// MARK: - Without a finger

/// What VoiceOver finds on the dial: a button for each number.
private struct TimePickerDialElements: View {
    let dial: TimePickerDial
    @ObservedObject var state: ExpressiveTimePickerState
    let strings: ExpressiveTimePickerStrings
    let isEnabled: Bool
    let choose: (TimePickerDial.Number) -> Void

    var body: some View {
        let numbers = TimePickerDial.numbers(state.selection, is24Hour: state.is24Hour)
        let selected = TimePickerDial.selected(
            state.selection, hour: state.hour, minute: state.minute, is24Hour: state.is24Hour
        )
        ZStack {
            ForEach(numbers) { number in
                Color.clear
                    .frame(width: TimePickerDial.handleDiameter, height: TimePickerDial.handleDiameter)
                    .accessibilityElement()
                    .accessibilityLabel(Text(strings.value(number.value, of: state.selection, is24Hour: state.is24Hour)))
                    .accessibilityInputLabels([Text(number.value, format: .number.grouping(.never))])
                    .accessibilityAddTraits(number.value == selected ? [.isButton, .isSelected] : .isButton)
                    .accessibilityAction { if isEnabled { choose(number) } }
                    // Clockwise from the top, and then round the inner ring.
                    .accessibilitySortPriority(Double(-number.id))
                    .position(dial.point(at: number.angle, on: number.ring))
            }
        }
        .accessibilityElement(children: .contain)
        .allowsHitTesting(false)
    }
}

/// What in a time picker has the keyboard.
enum TimePickerFocus: Hashable {
    case box(ExpressiveTimePickerSelection)
    case period
    case dial
}

/// The numbers under the keyboard: the arrow keys go round them, and the space bar or Return chooses
/// one. `ClockText`'s `onKeyEvent`.
///
/// The dial has the keyboard only once one of the boxes over it has been chosen with it, so that the Tab
/// key does not stop there on its way past.
private struct TimePickerDialFocus: View {
    let dial: TimePickerDial
    @ObservedObject var state: ExpressiveTimePickerState
    let color: Color
    let focus: FocusState<TimePickerFocus?>.Binding
    let isFocusable: Bool
    let choose: (TimePickerDial.Number) -> Void

    @State private var index = 0

    private var numbers: [TimePickerDial.Number] { TimePickerDial.numbers(state.selection, is24Hour: state.is24Hour) }

    var body: some View {
        if #available(iOS 17, macOS 14, *) {
            let number = numbers[min(index, numbers.count - 1)]
            Color.clear
                .overlay {
                    Circle()
                        .fill(color.opacity(ExpressiveStateOpacity.focused))
                        .frame(width: TimePickerDial.handleDiameter, height: TimePickerDial.handleDiameter)
                        .position(dial.point(at: number.angle, on: number.ring))
                        .opacity(focus.wrappedValue == .dial ? 1 : 0)
                }
                .focusable(isFocusable)
                .focused(focus, equals: .dial)
                .focusEffectDisabled()
                .onKeyPress(phases: [.down, .repeat], action: press)
                .onChange(of: focus.wrappedValue) { _, new in
                    if new == .dial { index = selectedIndex }
                }
                .onChange(of: state.selection) { index = selectedIndex }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private var selectedIndex: Int {
        let value = TimePickerDial.selected(
            state.selection, hour: state.hour, minute: state.minute, is24Hour: state.is24Hour
        )
        return numbers.firstIndex { $0.value == value } ?? 0
    }

    @available(iOS 17, macOS 14, *)
    private func press(_ press: KeyPress) -> KeyPress.Result {
        switch press.key {
        case .downArrow, .rightArrow: index = (index + 1) % numbers.count
        case .upArrow, .leftArrow: index = (index + numbers.count - 1) % numbers.count
        case .space, .return: choose(numbers[min(index, numbers.count - 1)])
        case .tab where press.modifiers.contains(.shift): focus.wrappedValue = .box(state.selection)
        case .tab where state.selection == .hour: focus.wrappedValue = .box(.minute)
        case .tab where !state.is24Hour: focus.wrappedValue = .period
        default: return .ignored
        }
        return .handled
    }
}
