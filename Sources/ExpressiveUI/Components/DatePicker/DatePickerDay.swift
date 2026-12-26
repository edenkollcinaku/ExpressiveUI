import Foundation

/// A day, with no time to it and no time zone. What `java.time.LocalDate` and `CalendarDate` are to
/// Compose's date pickers.
///
/// Everything in a picker is worked out in these, and a `Date` is only made of one on the way out. A
/// `Date` is a moment, and which day that is depends on where you ask, which is how a picker comes to
/// hand back the day before the one that was tapped.
struct DatePickerDay: Hashable, Comparable, Sendable {
    /// Days since 1 January 1970, which the Gregorian calendar is counted out from in both directions.
    let number: Int

    init(number: Int) { self.number = number }

    /// - Parameters:
    ///   - month: 1 to 12.
    ///   - day: 1 to the length of the month.
    init(year: Int, month: Int, day: Int) {
        // March is the first month here, which puts the leap day at the end of the year where it
        // changes nothing that comes before it.
        let shifted = month <= 2 ? year - 1 : year
        let era = (shifted >= 0 ? shifted : shifted - 399) / 400
        let yearOfEra = shifted - era * 400
        let dayOfYear = (153 * ((month + 9) % 12) + 2) / 5 + day - 1
        let dayOfEra = yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear
        number = era * 146_097 + dayOfEra - 719_468
    }

    var components: (year: Int, month: Int, day: Int) {
        let shifted = number + 719_468
        let era = (shifted >= 0 ? shifted : shifted - 146_096) / 146_097
        let dayOfEra = shifted - era * 146_097
        let yearOfEra = (dayOfEra - dayOfEra / 1460 + dayOfEra / 36_524 - dayOfEra / 146_096) / 365
        let dayOfYear = dayOfEra - (365 * yearOfEra + yearOfEra / 4 - yearOfEra / 100)
        let monthFromMarch = (5 * dayOfYear + 2) / 153
        let month = monthFromMarch < 10 ? monthFromMarch + 3 : monthFromMarch - 9
        return (
            year: yearOfEra + era * 400 + (month <= 2 ? 1 : 0),
            month: month,
            day: dayOfYear - (153 * monthFromMarch + 2) / 5 + 1
        )
    }

    var year: Int { components.year }
    var month: DatePickerMonth {
        let components = components
        return DatePickerMonth(year: components.year, month: components.month)
    }

    /// Monday is 1 and Sunday 7, as in ISO 8601.
    var weekday: Int {
        // 1 January 1970 was a Thursday.
        let days = (number + 3) % 7
        return (days < 0 ? days + 7 : days) + 1
    }

    static func < (left: DatePickerDay, right: DatePickerDay) -> Bool { left.number < right.number }
    static func + (day: DatePickerDay, days: Int) -> DatePickerDay { DatePickerDay(number: day.number + days) }

    // MARK: Dates

    /// The day it is in `timeZone` at that moment. Nil for something that is not a moment at all.
    init?(_ date: Date, in timeZone: TimeZone) {
        // Some 30,000 years to either side, which is further than `Calendar` can be trusted.
        guard abs(date.timeIntervalSinceReferenceDate) < 1e12 else { return nil }
        let parts = Self.calendar(in: timeZone).dateComponents([.era, .year, .month, .day], from: date)
        guard let year = parts.year, let month = parts.month, let day = parts.day else { return nil }
        self.init(year: parts.era == 0 ? 1 - year : year, month: month, day: day)
    }

    /// The first moment of the day in `timeZone`. Midnight, but for the few days that begin at one
    /// o'clock because the clocks went forward.
    func date(in timeZone: TimeZone) -> Date {
        let calendar = Self.calendar(in: timeZone)
        let parts = components
        let noon = calendar.date(from: DateComponents(year: parts.year, month: parts.month, day: parts.day, hour: 12))
        return calendar.startOfDay(for: noon ?? Date(timeIntervalSince1970: Double(number) * 86_400))
    }

    private static func calendar(in timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }
}

/// A month of a year. `CalendarMonth`.
struct DatePickerMonth: Hashable, Comparable, Sendable {
    let year: Int
    /// 1 to 12.
    let month: Int

    init(year: Int, month: Int) {
        self.year = year
        self.month = month
    }

    /// The month that is `index` months after the January the years begin with.
    init(index: Int, in years: ClosedRange<Int>) {
        self.init(year: years.lowerBound + index / 12, month: index % 12 + 1)
    }

    /// How many months after that January this one is. `indexIn`.
    func index(in years: ClosedRange<Int>) -> Int { (year - years.lowerBound) * 12 + month - 1 }

    /// `numberOfMonthsInRange`.
    static func count(in years: ClosedRange<Int>) -> Int { years.count * 12 }

    var firstDay: DatePickerDay { DatePickerDay(year: year, month: month, day: 1) }
    var lastDay: DatePickerDay { firstDay + (numberOfDays - 1) }

    var numberOfDays: Int {
        switch month {
        case 2: return (year % 4 == 0 && year % 100 != 0) || year % 400 == 0 ? 29 : 28
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }

    /// How many cells of the first week are empty. `daysFromStartOfWeekToFirstOfMonth`.
    func leadingCells(firstWeekday: Int) -> Int { (firstDay.weekday - firstWeekday + 7) % 7 }

    /// The month, or the nearest there is in `years`.
    func clamped(to years: ClosedRange<Int>) -> DatePickerMonth {
        if year < years.lowerBound { return DatePickerMonth(year: years.lowerBound, month: 1) }
        if year > years.upperBound { return DatePickerMonth(year: years.upperBound, month: 12) }
        return self
    }

    static func < (left: DatePickerMonth, right: DatePickerMonth) -> Bool {
        (left.year, left.month) < (right.year, right.month)
    }
}
