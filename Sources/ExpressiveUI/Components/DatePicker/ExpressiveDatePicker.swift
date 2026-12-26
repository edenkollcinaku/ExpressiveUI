import SwiftUI

/// Material 3's date picker: a calendar to choose a date from, with a field to type it in instead.
/// Compose's `DatePicker`.
///
/// ```swift
/// @State private var date: Date?
///
/// ExpressiveDatePicker(selection: $date)
/// ```
///
/// It is as wide as it is offered, or 360, and stands wherever it is put. To ask for a date over the
/// screen, see `expressiveDatePickerDialog(isPresented:selection:)`.
///
/// The calendar is Gregorian whatever the reader's own is, as in Compose. Its language, its digits and
/// the day a week begins with are those of the environment's locale.
public struct ExpressiveDatePicker<Title: View, Headline: View>: View {
    @Environment(\.expressiveColors) private var scheme
    @Environment(\.locale) private var locale
    @Environment(\.datePickerScrollsIfNeeded) private var scrollsIfNeeded

    private let source: DatePickerSource<ExpressiveDatePickerState>
    private let options: DatePickerOptions
    private let title: Title
    private let headline: Headline

    private init(
        source: DatePickerSource<ExpressiveDatePickerState>, options: DatePickerOptions, title: Title, headline: Headline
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
            let picker = DatePickerFrame(
                context: context, mode: values.mode, selection: .day(values.selection.wrappedValue),
                showsModeToggle: options.showsModeToggle, title: title, headline: headline
            ) {
                DatePickerModeSwitch(mode: values.mode.wrappedValue, slides: true) {
                    DatePickerCalendar(context: context, day: values.selection, month: values.month)
                        // The months are counted from the first year.
                        .id(values.yearRange)
                } input: {
                    DatePickerInput(context: context, day: values.selection, takesFocus: options.focusesInput)
                }
            }
            if scrollsIfNeeded {
                ScrollView(.vertical, showsIndicators: false) { picker }.expressiveBouncesOnlyWhenScrollable()
            } else {
                picker
            }
        }
    }
}

public extension ExpressiveDatePicker {
    /// A date picker with a title and a headline of your own.
    ///
    /// Each slot has its place, its text style and its colour already. An empty one is left out, and
    /// without a title, a headline and the button for the mode there is no header at all. To add to what
    /// is there by default, use ``ExpressiveDatePickerTitle`` and ``ExpressiveDatePickerHeadline``.
    ///
    /// - Parameters:
    ///   - showsModeToggle: The button that changes between the calendar and the field.
    ///   - focusesInput: Whether the field takes the keyboard when it appears.
    ///   - formatter: How the dates over the calendar are written.
    init(
        state: ExpressiveDatePickerState,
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

    /// A date picker that keeps nothing but the date outside itself, with a title and a headline of your
    /// own. See the other initialisers for the parameters.
    init(
        selection: Binding<Date?>,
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
                    get: { DatePickerDay(selection.wrappedValue, in: timeZone, years: yearRange) },
                    set: { selection.wrappedValue = $0?.date(in: timeZone) }
                ),
                DatePickerSettings(
                    mode: displayMode, yearRange: yearRange, selectableDates: selectableDates, timeZone: timeZone,
                    first: { $0 }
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

public extension ExpressiveDatePicker where Title == ExpressiveDatePickerTitle, Headline == ExpressiveDatePickerHeadline {
    /// A date picker whose month and mode can be seen and changed from outside.
    ///
    /// - Parameters:
    ///   - showsModeToggle: The button that changes between the calendar and the field.
    ///   - focusesInput: Whether the field takes the keyboard when it appears.
    ///   - formatter: How the dates over the calendar are written.
    init(
        state: ExpressiveDatePickerState,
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

    /// A date picker that keeps nothing but the date outside itself.
    ///
    /// - Parameters:
    ///   - selection: The first moment of the chosen day in `timeZone`, or nil while there is none. A
    ///     date set from outside counts as the day it falls on there.
    ///   - displayMode: What it begins as.
    ///   - yearRange: The Gregorian years there are to choose from.
    ///   - selectableDates: See ``ExpressiveSelectableDates``.
    ///   - timeZone: Whose days these are. The reader's own unless you say otherwise.
    ///   - showsModeToggle: The button that changes between the calendar and the field.
    ///   - focusesInput: Whether the field takes the keyboard when it appears.
    ///   - formatter: How the dates over the calendar are written.
    init(
        selection: Binding<Date?>,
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
            selection: selection, displayMode: displayMode, yearRange: yearRange, selectableDates: selectableDates,
            timeZone: timeZone, showsModeToggle: showsModeToggle, focusesInput: focusesInput, formatter: formatter,
            colors: colors, strings: strings,
            title: { ExpressiveDatePickerTitle() }, headline: { ExpressiveDatePickerHeadline() }
        )
    }
}

// MARK: - The frame

/// The header over whichever way of choosing there is, on the picker's own colour. `DateEntryContainer`.
struct DatePickerFrame<Title: View, Headline: View, Content: View>: View {
    @Environment(\.datePickerScrollsIfNeeded) private var isInDialog

    let context: DatePickerContext
    @Binding var mode: ExpressiveDatePickerMode
    let selection: DatePickerSummary.Selection
    let showsModeToggle: Bool
    let title: Title
    let headline: Headline
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            DatePickerHeader(
                summary: DatePickerSummary(context: context, mode: mode, selection: selection),
                toggleMode: showsModeToggle ? { mode = mode == .calendar ? .input : .calendar } : nil,
                title: title,
                headline: headline
            )
            // A dialog has 568 for all of it. A header with larger text takes the last week of a month.
            .dynamicTypeSize(...(isInDialog ? DatePickerMetrics.largestText : .accessibility5))
            content
        }
        .frame(idealWidth: DatePickerMetrics.width, maxWidth: .infinity)
        .background(context.palette.container)
        // `isTraversalGroup`.
        .accessibilityElement(children: .contain)
    }
}

/// What the two pickers are both given.
struct DatePickerOptions {
    let showsModeToggle: Bool
    let focusesInput: Bool
    let formatter: ExpressiveDatePickerFormatter
    let colors: ExpressiveDatePickerColors
    let strings: ExpressiveDatePickerStrings

