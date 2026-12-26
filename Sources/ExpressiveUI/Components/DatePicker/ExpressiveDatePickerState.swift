import SwiftUI

/// How a date is chosen. Compose's `DisplayMode`.
public enum ExpressiveDatePickerMode: Hashable, Sendable {
    /// From a calendar. `DisplayMode.Picker`.
    case calendar
    /// By typing it. `DisplayMode.Input`.
    case input
}

/// Holds what a date picker is showing and what has been chosen in it. Compose's `DatePickerState`.
///
/// ```swift
/// @StateObject private var state = ExpressiveDatePickerState(displayMode: .input)
///
/// ExpressiveDatePicker(state: state)
/// ```
///
/// A picker needs one only when something else has to see or change the month or the mode. For the date
/// alone, `ExpressiveDatePicker(selection:)` takes a binding.
///
/// A date goes out as the first moment of that day in ``timeZone``, which is the reader's own unless you
/// say otherwise, and one that comes in counts as the day it falls on there. Compose deals in midnights
/// in Greenwich: pass `.gmt` for the same numbers.
@MainActor
public final class ExpressiveDatePickerState: ObservableObject {
    /// 1900 to 2100. `DatePickerDefaults.YearRange`.
    nonisolated public static let defaultYearRange = 1900...2100

    /// The years there are to choose from.
    public let yearRange: ClosedRange<Int>
    public let timeZone: TimeZone

    /// Whether the calendar is showing or the field.
    @Published public var displayMode: ExpressiveDatePickerMode {
        // Coming back from the field, the calendar is open at the date that was typed.
        didSet { if displayMode != oldValue, let chosen { month = chosen.month } }
    }
    @Published public var selectableDates: ExpressiveSelectableDates

    @Published var chosen: DatePickerDay?
    @Published private var shown: DatePickerMonth

    /// - Parameters:
    ///   - selection: A date outside `yearRange` counts as none.
    ///   - displayedMonth: Any moment of the month to open at. Nil is the month of the selection, or this
    ///     one if there is none.
    ///   - yearRange: The Gregorian years there are to choose from.
    ///   - selectableDates: See ``ExpressiveSelectableDates``.
    ///   - timeZone: Whose days these are.
    public init(
        selection: Date? = nil,
        displayedMonth: Date? = nil,
        yearRange: ClosedRange<Int> = ExpressiveDatePickerState.defaultYearRange,
        displayMode: ExpressiveDatePickerMode = .calendar,
        selectableDates: ExpressiveSelectableDates = .all,
        timeZone: TimeZone = .current
    ) {
        let day = DatePickerDay(selection, in: timeZone, years: yearRange)
        self.yearRange = yearRange
        self.timeZone = timeZone
        self.displayMode = displayMode
        self.selectableDates = selectableDates
        chosen = day
        shown = DatePickerMonth(showing: displayedMonth, or: day, in: timeZone, years: yearRange)
    }

    /// The first moment of the chosen day in ``timeZone``, or nil while there is none.
    ///
    /// Any moment can be set, and one outside ``yearRange`` clears it. The month on show stays as it is.
    /// `selectedDateMillis`.
    public var selection: Date? {
        get { chosen?.date(in: timeZone) }
        set { chosen = DatePickerDay(newValue, in: timeZone, years: yearRange) }
    }

    /// The first moment of the month on show. Setting it to any moment of another turns to that one.
    /// `displayedMonthMillis`.
    public var displayedMonth: Date {
        get { shown.firstDay.date(in: timeZone) }
        set {
            // `Calendar` has no answer for a month there is nothing to show of, so it stays where it is.
            guard let day = DatePickerDay(newValue, in: timeZone, years: yearRange) else { return }
            month = day.month
        }
    }

    var month: DatePickerMonth {
        get { shown }
        set { if shown != newValue, yearRange.contains(newValue.year) { shown = newValue } }
    }
}

/// Holds what a date range picker is showing and the two dates chosen in it. Compose's
/// `DateRangePickerState`.
///
/// ```swift
/// @StateObject private var state = ExpressiveDateRangePickerState()
///
/// ExpressiveDateRangePicker(state: state)
/// ```
///
/// Dates go in and out as they do with ``ExpressiveDatePickerState``. The end of a range is the first
/// moment of its last day.
@MainActor
public final class ExpressiveDateRangePickerState: ObservableObject {
    /// The years there are to choose from.
    public let yearRange: ClosedRange<Int>
    public let timeZone: TimeZone

