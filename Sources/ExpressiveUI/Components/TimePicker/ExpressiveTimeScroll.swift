import SwiftUI

// Ported from `TimeScrollImpl` in Compose Material3's `TimePicker.kt`.

/// Material 3's time scroll: a wheel for the hour and one for the minute, both of which go round for ever.
///
/// ```swift
/// @State private var alarm = Date()
///
/// ExpressiveTimeScroll(selection: $alarm)
/// ```
///
/// The wheels are ``ExpressiveScrollField``s. Past 12 the hour starts again at 1 in the same half of the
/// day: AM and PM only change by hand.
public struct ExpressiveTimeScroll<Accessory: View>: View {
    private let source: TimePickerSource
    private let options: TimePickerOptions
    private let accessory: Accessory

    fileprivate init(source: TimePickerSource, options: TimePickerOptions, accessory: Accessory) {
        self.source = source
        self.options = options
        self.accessory = accessory
    }

    public var body: some View {
        TimePickerSourceReader(source: source) { state in
            TimeScrollFields(state: state, options: options, accessory: accessory)
        }
    }
}

public extension ExpressiveTimeScroll where Accessory == EmptyView {
    /// A time scroll whose time belongs to `state`.
    ///
    /// - Parameters:
    ///   - state: The time, and the clock it is shown on.
    ///   - colors: What to draw in other than the theme's colours. Only AM and PM have anything to paint:
    ///     the wheels have the colours of a scroll field.
    ///   - strings: What VoiceOver says, and the names of AM and PM.
    init(
        state: ExpressiveTimePickerState,
        colors: ExpressiveTimePickerColors = ExpressiveTimePickerColors(),
        strings: ExpressiveTimePickerStrings = ExpressiveTimePickerStrings()
    ) {
        self.init(
            source: .state(state),
            options: TimePickerOptions(variant: .vibrant, colors: colors, strings: strings),
            accessory: EmptyView()
        )
    }

    /// A time scroll for the time of a `Date`, which stays on its day. The environment's calendar and time
    /// zone say what time that is.
    ///
    /// - Parameter is24Hour: Whether there are 24 hours on the clock. Nil for what the environment's locale
    ///   says.
    init(
        selection: Binding<Date>,
        is24Hour: Bool? = nil,
        colors: ExpressiveTimePickerColors = ExpressiveTimePickerColors(),
        strings: ExpressiveTimePickerStrings = ExpressiveTimePickerStrings()
    ) {
        self.init(
            source: .date(selection, is24Hour: is24Hour),
            options: TimePickerOptions(variant: .vibrant, colors: colors, strings: strings),
            accessory: EmptyView()
        )
    }

    /// A time scroll for an hour from 0 to 23 and a minute from 0 to 59.
    init(
        hour: Binding<Int>,
        minute: Binding<Int>,
        is24Hour: Bool? = nil,
        colors: ExpressiveTimePickerColors = ExpressiveTimePickerColors(),
        strings: ExpressiveTimePickerStrings = ExpressiveTimePickerStrings()
    ) {
        self.init(
            source: .parts(hour: hour, minute: minute, is24Hour: is24Hour),
            options: TimePickerOptions(variant: .vibrant, colors: colors, strings: strings),
            accessory: EmptyView()
        )
    }
}

public extension ExpressiveTimeScroll {
    /// A time scroll that stands on its own, with a button of yours beside it. The wheels are 136pt high,
    /// and AM, PM and the button are in one column beside them. Compose's `TimeScroll` with a `toggle`.
    init(
        state: ExpressiveTimePickerState,
        colors: ExpressiveTimePickerColors = ExpressiveTimePickerColors(),
        strings: ExpressiveTimePickerStrings = ExpressiveTimePickerStrings(),
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.init(
            source: .state(state),
            options: TimePickerOptions(variant: .vibrant, colors: colors, strings: strings),
            accessory: accessory()
        )
    }
}

private struct TimeScrollFields<Accessory: View>: View {
    @Environment(\.expressiveColors) private var scheme
    @Environment(\.isEnabled) private var isEnabled

    @ObservedObject var state: ExpressiveTimePickerState
    let options: TimePickerOptions
    let accessory: Accessory

    private var hasAccessory: Bool { Accessory.self != EmptyView.self }

    var body: some View {
        let palette = TimePickerPalette(options.colors, variant: options.variant, isEnabled: isEnabled, in: scheme)
        let metrics = TimePickerMetrics(options.variant, .input, hasAccessory: hasAccessory)
        HStack(alignment: .top, spacing: hasAccessory ? TimePickerMetrics.sideSpacing : metrics.toggleSpacing) {
            TimePickerNumbers(metrics: metrics, separator: palette.separator) {
                ExpressiveScrollField(
                    Text(options.strings.selectHour), selection: hour, in: state.is24Hour ? 0...23 : 1...12,
                    valueLabel: { Text(options.strings.value($0, of: .hour, is24Hour: state.is24Hour)) }
                )
                .frame(width: metrics.box.width, height: metrics.box.height)
                // Another range is another wheel.
                .id(state.is24Hour)
            } minute: {
                ExpressiveScrollField(
                    Text(options.strings.selectMinute), selection: $state.minute, in: 0...59,
                    valueLabel: { Text(options.strings.value($0, of: .minute, is24Hour: state.is24Hour)) }
                )
                .frame(width: metrics.box.width, height: metrics.box.height)
            }
            if hasAccessory {
                TimePickerSideColumn(state: state, palette: palette, strings: options.strings) { accessory }
            } else if !state.is24Hour {
                TimePickerPeriodToggle(
                    state: state, axis: .vertical, size: metrics.toggle, gap: metrics.toggleGap,
                    palette: palette, strings: options.strings
                )
            }
        }
        .fixedSize()
        .accessibilityElement(children: .contain)
    }

    /// The hour as the wheel counts it.
    private var hour: Binding<Int> {
        Binding(
            get: { state.hourForDisplay },
            set: { state.hour = state.is24Hour ? $0 : $0 % 12 + (state.isPM ? 12 : 0) }
        )
    }
}
