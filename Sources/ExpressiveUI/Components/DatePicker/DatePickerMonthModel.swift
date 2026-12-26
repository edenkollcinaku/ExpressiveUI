// How taps make a range is ported from updateDateSelection in Compose's DateRangePicker.kt, and where a
// range begins and ends in a month from its SelectedRangeInfo.

import Foundation

/// The days a picker lets be chosen, and the ones it greys out. Compose's `SelectableDates`.
///
/// ```swift
/// ExpressiveDatePicker(
///     selection: $date,
///     selectableDates: ExpressiveSelectableDates { !Calendar.current.isDateInWeekend($0) }
/// )
/// ```
///
/// Both are asked of every day that is about to be shown, so they should be quick to answer.
public struct ExpressiveSelectableDates {
    let isDateSelectable: ((Date) -> Bool)?
    let isYearSelectable: ((Int) -> Bool)?

    /// Every day of every year.
    public static let all = ExpressiveSelectableDates(date: nil, year: nil)

    /// - Parameters:
    ///   - date: is handed the start of a day, in the time zone of the picker.
    ///   - year: Greys out a year in the list of years, and every day in it.
    public init(date: ((Date) -> Bool)?, year: ((Int) -> Bool)? = nil) {
        isDateSelectable = date
        isYearSelectable = year
    }

    /// - Parameter date: is handed the start of a day, in the time zone of the picker.
    public init(_ date: @escaping (Date) -> Bool) {
        self.init(date: date)
    }

    func allows(_ year: Int) -> Bool { isYearSelectable?(year) ?? true }

    func allows(_ day: DatePickerDay, in timeZone: TimeZone) -> Bool {
        // Making a `Date` is by far the slowest part of drawing a month, and mostly nobody asks for one.
        guard let isDateSelectable else { return true }
        return isDateSelectable(day.date(in: timeZone))
    }
}

/// The first day of a range and the last. Without a last one it has only been begun.
/// `SelectedRangeInfo` and the two dates of a `DateRangePickerState`.
struct DatePickerRange: Equatable {
    var start: DatePickerDay?
    var end: DatePickerDay?

    static let none = DatePickerRange()

    init(start: DatePickerDay? = nil, end: DatePickerDay? = nil) {
        self.start = start
        self.end = end
    }

    /// The two dates, or neither if they do not make a range. One outside the years is no date at all.
    /// `setSelection`.
    init(start: DatePickerDay?, end: DatePickerDay?, in years: ClosedRange<Int>) {
        self = .none
        let end = end.flatMap { years.contains($0.year) ? $0 : nil }
        guard let start, years.contains(start.year), end.map({ $0 >= start }) ?? true else { return }
        self.start = start
        self.end = end
    }

    /// What tapping a day makes of the range. `updateDateSelection`.
    func tapping(_ day: DatePickerDay) -> DatePickerRange {
        if let start, end == nil, day >= start { return DatePickerRange(start: start, end: day) }
        return DatePickerRange(start: day)
    }

    func contains(_ day: DatePickerDay) -> Bool {
        guard let start, let end else { return false }
        return day >= start && day <= end
    }
}

/// Everything there is to draw of a month, as plain values: a month that is told the same again is not
/// drawn again, which matters with a hundred buttons sliding past.
struct DatePickerMonthModel: Equatable {
    enum End { case start, end }

    struct Day: Equatable, Identifiable {
        let day: DatePickerDay
        /// In the reader's digits.
        let number: String
        /// Which column of which row, counted through from the first cell.
        let cell: Int
        let isEnabled: Bool
        let isToday: Bool
        let isSelected: Bool
        let isInRange: Bool
        /// Which end of a range it is, for VoiceOver. A range of one day is both, and is read as the first.
        let end: End?
        let spokenDate: String

        var id: Int { day.number }
    }

    let month: DatePickerMonth
    let days: [Day]
    /// The first cell of the band and the last, where any of it is in this month.
    let band: Band?

    /// `SelectedRangeInfo`.
    struct Band: Equatable {
        let cells: ClosedRange<Int>
        /// Whether the range begins in this month, and does not come in from the one before.
        let isStart: Bool
        let isEnd: Bool
    }

    /// Weeks are made room for in every month, needed or not, so that they are all as high.
    /// `MaxCalendarRows`.
    static let rows = 6

    /// A month of a picker of one date.
    init(
        _ month: DatePickerMonth, selection: DatePickerDay?, today: DatePickerDay,
        selectableDates: ExpressiveSelectableDates, timeZone: TimeZone, locale: DatePickerLocale
    ) {
        self.init(
            month, range: nil, selection: selection, today: today,
            selectableDates: selectableDates, timeZone: timeZone, locale: locale
        )
    }

    /// A month of a picker of a range.
    init(
        _ month: DatePickerMonth, range: DatePickerRange, today: DatePickerDay,
        selectableDates: ExpressiveSelectableDates, timeZone: TimeZone, locale: DatePickerLocale
    ) {
        self.init(
            month, range: range, selection: nil, today: today,
            selectableDates: selectableDates, timeZone: timeZone, locale: locale
        )
    }

    private init(
        _ month: DatePickerMonth, range: DatePickerRange?, selection: DatePickerDay?, today: DatePickerDay,
        selectableDates: ExpressiveSelectableDates, timeZone: TimeZone, locale: DatePickerLocale
    ) {
        self.month = month
        let leading = month.leadingCells(firstWeekday: locale.firstWeekday)
        let first = month.firstDay
        let isYearSelectable = selectableDates.allows(month.year)
        let spokenDates = locale.spokenDates(in: month)

        days = (0..<month.numberOfDays).map { index in
            let day = first + index
            let end: End? = range?.start == day ? .start : range?.end == day ? .end : nil
            return Day(
                day: day,
                number: locale.dayNumber(index + 1),
                cell: leading + index,
                isEnabled: isYearSelectable && selectableDates.allows(day, in: timeZone),
                isToday: day == today,
                isSelected: day == selection || end != nil,
                isInRange: range?.contains(day) ?? false,
                end: end,
                spokenDate: spokenDates[index]
            )
        }

        if let start = range?.start, let end = range?.end, start <= month.lastDay, end >= first {
            let isStart = start >= first
            let isEnd = end <= month.lastDay
            let from = isStart ? start.number - first.number : 0
            let to = isEnd ? end.number - first.number : month.numberOfDays - 1
            band = Band(cells: (leading + from)...(leading + to), isStart: isStart, isEnd: isEnd)
        } else {
            band = nil
        }
    }
}
