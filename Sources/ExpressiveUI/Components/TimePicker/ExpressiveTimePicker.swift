import SwiftUI

// Ported from Compose Material3's `TimePicker.kt` and `TimePicker.android.kt`.

/// Material 3's time picker: a clock to choose the hour on and then the minute.
///
/// ```swift
/// @State private var alarm = Date()
///
/// ExpressiveTimePicker(selection: $alarm)
/// ```
///
/// Tap a number, or drag the hand to any minute there is. The hour goes on to the minute by itself. The
/// boxes over the dial choose which of the two it shows, and AM and PM are beside them where the reader's
/// clock has 12 hours.
///
/// The picker draws no surface of its own. To ask for a time over the screen, use
/// `expressiveTimePickerDialog(isPresented:selection:)`. To have the time typed, see
/// ``ExpressiveTimeInput``, and to have it scrolled to, ``ExpressiveTimeScroll``.
public struct ExpressiveTimePicker: View {
    /// Whether the time is over the dial or beside it. Compose's `TimePickerLayoutType`.
    public enum Layout: Sendable {
        case vertical
        /// For a window that is wider than it is high. The dial shrinks to the height there is, down to
        /// 200pt.
        case horizontal
    }

    #if os(iOS)
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    #endif
    @Environment(\.timePickerLayout) private var windowLayout

    private let source: TimePickerSource
    private let options: TimePickerOptions
    private let layout: Layout?

    /// A picker whose time belongs to `state`, which others can read and change too.
    ///
    /// - Parameters:
    ///   - state: The time, the clock it is shown on and which half of it is being chosen.
    ///   - variant: Material's, or Expressive's larger and lighter one.
    ///   - layout: Nil for the time beside the dial where the window is short, such as a phone on its side,
    ///     and over it everywhere else.
    ///   - fieldShape: The corners of the two boxes. Nil for the theme's small corner, or its large one in
    ///     the vibrant picker. `TimePickerShapes.timeFieldShape`.
    ///   - colors: What to draw in other than the theme's colours.
    ///   - strings: What VoiceOver says, and the names of AM and PM.
    public init(
        state: ExpressiveTimePickerState,
        variant: ExpressiveTimePickerVariant = .standard,
        layout: Layout? = nil,
        fieldShape: ExpressiveCornerShape? = nil,
        colors: ExpressiveTimePickerColors = ExpressiveTimePickerColors(),
        strings: ExpressiveTimePickerStrings = ExpressiveTimePickerStrings()
    ) {
        source = .state(state)
        self.layout = layout
        options = TimePickerOptions(variant: variant, fieldShape: fieldShape, colors: colors, strings: strings)
    }

    /// A picker for the time of a `Date`, which stays on its day. The environment's calendar and time zone
    /// say what time that is.
    ///
    /// - Parameter is24Hour: Whether there are 24 hours on the clock. Nil for what the environment's locale
    ///   says, which on a device includes the reader's own setting.
    ///
    /// See the other initialiser for the rest.
    public init(
        selection: Binding<Date>,
        is24Hour: Bool? = nil,
        variant: ExpressiveTimePickerVariant = .standard,
        layout: Layout? = nil,
        fieldShape: ExpressiveCornerShape? = nil,
        colors: ExpressiveTimePickerColors = ExpressiveTimePickerColors(),
        strings: ExpressiveTimePickerStrings = ExpressiveTimePickerStrings()
    ) {
        source = .date(selection, is24Hour: is24Hour)
        self.layout = layout
        options = TimePickerOptions(variant: variant, fieldShape: fieldShape, colors: colors, strings: strings)
    }

    /// A picker for an hour from 0 to 23 and a minute from 0 to 59.
    ///
    /// See the other initialisers for the rest.
    public init(
        hour: Binding<Int>,
        minute: Binding<Int>,
        is24Hour: Bool? = nil,
        variant: ExpressiveTimePickerVariant = .standard,
        layout: Layout? = nil,
        fieldShape: ExpressiveCornerShape? = nil,
        colors: ExpressiveTimePickerColors = ExpressiveTimePickerColors(),
        strings: ExpressiveTimePickerStrings = ExpressiveTimePickerStrings()
    ) {
        source = .parts(hour: hour, minute: minute, is24Hour: is24Hour)
        self.layout = layout
        options = TimePickerOptions(variant: variant, fieldShape: fieldShape, colors: colors, strings: strings)
    }

    public var body: some View {
        TimePickerSourceReader(source: source) { state in
            TimePickerClock(state: state, layout: layout ?? windowLayout ?? sizeClassLayout, options: options)
        }
    }

    /// `defaultTimePickerLayoutType`, which compares the sides of the screen. A size class says as much of
    /// a phone. A tablet on its side is high enough for the picker as it is.
    private var sizeClassLayout: Layout {
        #if os(iOS)
        return verticalSizeClass == .compact ? .horizontal : .vertical
        #else
        return .vertical
        #endif
    }
}

