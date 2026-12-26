import SwiftUI

/// Material 3's date range picker: the months one under the other, for choosing a first day and a last,
/// with two fields to type them in instead. Compose's `DateRangePicker`.
///
/// ```swift
/// @State private var arrival: Date?
/// @State private var departure: Date?
///
/// ExpressiveDateRangePicker(start: $arrival, end: $departure)
/// ```
///
/// The first day tapped begins a range and the next one ends it, unless it comes before the first:
/// then it begins another. A tap on a range that is complete begins again too.
///
/// It is made to fill a sheet or a screen, and scrolls by itself, so it must not be put in a vertical
/// scroll view. The room left free over its headline at the leading side is for a close button.
public struct ExpressiveDateRangePicker<Title: View, Headline: View>: View {
    @Environment(\.expressiveColors) private var scheme
    @Environment(\.locale) private var locale

    private let source: DatePickerSource<ExpressiveDateRangePickerState>
    private let options: DatePickerOptions
    private let title: Title
    private let headline: Headline

    private init(
        source: DatePickerSource<ExpressiveDateRangePickerState>, options: DatePickerOptions,
        title: Title, headline: Headline
    ) {
        self.source = source
        self.options = options
        self.title = title
        self.headline = headline
    }

    public var body: some View {
        DatePickerSourceReader(source: source) { values in
            let context = options.context(
                yearRange: values.yearRange, selectableDates: values.selectableDates, timeZone: values.timeZone,
                scheme: scheme, locale: locale
            )
            DatePickerFrame(
                context: context, mode: values.mode, selection: .range(values.selection.wrappedValue),
                showsModeToggle: options.showsModeToggle, title: title, headline: headline
            ) {
                DatePickerModeSwitch(mode: values.mode.wrappedValue, slides: false) {
                    DateRangePickerCalendar(context: context, range: values.selection, month: values.month)
                        .id(values.yearRange)
                } input: {
                    DateRangePickerInput(context: context, range: values.selection, takesFocus: options.focusesInput)
                }
            }
        }
    }
}

public extension ExpressiveDateRangePicker {
    /// A date range picker with a title and a headline of your own. The slots are those of
    /// ``ExpressiveDatePicker``.
    ///
    /// - Parameters:
    ///   - showsModeToggle: The button that changes between the calendar and the fields.
    ///   - focusesInput: Whether the first field takes the keyboard when it appears.
    ///   - formatter: How the dates over the calendar are written.
    init(
        state: ExpressiveDateRangePickerState,
        showsModeToggle: Bool = true,
        focusesInput: Bool = true,
        formatter: ExpressiveDatePickerFormatter = ExpressiveDatePickerFormatter(),
        colors: ExpressiveDatePickerColors = ExpressiveDatePickerColors(),
        strings: ExpressiveDatePickerStrings = ExpressiveDatePickerStrings(),
        @ViewBuilder title: () -> Title,
        @ViewBuilder headline: () -> Headline
    ) {
        self.init(
            source: .state(state),
            options: DatePickerOptions(
                showsModeToggle: showsModeToggle, focusesInput: focusesInput, formatter: formatter,
                colors: colors, strings: strings
            ),
            title: title(), headline: headline()
        )
    }

    /// A date range picker that keeps nothing but the two dates outside itself, with a title and a
    /// headline of your own. See the other initialisers for the parameters.
    init(
        start: Binding<Date?>,
        end: Binding<Date?>,
        displayMode: ExpressiveDatePickerMode = .calendar,
        yearRange: ClosedRange<Int> = ExpressiveDatePickerState.defaultYearRange,
        selectableDates: ExpressiveSelectableDates = .all,
        timeZone: TimeZone = .current,
        showsModeToggle: Bool = true,
        focusesInput: Bool = true,
        formatter: ExpressiveDatePickerFormatter = ExpressiveDatePickerFormatter(),
        colors: ExpressiveDatePickerColors = ExpressiveDatePickerColors(),
        strings: ExpressiveDatePickerStrings = ExpressiveDatePickerStrings(),
        @ViewBuilder title: () -> Title,
        @ViewBuilder headline: () -> Headline
    ) {
        self.init(
            source: .binding(
                Binding(
                    get: {
                        DatePickerRange(start: start.wrappedValue, end: end.wrappedValue, in: timeZone, years: yearRange)
                    },
                    set: {
                        start.wrappedValue = $0.start?.date(in: timeZone)
                        end.wrappedValue = $0.end?.date(in: timeZone)
                    }
                ),
                DatePickerSettings(
                    mode: displayMode, yearRange: yearRange, selectableDates: selectableDates, timeZone: timeZone,
                    first: { $0.start }
                )
            ),
            options: DatePickerOptions(
                showsModeToggle: showsModeToggle, focusesInput: focusesInput, formatter: formatter,
                colors: colors, strings: strings
            ),
            title: title(), headline: headline()
        )
    }
}

public extension ExpressiveDateRangePicker
where Title == ExpressiveDatePickerTitle, Headline == ExpressiveDatePickerHeadline {
    /// A date range picker whose month and mode can be seen and changed from outside.
    ///
    /// - Parameters:
    ///   - showsModeToggle: The button that changes between the calendar and the fields.
    ///   - focusesInput: Whether the first field takes the keyboard when it appears.
    ///   - formatter: How the dates over the calendar are written.
    init(
        state: ExpressiveDateRangePickerState,
        showsModeToggle: Bool = true,
        focusesInput: Bool = true,
        formatter: ExpressiveDatePickerFormatter = ExpressiveDatePickerFormatter(),
        colors: ExpressiveDatePickerColors = ExpressiveDatePickerColors(),
        strings: ExpressiveDatePickerStrings = ExpressiveDatePickerStrings()
    ) {
        self.init(
            state: state, showsModeToggle: showsModeToggle, focusesInput: focusesInput, formatter: formatter,
            colors: colors, strings: strings,
            title: { ExpressiveDatePickerTitle() }, headline: { ExpressiveDatePickerHeadline() }
        )
    }

    /// A date range picker that keeps nothing but the two dates outside itself.
    ///
    /// - Parameters:
    ///   - start: The first moment of the first day in `timeZone`, or nil while there is none.
    ///   - end: The first moment of the last day. Nil while only the first has been chosen.
    ///
    /// The others are as for ``ExpressiveDatePicker``.
    init(
        start: Binding<Date?>,
        end: Binding<Date?>,
        displayMode: ExpressiveDatePickerMode = .calendar,
        yearRange: ClosedRange<Int> = ExpressiveDatePickerState.defaultYearRange,
        selectableDates: ExpressiveSelectableDates = .all,
        timeZone: TimeZone = .current,
        showsModeToggle: Bool = true,
        focusesInput: Bool = true,
        formatter: ExpressiveDatePickerFormatter = ExpressiveDatePickerFormatter(),
        colors: ExpressiveDatePickerColors = ExpressiveDatePickerColors(),
        strings: ExpressiveDatePickerStrings = ExpressiveDatePickerStrings()
    ) {
        self.init(
            start: start, end: end, displayMode: displayMode, yearRange: yearRange, selectableDates: selectableDates,
            timeZone: timeZone, showsModeToggle: showsModeToggle, focusesInput: focusesInput, formatter: formatter,
            colors: colors, strings: strings,
            title: { ExpressiveDatePickerTitle() }, headline: { ExpressiveDatePickerHeadline() }
        )
    }
}
