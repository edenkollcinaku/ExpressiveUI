// The pattern a date is typed in is ported from datePatternAsInputFormat in Compose's CalendarModel.kt.

import Foundation

/// How the dates in a picker are written: templates for `DateFormatter`, which puts the parts of each in
/// the order and with the punctuation of the reader's language. Compose's `DatePickerFormatter`.
///
/// ```swift
/// ExpressiveDatePicker(selection: $date, formatter: .init(date: "yMMMEd"))
/// ```
///
/// The dates are always Gregorian, like the calendar they are taken from.
public struct ExpressiveDatePickerFormatter: Hashable, Sendable {
    /// Over a month of days, and on the button that opens the years. `yearSelectionSkeleton`.
    public var month: String
    /// The date in the headline. `selectedDateSkeleton`.
    public var date: String
    /// A date as VoiceOver reads it. `selectedDateDescriptionSkeleton`.
    public var spokenDate: String

    public init(month: String = "yMMMM", date: String = "yMMMd", spokenDate: String = "yMMMMEEEEd") {
        self.month = month
        self.date = date
        self.spokenDate = spokenDate
    }
}

/// The names, the numbers and the customs of one language, as far as a date picker needs them.
/// `CalendarModel`, without the arithmetic, which is ``DatePickerDay``'s.
///
/// Formatters are slow to make and a month has 31 dates to read out, so one of these is kept for each
/// language that has been asked for.
final class DatePickerLocale {
    struct Weekday: Hashable {
        /// Monday is 1 and Sunday 7.
        let number: Int
        let name: String
        /// One letter, or as few as the language does with.
        let initial: String
    }

    let locale: Locale
    /// The day a week starts on, Monday being 1. `firstDayOfWeek`.
    let firstWeekday: Int
    /// In the order of their columns.
    let weekdays: [Weekday]
    let input: DatePickerInputFormat

    private let monthFormatter: DateFormatter
    private let dateFormatter: DateFormatter
    private let spokenDateFormatter: DateFormatter
    private let numbers = NumberFormatter()
    private let dayNumbers: [String]
    private var spokenDates: [DatePickerMonth: [String]] = [:]

    private init(_ locale: Locale, formatter: ExpressiveDatePickerFormatter) {
        self.locale = locale

        // A picker is a Gregorian calendar wherever it is, as in Compose, so the dates written over it
        // have to be Gregorian too. Left to itself a formatter uses the calendar of the country.
        var parts = Locale.Components(locale: locale)
        parts.calendar = .gregorian
        let gregorian = Locale(components: parts)
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = gregorian
        // The days are counted from midnight in Greenwich, so that is where they are written down.
        calendar.timeZone = .gmt

        func written(_ template: String, or fallback: String) -> DateFormatter {
            let formatter = DateFormatter()
            formatter.locale = gregorian
            formatter.calendar = calendar
            formatter.timeZone = calendar.timeZone
            formatter.setLocalizedDateFormatFromTemplate(template.isEmpty ? fallback : template)
            // Each stands by itself, and some languages give such a date a capital letter.
            formatter.formattingContext = .standalone
            return formatter
        }
        monthFormatter = written(formatter.month, or: "yMMMM")
        dateFormatter = written(formatter.date, or: "yMMMd")
        spokenDateFormatter = written(formatter.spokenDate, or: "yMMMMEEEEd")

        let short = written("yMd", or: "yMd")
        short.dateStyle = .short
        short.timeStyle = .none
        input = DatePickerInputFormat(shortDate: short.dateFormat ?? "")

        numbers.locale = gregorian
        // 2026, not 2,026.
        numbers.usesGroupingSeparator = false
        dayNumbers = (1...31).map { [numbers] in numbers.string(from: $0 as NSNumber) ?? String($0) }

        let first = Self.number(of: locale.firstDayOfWeek)
        firstWeekday = first
        // `Calendar` starts them with Sunday whatever the country does.
        let names = calendar.standaloneWeekdaySymbols
        let initials = calendar.veryShortStandaloneWeekdaySymbols
        weekdays = (0..<7).map { column in
            let number = (first - 1 + column) % 7 + 1
            return Weekday(number: number, name: names[number % 7], initial: initials[number % 7])
        }
    }

    private static func number(of weekday: Locale.Weekday) -> Int {
        switch weekday {
        case .monday: return 1
        case .tuesday: return 2
        case .wednesday: return 3
        case .thursday: return 4
        case .friday: return 5
        case .saturday: return 6
        case .sunday: return 7
        @unknown default: return 1
        }
    }

    // MARK: Kept ones

    private struct Key: Hashable {
        let locale: Locale
        let formatter: ExpressiveDatePickerFormatter
    }

    @MainActor private static var kept: [Key: DatePickerLocale] = [:]

    @MainActor
    static func model(for locale: Locale, formatter: ExpressiveDatePickerFormatter = .init()) -> DatePickerLocale {
        let key = Key(locale: locale, formatter: formatter)
        if let model = kept[key] { return model }
        let model = DatePickerLocale(locale, formatter: formatter)
        // An app has one language, and a preview of it in others a handful.
        if kept.count >= 8 { kept.removeAll() }
        kept[key] = model
        return model
    }

    // MARK: Writing

    private func moment(_ day: DatePickerDay) -> Date { Date(timeIntervalSince1970: Double(day.number) * 86_400) }