    /// Whether the calendar is showing or the fields.
    @Published public var displayMode: ExpressiveDatePickerMode {
        didSet { if displayMode != oldValue, let start = chosen.start { month = start.month } }
    }
    @Published public var selectableDates: ExpressiveSelectableDates

    @Published var chosen: DatePickerRange
    @Published private var shown: DatePickerMonth

    /// - Parameters:
    ///   - start: The first day. Two dates that do not make a range count as none.
    ///   - end: The last day.
    ///   - displayedMonth: Any moment of the month to open at. Nil is the month the range starts in, or
    ///     this one if there is none.
    ///
    /// The others are as for ``ExpressiveDatePickerState``.
    public init(
        start: Date? = nil,
        end: Date? = nil,
        displayedMonth: Date? = nil,
        yearRange: ClosedRange<Int> = ExpressiveDatePickerState.defaultYearRange,
        displayMode: ExpressiveDatePickerMode = .calendar,
        selectableDates: ExpressiveSelectableDates = .all,
        timeZone: TimeZone = .current
    ) {
        let range = DatePickerRange(start: start, end: end, in: timeZone, years: yearRange)
        self.yearRange = yearRange
        self.timeZone = timeZone
        self.displayMode = displayMode
        self.selectableDates = selectableDates
        chosen = range
        shown = DatePickerMonth(showing: displayedMonth, or: range.start, in: timeZone, years: yearRange)
    }

    /// The first moment of the first day in ``timeZone``. `selectedStartDateMillis`.
    public var start: Date? { chosen.start?.date(in: timeZone) }
    /// The first moment of the last day. Nil while only the first has been chosen.
    /// `selectedEndDateMillis`.
    public var end: Date? { chosen.end?.date(in: timeZone) }

    /// Chooses a range, or the beginning of one with no `end`, or nothing with neither. Two dates that do
    /// not make a range choose nothing, and one outside ``yearRange`` counts as no date.
    public func setSelection(start: Date?, end: Date?) {
        chosen = DatePickerRange(start: start, end: end, in: timeZone, years: yearRange)
    }

    /// The first moment of the first month on show. Setting it to any moment of another scrolls to that
    /// one. `displayedMonthMillis`.
    public var displayedMonth: Date {
        get { shown.firstDay.date(in: timeZone) }
        set {
            guard let day = DatePickerDay(newValue, in: timeZone, years: yearRange) else { return }
            month = day.month
        }
    }

    var month: DatePickerMonth {
        get { shown }
        set { if shown != newValue, yearRange.contains(newValue.year) { shown = newValue } }
    }
}

extension ExpressiveDatePickerState: DatePickerStore {}
extension ExpressiveDateRangePickerState: DatePickerStore {}

// MARK: - From dates

extension DatePickerDay {
    /// The day a date falls on, or nil if that is outside the years.
    init?(_ date: Date?, in timeZone: TimeZone, years: ClosedRange<Int>) {
        guard let date, let day = DatePickerDay(date, in: timeZone), years.contains(day.year) else { return nil }
        self = day
    }

    static func today(in timeZone: TimeZone) -> DatePickerDay {
        DatePickerDay(Date(), in: timeZone) ?? DatePickerDay(number: 0)
    }
}

extension DatePickerMonth {
    /// The month a picker opens at. `BaseDatePickerStateImpl`.
    init(showing date: Date?, or day: DatePickerDay?, in timeZone: TimeZone, years: ClosedRange<Int>) {
        let asked = date.flatMap { DatePickerDay($0, in: timeZone, years: years) }
        // Compose opens at today even when the years have been and gone, and then has no such month to
        // scroll to. The nearest there is comes to the same where it works.
        self = (asked ?? day)?.month ?? DatePickerDay.today(in: timeZone).month.clamped(to: years)
    }
}

extension DatePickerRange {
    init(start: Date?, end: Date?, in timeZone: TimeZone, years: ClosedRange<Int>) {
        self.init(
            start: start.flatMap { DatePickerDay($0, in: timeZone) },
            end: end.flatMap { DatePickerDay($0, in: timeZone) },
            in: years
        )
    }
}