private struct TimePickerLayoutKey: EnvironmentKey {
    static let defaultValue: ExpressiveTimePicker.Layout? = nil
}

extension EnvironmentValues {
    /// What a dialog has made of the window it is in.
    var timePickerLayout: ExpressiveTimePicker.Layout? {
        get { self[TimePickerLayoutKey.self] }
        set { self[TimePickerLayoutKey.self] = newValue }
    }
}

/// How a picker looks and what it says, whichever way the time is entered.
struct TimePickerOptions {
    var variant: ExpressiveTimePickerVariant
    var fieldShape: ExpressiveCornerShape?
    var colors: ExpressiveTimePickerColors
    var strings: ExpressiveTimePickerStrings

    /// `CornerSmall`, or `CornerLarge` in a vibrant picker.
    func shape(in corners: ExpressiveCornerScale) -> ExpressiveCornerShape {
        fieldShape ?? ExpressiveCornerShape(variant == .standard ? corners.small : corners.large)
    }
}

/// The time and the dial, over each other or side by side. `VerticalTimePicker` and `HorizontalTimePicker`.
private struct TimePickerClock: View {
    @Environment(\.expressiveColors) private var scheme
    @Environment(\.expressiveCorners) private var corners
    @Environment(\.isEnabled) private var isEnabled

    @ObservedObject var state: ExpressiveTimePickerState
    let layout: ExpressiveTimePicker.Layout
    let options: TimePickerOptions

    @FocusState private var focus: TimePickerFocus?
    /// Set once a box has been chosen with the keyboard. `isDialFocusable`.
    @State private var isDialFocusable = false

    var body: some View {
        let palette = TimePickerPalette(options.colors, variant: options.variant, isEnabled: isEnabled, in: scheme)
        let face = TimePickerClockFace(
            state: state, palette: palette, strings: options.strings, focus: $focus, takesFocus: isDialFocusable
        )
        Group {
            switch layout {
            case .vertical:
                VStack(spacing: 0) {
                    HStack(alignment: .top, spacing: metrics.toggleSpacing) {
                        numbers(palette)
                        if !state.is24Hour {
                            toggle(.vertical, size: metrics.toggle, gap: metrics.toggleGap, palette: palette)
                        }
                    }
                    face
                        .frame(width: TimePickerDial.fullDiameter, height: TimePickerDial.fullDiameter)
                        .padding(.top, TimePickerMetrics.dialSpacing(options.variant, .vertical))
                        .padding(.bottom, TimePickerMetrics.belowDial(options.variant))
                }
            case .horizontal:
                HStack(spacing: TimePickerMetrics.dialSpacing(options.variant, .horizontal)) {
                    VStack(alignment: .leading, spacing: TimePickerMetrics.horizontalToggleSpacing) {
                        numbers(palette)
                        if !state.is24Hour {
                            let (size, gap) = TimePickerMetrics.horizontalToggle(options.variant)
                            toggle(.horizontal, size: size, gap: gap, palette: palette)
                        }
                    }
                    TimePickerDialSize(isFixed: options.variant == .vibrant) { face }
                }
            }
        }
        .fixedSize(horizontal: true, vertical: layout == .vertical)
        .accessibilityElement(children: .contain)
        .onChange(of: focus) { focus in
            if focus != .dial, focus != nil { isDialFocusable = false }
        }
    }

    private var metrics: TimePickerMetrics {
        TimePickerMetrics(options.variant, .clock, isWide: layout == .vertical && state.is24Hour)
    }

    private func numbers(_ palette: TimePickerPalette) -> some View {
        TimePickerNumbers(metrics: metrics, separator: palette.separator) {
            box(.hour, palette)
        } minute: {
            box(.minute, palette)
        }
    }

    private func box(_ field: ExpressiveTimePickerSelection, _ palette: TimePickerPalette) -> some View {
        TimePickerBox(
            field: field,
            value: field == .hour ? state.hourForDisplay : state.minute,
            isSelected: state.selection == field,
            is24Hour: state.is24Hour, metrics: metrics, palette: palette, shape: options.shape(in: corners),
            strings: options.strings
        ) {
            if state.selection != field { state.selection = field }
            guard focus == .box(field) else { return }
            // Chosen with the keyboard, which goes on to the numbers.
            isDialFocusable = true
            DispatchQueue.main.async { focus = .dial }
        }
        .focused($focus, equals: .box(field))
    }

    private func toggle(_ axis: Axis, size: CGSize, gap: CGFloat, palette: TimePickerPalette) -> some View {
        TimePickerPeriodToggle(
            state: state, axis: axis, size: size, gap: gap, palette: palette, strings: options.strings, focus: $focus
        )
    }
}

/// A square as large as the height allows, in the three sizes Compose has. `ClockFaceSizeModifier`.
private struct TimePickerDialSize: SwiftUI.Layout {
    /// The vibrant dial does not shrink.
    let isFixed: Bool

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let side = isFixed ? TimePickerDial.fullDiameter : TimePickerMetrics.dial(maxHeight: proposal.height)
        return CGSize(width: side, height: side)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