    func title(of month: DatePickerMonth) -> String { monthFormatter.string(from: moment(month.firstDay)) }
    func date(_ day: DatePickerDay) -> String { dateFormatter.string(from: moment(day)) }
    func spokenDate(_ day: DatePickerDay) -> String { spokenDateFormatter.string(from: moment(day)) }

    /// Every date of a month as it is read out, the first of them at 0.
    func spokenDates(in month: DatePickerMonth) -> [String] {
        if let dates = spokenDates[month] { return dates }
        let first = month.firstDay
        let dates = (0..<month.numberOfDays).map { spokenDate(first + $0) }
        if spokenDates.count >= 24 { spokenDates.removeAll() }
        spokenDates[month] = dates
        return dates
    }

    /// The number of a day in the reader's own digits. `toLocalString`.
    func dayNumber(_ day: Int) -> String { dayNumbers[day - 1] }
    func year(_ year: Int) -> String { numbers.string(from: year as NSNumber) ?? String(year) }

    /// The digits that would have been typed for a date.
    ///
    /// Put together here, because a formatter writes the month in Roman numerals where that is the custom.
    func typed(_ day: DatePickerDay) -> String {
        let parts = day.components
        let digits = input.parts.map { part -> String in
            switch part {
            case .year: return String(format: "%04d", parts.year)
            case .month: return String(format: "%02d", parts.month)
            case .day: return String(format: "%02d", parts.day)
            }
        }
        return String(digits.joined().map { digit in year(digit.wholeNumberValue ?? 0).first ?? digit })
    }
}

/// The order a date is typed in, and what stands between its parts. `DateInputFormat`.
struct DatePickerInputFormat: Equatable {
    enum Part { case year, month, day }

    /// Two digits for the day, two for the month and four for the year, like `MM/dd/yyyy`.
    let pattern: String
    /// The pattern without what stands between.
    let parts: [Part]
    let delimiter: Character
    /// How many digits come before the first delimiter, and before the second.
    let delimiterOffsets: [Int]

    /// Eight digits, whichever way round they go.
    static let length = 8

    /// - Parameter shortDate: how the language writes a short date. `datePatternAsInputFormat`.
    init(shortDate: String) {
        self = DatePickerInputFormat(cleaned: Self.pattern(from: shortDate)) ?? .iso
    }

    private static let iso = DatePickerInputFormat(cleaned: "yyyy-MM-dd")!

    private init?(cleaned: String) {
        var parts: [Part] = []
        var offsets: [Int] = []
        var digits = 0
        for (index, group) in cleaned.split(whereSeparator: { "/-.".contains($0) }).enumerated() {
            if index > 0 { offsets.append(digits) }
            switch group {
            case "yyyy": parts.append(.year)
            case "MM": parts.append(.month)
            case "dd": parts.append(.day)
            default: return nil
            }
            digits += group.count
        }
        guard digits == Self.length, Set(parts).count == 3, let delimiter = cleaned.first(where: { "/-.".contains($0) })
        else { return nil }
        pattern = cleaned
        self.parts = parts
        self.delimiter = delimiter
        delimiterOffsets = offsets
    }

    private static func pattern(from shortDate: String) -> String {
        // Digits run on in some languages with nothing between the parts but a mark that is thrown away.
        var pattern = ""
        for character in shortDate where "dMy/-.".contains(character) {
            // One letter for each part is enough to tell them apart, and they are written out below.
            if character.isLetter, pattern.last == character { continue }
            pattern.append(character)
        }
        pattern = pattern.replacingOccurrences(of: "My", with: "M/y")
            .replacingOccurrences(of: "d", with: "dd")
            .replacingOccurrences(of: "M", with: "MM")
            .replacingOccurrences(of: "y", with: "yyyy")
        while let last = pattern.last, !last.isLetter { pattern.removeLast() }
        return pattern
    }

    /// The pattern as the reader sees it in the field: `MM/DD/YYYY`.
    var hint: String { pattern.uppercased() }

    /// Up to eight digits with what stands between them, which comes as soon as the part before it is
    /// complete. `DateVisualTransformation`.
    func write(_ digits: String) -> String {
        var text = ""
        for (index, digit) in digits.enumerated() {
            text.append(digit)
            if delimiterOffsets.contains(index + 1) { text.append(delimiter) }
        }
        return text
    }

    /// The day eight digits stand for, or nil for one there is no such day as.
    ///
    /// Digits of any script are read, whatever the language of the picker is.
    func day(from digits: String) -> DatePickerDay? {
        let values = digits.compactMap(\.wholeNumberValue)
        guard values.count == Self.length, values.count == digits.count, values.allSatisfy({ $0 < 10 }) else { return nil }
        var rest = values[...]
        var year = 0, month = 0, day = 0
        for part in parts {
            let count = part == .year ? 4 : 2
            let number = rest.prefix(count).reduce(0) { $0 * 10 + $1 }
            rest = rest.dropFirst(count)
            switch part {
            case .year: year = number
            case .month: month = number
            case .day: day = number
            }
        }
        guard (1...12).contains(month), day >= 1, day <= DatePickerMonth(year: year, month: month).numberOfDays else { return nil }
        return DatePickerDay(year: year, month: month, day: day)
    }
}