    @MainActor
    func context(
        yearRange: ClosedRange<Int>, selectableDates: ExpressiveSelectableDates, timeZone: TimeZone,
        scheme: ExpressiveColors, locale: Locale
    ) -> DatePickerContext {
        DatePickerContext(
            locale: .model(for: locale, formatter: formatter),
            strings: strings,
            theme: DatePickerTheme(palette: colors.resolved(in: scheme), words: .init(strings, in: locale)),
            yearRange: yearRange,
            selectableDates: selectableDates,
            timeZone: timeZone,
            today: .today(in: timeZone)
        )
    }
}

// MARK: - Where the selection is kept

/// What the states of the two pickers have in common.
@MainActor
protocol DatePickerStore: ObservableObject {
    associatedtype Selection

    var chosen: Selection { get set }
    var month: DatePickerMonth { get set }
    var displayMode: ExpressiveDatePickerMode { get set }
    var yearRange: ClosedRange<Int> { get }
    var selectableDates: ExpressiveSelectableDates { get }
    var timeZone: TimeZone { get }
}

/// A state the app holds, or a binding to the dates alone with the rest kept by the picker.
enum DatePickerSource<Store: DatePickerStore> {
    case state(Store)
    case binding(Binding<Store.Selection>, DatePickerSettings<Store.Selection>)
}

struct DatePickerSettings<Selection> {
    let mode: ExpressiveDatePickerMode
    let yearRange: ClosedRange<Int>
    let selectableDates: ExpressiveSelectableDates
    let timeZone: TimeZone
    /// The day a selection begins with, whose month the picker opens at.
    let first: (Selection) -> DatePickerDay?
}

/// The same few values wherever they come from.
struct DatePickerValues<Selection> {
    let selection: Binding<Selection>
    let month: Binding<DatePickerMonth>
    let mode: Binding<ExpressiveDatePickerMode>
    let yearRange: ClosedRange<Int>
    let selectableDates: ExpressiveSelectableDates
    let timeZone: TimeZone
}

struct DatePickerSourceReader<Store: DatePickerStore, Content: View>: View {
    let source: DatePickerSource<Store>
    @ViewBuilder let content: (DatePickerValues<Store.Selection>) -> Content

    var body: some View {
        switch source {
        case let .state(store): Held(store: store, content: content)
        case let .binding(selection, settings): Kept(selection: selection, settings: settings, content: content)
        }
    }

    private struct Held: View {
        @ObservedObject var store: Store
        let content: (DatePickerValues<Store.Selection>) -> Content

        var body: some View {
            content(
                DatePickerValues(
                    selection: $store.chosen, month: $store.month, mode: $store.displayMode,
                    yearRange: store.yearRange, selectableDates: store.selectableDates, timeZone: store.timeZone
                )
            )
        }
    }

    private struct Kept: View {
        let selection: Binding<Store.Selection>
        let settings: DatePickerSettings<Store.Selection>
        let content: (DatePickerValues<Store.Selection>) -> Content

        @State private var month: DatePickerMonth
        @State private var mode: ExpressiveDatePickerMode

        init(
            selection: Binding<Store.Selection>, settings: DatePickerSettings<Store.Selection>,
            content: @escaping (DatePickerValues<Store.Selection>) -> Content
        ) {
            self.selection = selection
            self.settings = settings
            self.content = content
            let first = settings.first(selection.wrappedValue)
            _month = State(
                initialValue: DatePickerMonth(showing: nil, or: first, in: settings.timeZone, years: settings.yearRange)
            )
            _mode = State(initialValue: settings.mode)
        }

        var body: some View {
            content(
                DatePickerValues(
                    selection: selection,
                    month: Binding(get: { month.clamped(to: settings.yearRange) }, set: { month = $0 }),
                    mode: Binding(
                        get: { mode },
                        set: {
                            mode = $0
                            // As the states do it themselves.
                            if let first = settings.first(selection.wrappedValue) { month = first.month }
                        }
                    ),
                    yearRange: settings.yearRange, selectableDates: settings.selectableDates,
                    timeZone: settings.timeZone
                )
            )
        }
    }
}
