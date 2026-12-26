import XCTest
@testable import ExpressiveUI

@MainActor
final class DatePickerModelTests: XCTestCase {
    private func locale(_ identifier: String) -> DatePickerLocale {
        .model(for: Locale(identifier: identifier))
    }

    // MARK: Days

    func testDaysAreCountedLikeTheCalendarCountsThem() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        // Four centuries go through every kind of leap year.
        for number in stride(from: -200_000, through: 100_000, by: 97) {
            let day = DatePickerDay(number: number)
            let parts = calendar.dateComponents(
                [.year, .month, .day, .weekday], from: Date(timeIntervalSince1970: Double(number) * 86_400)
            )
            // The calendar goes back to the Julian one before 1582, which Compose's does not.
            guard number > -141_427 else { continue }
            XCTAssertEqual(day.components.year, parts.year)
            XCTAssertEqual(day.components.month, parts.month)
            XCTAssertEqual(day.components.day, parts.day)
            XCTAssertEqual(day.weekday % 7 + 1, parts.weekday, "Sunday is 1 there and 7 here")
        }
    }

    func testADayComesBackFromItsParts() {
        for number in stride(from: -800_000, through: 800_000, by: 131) {
            let parts = DatePickerDay(number: number).components
            XCTAssertEqual(DatePickerDay(year: parts.year, month: parts.month, day: parts.day).number, number)
        }
        XCTAssertEqual(DatePickerDay(year: 1970, month: 1, day: 1).number, 0)
        XCTAssertEqual(DatePickerDay(year: 1970, month: 1, day: 1).weekday, 4, "a Thursday")
    }

    func testMonthsHaveTheirLengths() {
        XCTAssertEqual((1...12).map { DatePickerMonth(year: 2026, month: $0).numberOfDays },
                       [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31])
        XCTAssertEqual([1900, 2000, 2024, 2100].map { DatePickerMonth(year: $0, month: 2).numberOfDays }, [28, 29, 29, 28])
        XCTAssertEqual(DatePickerMonth(year: 2026, month: 12).lastDay + 1, DatePickerDay(year: 2027, month: 1, day: 1))
    }

    func testMonthsAreNumberedFromTheFirstYear() {
        let years = 1900...2100
        XCTAssertEqual(DatePickerMonth(year: 1900, month: 1).index(in: years), 0)
        XCTAssertEqual(DatePickerMonth(year: 2026, month: 8).index(in: years), 1519)
        XCTAssertEqual(DatePickerMonth(index: 1519, in: years), DatePickerMonth(year: 2026, month: 8))
        XCTAssertEqual(DatePickerMonth.count(in: years), 2412)
        XCTAssertEqual(DatePickerMonth.count(in: 2026...2026), 12)
    }

    // MARK: Time zones

    func testADateGoesOutAsTheStartOfThatDayAndComesBackAsTheSameDay() throws {
        for name in ["Pacific/Kiritimati", "Pacific/Pago_Pago", "Europe/Berlin", "Asia/Kolkata", "GMT"] {
            let zone = try XCTUnwrap(TimeZone(identifier: name))
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = zone
            for number in stride(from: 0, through: 30_000, by: 211) {
                let day = DatePickerDay(number: number)
                let date = day.date(in: zone)
                XCTAssertEqual(calendar.startOfDay(for: date), date)
                XCTAssertEqual(DatePickerDay(date, in: zone), day, name)
                XCTAssertEqual(DatePickerDay(date.addingTimeInterval(82_000), in: zone), day, "late that evening")
            }
        }
    }

    func testADayWithoutAMidnightBeginsWhenItDoes() throws {
        // Beirut's clocks go forward at midnight.
        let zone = try XCTUnwrap(TimeZone(identifier: "Asia/Beirut"))
        let day = DatePickerDay(year: 2025, month: 3, day: 30)
        XCTAssertEqual(DatePickerDay(day.date(in: zone), in: zone), day)
        XCTAssertEqual(DatePickerDay(day.date(in: zone).addingTimeInterval(-1), in: zone), day + -1)
    }

    func testInGreenwichTheNumbersAreComposes() {
        XCTAssertEqual(DatePickerDay(year: 2026, month: 8, day: 15).date(in: .gmt).timeIntervalSince1970, 1_786_752_000)
    }

    func testWhatIsNotAMomentIsNoDay() {
        for seconds in [Double.nan, .infinity, -.infinity, 1e15] {
            XCTAssertNil(DatePickerDay(Date(timeIntervalSinceReferenceDate: seconds), in: .gmt))
        }
        XCTAssertNotNil(DatePickerDay(.distantPast, in: .gmt))
        XCTAssertNotNil(DatePickerDay(.distantFuture, in: .gmt))
    }

    // MARK: Languages

    func testAWeekBeginsWhereTheCountryBeginsIt() {
        XCTAssertEqual(locale("en_US").weekdays.map(\.initial), ["S", "M", "T", "W", "T", "F", "S"])
        XCTAssertEqual(locale("en_US").weekdays.first?.name, "Sunday")
        XCTAssertEqual(locale("de_DE").weekdays.map(\.initial), ["M", "D", "M", "D", "F", "S", "S"])
        XCTAssertEqual(locale("de_DE").weekdays.first?.name, "Montag")
        XCTAssertEqual(locale("ar_EG").firstWeekday, 6, "Saturday")
        // August 2026 begins on a Saturday.
        let month = DatePickerMonth(year: 2026, month: 8)
        XCTAssertEqual(month.leadingCells(firstWeekday: locale("en_US").firstWeekday), 6)
        XCTAssertEqual(month.leadingCells(firstWeekday: locale("de_DE").firstWeekday), 5)
        XCTAssertEqual(month.leadingCells(firstWeekday: locale("ar_EG").firstWeekday), 0)
    }

    func testDatesAreWrittenInTheLanguage() {
        let day = DatePickerDay(year: 2026, month: 8, day: 15)
        XCTAssertEqual(locale("en_US").date(day), "Aug 15, 2026")
        XCTAssertEqual(locale("en_US").title(of: day.month), "August 2026")
        XCTAssertEqual(locale("en_US").spokenDate(day), "Saturday, August 15, 2026")
        XCTAssertEqual(locale("de_DE").spokenDate(day), "Samstag, 15. August 2026")
        XCTAssertEqual(locale("es_ES").title(of: day.month), "Agosto de 2026", "it stands by itself, so with a capital")
        XCTAssertEqual(locale("en_US").spokenDates(in: day.month)[14], "Saturday, August 15, 2026")
        XCTAssertEqual(locale("en_US").spokenDates(in: day.month).count, 31)
    }

    func testDatesAreGregorianWhereTheCountrysOwnAreNot() {
        let month = DatePickerMonth(year: 2026, month: 8)
        XCTAssertTrue(locale("th_TH").title(of: month).contains("2026"), "not 2569")
        XCTAssertTrue(locale("ar_SA").title(of: month).contains("٢٠٢٦"))
        XCTAssertTrue(locale("fa_IR").title(of: month).contains("۲۰۲۶"))
    }

    func testNumbersAreInTheDigitsOfTheLanguage() {
        XCTAssertEqual(locale("ar_EG").dayNumber(15), "١٥")
        XCTAssertEqual(locale("ar_EG").year(2026), "٢٠٢٦")
        XCTAssertEqual(locale("en_US").year(2026), "2026", "and not 2,026")
    }

    func testAFormatterOfOnesOwn() {
        let model = DatePickerLocale.model(
            for: Locale(identifier: "en_US"), formatter: ExpressiveDatePickerFormatter(date: "yMMMEd")
        )
        XCTAssertEqual(model.date(DatePickerDay(year: 2026, month: 8, day: 15)), "Sat, Aug 15, 2026")
        let empty = DatePickerLocale.model(for: Locale(identifier: "en_US"), formatter: .init(month: "", date: "", spokenDate: ""))
        XCTAssertEqual(empty.date(DatePickerDay(year: 2026, month: 8, day: 15)), "Aug 15, 2026")
    }

    // MARK: Typing

    func testThePatternIsTheLanguagesOwnWrittenOut() {
        let patterns = [
            "M/d/yy": "MM/dd/yyyy", "dd/MM/y": "dd/MM/yyyy", "dd.MM.yy": "dd.MM.yyyy", "y. M. d.": "yyyy.MM.dd",
            "d.MM.yy 'г'.": "dd.MM.yyyy", "y-MM-dd": "yyyy-MM-dd", "d\u{200F}/M\u{200F}/y": "dd/MM/yyyy",
            "dd/My": "dd/MM/yyyy", "yy/M/d GGGGG": "yyyy/MM/dd",
        ]
        for (short, pattern) in patterns { XCTAssertEqual(DatePickerInputFormat(shortDate: short).pattern, pattern, short) }
        for nonsense in ["", "d", "M/d", "yMd", "///", "M/d/y/d"] {
            XCTAssertEqual(DatePickerInputFormat(shortDate: nonsense).pattern, "yyyy-MM-dd", nonsense)
        }
        XCTAssertEqual(locale("en_US").input.hint, "MM/DD/YYYY")
        XCTAssertEqual(locale("de_DE").input.hint, "DD.MM.YYYY")
    }

    func testEveryLanguageHasAPattern() {
        // One for each language, and not for each country it is spoken in.
        for identifier in Locale.availableIdentifiers where !identifier.contains("_") {
            let input = locale(identifier).input
            XCTAssertEqual(input.delimiterOffsets.count, 2, identifier)
            let day = DatePickerDay(year: 2026, month: 8, day: 15)
            XCTAssertEqual(
                input.day(from: locale(identifier).typed(day)), day,
                "what is written can be read back: \(identifier)"
            )
        }
    }

    func testADateIsTypedInTheDigitsOfTheLanguage() {
        let day = DatePickerDay(year: 2026, month: 8, day: 5)
        XCTAssertEqual(locale("en_US").typed(day), "08052026")
        XCTAssertEqual(locale("ar_EG").typed(day), "٠٥٠٨٢٠٢٦")
        XCTAssertEqual(locale("en_US").typed(DatePickerDay(year: 987, month: 1, day: 1)), "01010987")
    }

    func testWhatStandsBetweenComesWithTheDigitBeforeIt() {
        let american = DatePickerInputFormat(shortDate: "M/d/yy")
        XCTAssertEqual(["", "0", "08", "081", "0815", "08152", "08152026"].map(american.write),
                       ["", "0", "08/", "08/1", "08/15/", "08/15/2", "08/15/2026"])
        let japanese = DatePickerInputFormat(shortDate: "y/MM/dd")
        XCTAssertEqual(["202", "2026", "202608", "20260815"].map(japanese.write), ["202", "2026/", "2026/08/", "2026/08/15"])
    }

    func testDigitsThatAreNoDate() {
        let american = DatePickerInputFormat(shortDate: "M/d/yy")
        XCTAssertEqual(american.day(from: "08152026"), DatePickerDay(year: 2026, month: 8, day: 15))
        XCTAssertEqual(american.day(from: "٠٨١٥٢٠٢٦"), DatePickerDay(year: 2026, month: 8, day: 15))
        for digits in ["", "0815202", "081520266", "13152026", "00152026", "08002026", "08322026", "02292026", "abcdefgh", "½8152026"] {
            XCTAssertNil(american.day(from: digits), digits)
        }
        XCTAssertNotNil(american.day(from: "02292028"), "a leap year")
    }

    private func type(_ text: String, over digits: String) -> String {
        DatePickerEntry(digits: digits).typing(text, format: DatePickerInputFormat(shortDate: "M/d/yy")).digits
    }

    func testTyping() {
        XCTAssertEqual(type("0", over: ""), "0")
        XCTAssertEqual(type("08/1", over: "08"), "081")
        XCTAssertEqual(type("08/x", over: "08"), "08", "a letter is not taken")
        XCTAssertEqual(type("08/15/20266", over: "08152026"), "08152026", "nor a ninth digit")
        XCTAssertEqual(type("8/15/2026", over: "08152026"), "8152026", "a digit deleted at the front")
        XCTAssertEqual(type("08/15/2026", over: ""), "08152026", "pasted whole")
        XCTAssertEqual(type("", over: "08152026"), "", "cleared")
    }

    func testDeletingWhatStandsBetweenDeletesTheDigitBeforeIt() {
        XCTAssertEqual(type("08", over: "08"), "0")
        XCTAssertEqual(type("08/15", over: "0815"), "081")
        XCTAssertEqual(type("0815/2026", over: "08152026"), "0152026", "in the middle too")
        XCTAssertEqual(type("0", over: "0"), "0", "nothing was deleted")
    }

    func testTheCaretStaysBehindTheDigitItWasBehind() {
        XCTAssertEqual(DatePickerTyping.caret(2, in: "08", for: "08/"), 3, "at the end it stays at the end")
        XCTAssertEqual(DatePickerTyping.caret(2, in: "0912/202", for: "09/12/202"), 2)
        XCTAssertEqual(DatePickerTyping.caret(3, in: "08/5/2026", for: "08/52/026"), 3, "the 1 was deleted")
        XCTAssertEqual(DatePickerTyping.caret(2, in: "0815/2026", for: "01/52/026"), 1, "the stroke, and the 8 with it")
        XCTAssertEqual(DatePickerTyping.caret(1, in: "908/15/2026", for: "08/15/2026"), 0, "a ninth digit is not taken")
        XCTAssertEqual(DatePickerTyping.caret(0, in: "8/15/2026", for: "81/52/026"), 0)
        XCTAssertEqual(DatePickerTyping.caret(0, in: "", for: ""), 0)
    }

    // MARK: A month

    private func month(
        _ month: DatePickerMonth, range: DatePickerRange = .none, today: DatePickerDay = DatePickerDay(number: 0),
        selectable: ExpressiveSelectableDates = .all
    ) -> DatePickerMonthModel {
        DatePickerMonthModel(
            month, range: range, today: today, selectableDates: selectable, timeZone: .gmt, locale: locale("en_US")
        )
    }

    func testAMonthOfDays() {
        let august = DatePickerMonth(year: 2026, month: 8)
        let model = DatePickerMonthModel(
            august, selection: august.firstDay + 14, today: august.firstDay + 2,
            selectableDates: .all, timeZone: .gmt, locale: locale("en_US")
        )
        XCTAssertEqual(model.days.count, 31)
        XCTAssertEqual(model.days.first?.cell, 6)
        XCTAssertEqual(model.days.last?.cell, 36, "six weeks")
        XCTAssertEqual(model.days.filter(\.isSelected).map(\.number), ["15"])
        XCTAssertEqual(model.days.filter(\.isToday).map(\.number), ["3"])
        XCTAssertTrue(model.days.allSatisfy(\.isEnabled))
        XCTAssertNil(model.band)
        XCTAssertNil(model.days[14].end)
    }

    func testNoMonthNeedsASeventhWeek() {
        for index in 0..<DatePickerMonth.count(in: 1900...2100) {
            let month = DatePickerMonth(index: index, in: 1900...2100)
            for first in 1...7 {
                XCTAssertLessThanOrEqual(month.leadingCells(firstWeekday: first) + month.numberOfDays, 42)
            }
        }
    }

    func testDaysThatMayNotBeChosen() {
        var asked: [Date] = []
        let selectable = ExpressiveSelectableDates(
            date: { asked.append($0); return $0.timeIntervalSince1970 >= 1_786_752_000 }, year: { $0 != 2025 }
        )
        let august = month(DatePickerMonth(year: 2026, month: 8), selectable: selectable)
        XCTAssertEqual(august.days.first(where: \.isEnabled)?.number, "15")
        XCTAssertEqual(asked.first, DatePickerDay(year: 2026, month: 8, day: 1).date(in: .gmt), "it is handed midnights")
        XCTAssertFalse(month(DatePickerMonth(year: 2025, month: 8), selectable: selectable).days.contains(where: \.isEnabled))
    }

    // MARK: Keys

    func testTheArrowKeysGoFromDayToDay() {
        typealias Direction = DatePickerDayKeys.Direction
        func go(
            _ direction: Direction, from day: DatePickerDay, isRightToLeft: Bool = false,
            isSelectable: @escaping (DatePickerDay) -> Bool = { _ in true }
        ) -> Direction.Destination {
            direction.destination(from: day, isRightToLeft: isRightToLeft, years: 2026...2026, isSelectable: isSelectable)
        }
        let last = DatePickerDay(year: 2026, month: 8, day: 31)
        XCTAssertEqual(go(.right, from: last), .day(last + 1), "on into September")
        XCTAssertEqual(go(.right, from: last, isRightToLeft: true), .day(last + -1))
        XCTAssertEqual(go(.left, from: last, isRightToLeft: true), .day(last + 1))
        XCTAssertEqual(go(.up, from: last, isRightToLeft: true), .day(last + -7))
        XCTAssertEqual(go(.down, from: last), .elsewhere, "to what is under the days")
        XCTAssertEqual(go(.right, from: last, isSelectable: { $0.weekday < 6 && $0.components.day != 1 }), .day(last + 2))
        XCTAssertEqual(go(.right, from: last, isSelectable: { $0 <= last }), .nowhere)
        XCTAssertEqual(go(.right, from: DatePickerDay(year: 2026, month: 12, day: 31)), .nowhere, "the last there is")
    }

    // MARK: Ranges

    private let first = DatePickerDay(year: 2026, month: 8, day: 12)
    private let last = DatePickerDay(year: 2026, month: 10, day: 6)

    func testTheFirstTapBeginsARangeAndTheSecondEndsIt() {
        var range = DatePickerRange.none.tapping(first)
        XCTAssertEqual(range, DatePickerRange(start: first))
        range = range.tapping(last)
        XCTAssertEqual(range, DatePickerRange(start: first, end: last))
        range = range.tapping(first + 1)
        XCTAssertEqual(range, DatePickerRange(start: first + 1), "a third begins again")
        XCTAssertEqual(range.tapping(first), DatePickerRange(start: first), "so does an earlier one")
        XCTAssertEqual(range.tapping(first + 1), DatePickerRange(start: first + 1, end: first + 1), "one day is a range")
    }

    func testTwoDatesThatAreNoRange() {
        let years = 2000...2030
        XCTAssertEqual(DatePickerRange(start: first, end: last, in: years), DatePickerRange(start: first, end: last))
        XCTAssertEqual(DatePickerRange(start: last, end: first, in: years), .none)
        XCTAssertEqual(DatePickerRange(start: nil, end: last, in: years), .none)
        XCTAssertEqual(DatePickerRange(start: first, end: last, in: 2027...2030), .none)
        let far = DatePickerDay(year: 2040, month: 1, day: 1)
        XCTAssertEqual(DatePickerRange(start: first, end: far, in: years), DatePickerRange(start: first))
    }

    func testTheBandThroughThreeMonths() {
        let range = DatePickerRange(start: first, end: last)
        let august = month(DatePickerMonth(year: 2026, month: 8), range: range).band
        XCTAssertEqual(august, .init(cells: 17...36, isStart: true, isEnd: false))
        let september = month(DatePickerMonth(year: 2026, month: 9), range: range).band
        XCTAssertEqual(september, .init(cells: 2...31, isStart: false, isEnd: false))
        let october = month(DatePickerMonth(year: 2026, month: 10), range: range).band
        XCTAssertEqual(october, .init(cells: 4...9, isStart: false, isEnd: true))
        XCTAssertNil(month(DatePickerMonth(year: 2026, month: 7), range: range).band)
        XCTAssertNil(month(DatePickerMonth(year: 2026, month: 11), range: range).band)
        XCTAssertNil(month(DatePickerMonth(year: 2026, month: 8), range: DatePickerRange(start: first)).band)
    }

    func testTheDaysOfARange() {
        let model = month(DatePickerMonth(year: 2026, month: 8), range: DatePickerRange(start: first, end: first + 2))
        XCTAssertEqual(model.days.filter(\.isInRange).map(\.number), ["12", "13", "14"])
        XCTAssertEqual(model.days.filter(\.isSelected).map(\.number), ["12", "14"])
        XCTAssertEqual(model.days[11].end, .start)
        XCTAssertEqual(model.days[13].end, .end)
    }

    // MARK: Typed ranges

    func testTypedDatesAreARangeOnlyTheRightWayRound() {
        typealias Input = DateRangePickerInput
        XCTAssertEqual(Input.range(start: first, end: last, edited: .end).range, DatePickerRange(start: first, end: last))
        XCTAssertEqual(Input.range(start: first, end: nil, edited: .end).range, DatePickerRange(start: first))
        XCTAssertEqual(Input.range(start: nil, end: last, edited: .start).range, .none)
        XCTAssertEqual(Input.range(start: nil, end: nil, edited: .start).range, .none)
        XCTAssertEqual(Input.range(start: first, end: first, edited: .end).range, DatePickerRange(start: first, end: first))

        let badEnd = Input.range(start: last, end: first, edited: .end)
        XCTAssertEqual(badEnd.range, DatePickerRange(start: last), "the last day does not count")
        XCTAssertTrue(badEnd.isReversed)
        let badStart = Input.range(start: last, end: first, edited: .start)
        XCTAssertEqual(badStart.range, .none, "and without a first day there is none")
        XCTAssertTrue(badStart.isReversed)
    }

    // MARK: Geometry

    func testTheColumnsAreEvenlySpread() {
        let columns = DatePickerColumns(width: 378)
        XCTAssertEqual(columns.cell, 48)
        XCTAssertEqual(columns.gap, 5.25)
        XCTAssertEqual(columns.leading(of: 0), 5.25)
        XCTAssertEqual(columns.leading(of: 6) + 48, 378 - 5.25, accuracy: 0.001)
        // The width of a dialog.
        XCTAssertEqual(DatePickerColumns(width: 336).gap, 0)
        let narrow = DatePickerColumns(width: 280)
        XCTAssertEqual(narrow.cell, 40, "they move together rather than lose the last")
        XCTAssertEqual(narrow.leading(of: 6) + narrow.cell, 280, accuracy: 0.001)
        for width in [CGFloat.nan, .infinity, -10, 0] {
            XCTAssertEqual(DatePickerColumns(width: width).cell, 0)
            XCTAssertEqual(DatePickerColumns(width: width).gap, 0)
        }
    }

    func testTheBandGoesFromTheMiddleOfOneDayToTheMiddleOfTheOther() {
        let columns = DatePickerColumns(width: 378)
        let oneRow = columns.band(.init(cells: 8...12, isStart: true, isEnd: true))
        XCTAssertEqual(oneRow, [CGRect(x: 54 + 3 + 24, y: 52, width: 4 * 54, height: 40)])

        let rows = columns.band(.init(cells: 17...36, isStart: true, isEnd: false))
        XCTAssertEqual(rows.count, 4)
        XCTAssertEqual(rows[0], CGRect(x: 3 * 54 + 27, y: 100, width: 378 - 189, height: 40))
        XCTAssertEqual(rows[1], CGRect(x: 0, y: 148, width: 378, height: 40), "a whole week, to the edges")
        XCTAssertEqual(rows[3], CGRect(x: 0, y: 244, width: 54 + 3 + 48, height: 40), "on into the next month")

        let oneDay = columns.band(.init(cells: 10...10, isStart: true, isEnd: true))
        XCTAssertEqual(oneDay.map(\.width), [0], "a range of one day is only its circle")
    }

    // MARK: Paging

    func testTheMonthOnShowIsTheOneAtTheLeadingEdge() {
        XCTAssertEqual(DatePickerPager.firstVisible(CarouselPosition(item: 5, fraction: 0), width: 378), 5)
        XCTAssertEqual(DatePickerPager.firstVisible(CarouselPosition(item: 5, fraction: 0.4), width: 378), 5)
        XCTAssertEqual(DatePickerPager.firstVisible(CarouselPosition(item: 6, fraction: -0.3), width: 378), 5)
        XCTAssertEqual(DatePickerPager.firstVisible(CarouselPosition(item: 6, fraction: -0.0001), width: 378), 6)
    }

    /// A pager on a clock the test turns by hand.
    private func pager(at index: Int, of count: Int = 24, _ body: (DatePickerPager, (TimeInterval) -> Void) -> Void) {
        var time: TimeInterval = 100
        let pager = DatePickerPager(index: index, count: count, now: { time })
        pager.scroller.fling = .singleAdvance(spring: ExpressiveMotionScheme.expressive.defaultEffectsSpring)
        pager.scroller.layOut(DatePickerPager.metrics(width: 378, count: count))
        body(pager) { seconds in
            let end = time + seconds
            while time < end {
                time += 1 / 120
                pager.scroller.advance(to: time)
            }
        }
    }

    func testAFlingGoesToTheNextMonthAtMost() {
        pager(at: 5) { pager, run in
            var turned: [Int] = []
            pager.onTurn = { turned.append($0) }
            pager.scroller.beginDrag()
            pager.scroller.drag(by: 100)
            pager.scroller.endDrag(velocity: 7000)
            run(1)
            XCTAssertEqual(pager.index, 6)
            pager.scroller.beginDrag()
            pager.scroller.drag(by: -100)
            XCTAssertEqual(pager.index, 5, "going back it is the other month as soon as any of it shows")
            pager.scroller.endDrag(velocity: -7000)
            run(1)
            XCTAssertEqual(turned, [6, 5])
        }
    }

    func testASlowFingerLeavesTheNearestMonth() {
        pager(at: 5) { pager, run in
            for (distance, month) in [(180.0, 5), (200, 6), (-180, 6), (-200, 5)] {
                pager.scroller.beginDrag()
                pager.scroller.drag(by: distance)
                pager.scroller.endDrag(velocity: 0)
                run(1)
                XCTAssertEqual(pager.index, month, "\(distance)")
            }
            // Caught on its way to the next month, and helped along a little.
            pager.turn(by: 1)
            run(0.06)
            pager.scroller.beginDrag()
            let caught = pager.scroller.offset(in: pager.scroller.metrics)
            pager.scroller.drag(by: 6 * 378 - 90 - caught)
            pager.scroller.endDrag(velocity: 0)
            run(1)
            XCTAssertEqual(pager.index, 6)
        }
    }

    func testTheArrowsEndWithTheMonths() {
        pager(at: 1, of: 3) { pager, run in
            XCTAssertTrue(pager.canGoBack && pager.canGoForward)
            pager.turn(by: 1)
            run(0.05)
            XCTAssertTrue(pager.canGoForward, "the last month is not at the edge yet")
            run(1)
            XCTAssertFalse(pager.canGoForward)
            pager.turn(by: -1)
            run(1)
            pager.turn(by: -1)
            run(0.05)
            XCTAssertFalse(pager.canGoBack, "the first one is in view")
        }
    }

    func testTheYearsBeginOneRowBeforeTheOneOnShow() {
        XCTAssertEqual(DatePickerYearGrid.firstYear(showing: 2026, in: 1900...2100), 2023)
        XCTAssertEqual(DatePickerYearGrid.firstYear(showing: 2027, in: 1900...2100), 2023)
        XCTAssertEqual(DatePickerYearGrid.firstYear(showing: 1901, in: 1900...2100), 1900)
        XCTAssertEqual(DatePickerYearGrid.firstYear(showing: 2026, in: 2026...2026), 2026)
    }
}
