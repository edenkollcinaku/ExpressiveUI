import Combine
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveDatePickerStateTests: XCTestCase {
    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0) -> Date {
        DatePickerDay(year: year, month: month, day: day).date(in: .gmt).addingTimeInterval(Double(hour) * 3600)
    }

    private func today() -> DatePickerDay { .today(in: .gmt) }

    func testItOpensAtTheMonthOfTheSelection() {
        let state = ExpressiveDatePickerState(selection: date(2026, 8, 15, hour: 17), timeZone: .gmt)
        XCTAssertEqual(state.selection, date(2026, 8, 15), "the start of the day")
        XCTAssertEqual(state.displayedMonth, date(2026, 8, 1))
    }

    func testWithoutASelectionItOpensAtThisMonth() {
        let state = ExpressiveDatePickerState(timeZone: .gmt)
        XCTAssertNil(state.selection)
        XCTAssertEqual(state.month, today().month)
        let past = ExpressiveDatePickerState(yearRange: 1950...1960, timeZone: .gmt)
        XCTAssertEqual(past.month, DatePickerMonth(year: 1960, month: 12), "the nearest there is")
    }

    func testAMonthAskedForCountsForMoreThanTheSelection() {
        let state = ExpressiveDatePickerState(
            selection: date(2026, 8, 15), displayedMonth: date(2020, 2, 29), timeZone: .gmt
        )
        XCTAssertEqual(state.displayedMonth, date(2020, 2, 1))
    }

    func testADateOutsideTheYearsIsNone() {
        let state = ExpressiveDatePickerState(selection: date(1899, 12, 31), timeZone: .gmt)
        XCTAssertNil(state.selection)
        state.selection = date(2026, 8, 15)
        XCTAssertNotNil(state.selection)
        state.selection = date(2101, 1, 1)
        XCTAssertNil(state.selection)
    }

    func testChoosingADateLeavesTheMonthAsItIs() {
        let state = ExpressiveDatePickerState(selection: date(2026, 8, 15), timeZone: .gmt)
        state.selection = date(2027, 3, 9)
        XCTAssertEqual(state.displayedMonth, date(2026, 8, 1))
    }

    func testChangingTheModeGoesToTheMonthOfTheSelection() {
        let state = ExpressiveDatePickerState(selection: date(2026, 8, 15), timeZone: .gmt)
        state.selection = date(2027, 3, 9)
        state.displayMode = .input
        XCTAssertEqual(state.displayedMonth, date(2027, 3, 1))
        state.displayedMonth = date(2020, 1, 1)
        state.selection = nil
        state.displayMode = .calendar
        XCTAssertEqual(state.displayedMonth, date(2020, 1, 1), "without one it stays")
    }

    func testAMonthOutsideTheYearsIsNotShown() {
        let state = ExpressiveDatePickerState(selection: date(2026, 8, 15), timeZone: .gmt)
        state.displayedMonth = date(2101, 1, 1)
        XCTAssertEqual(state.displayedMonth, date(2026, 8, 1))
        state.displayedMonth = Date(timeIntervalSinceReferenceDate: .nan)
        XCTAssertEqual(state.displayedMonth, date(2026, 8, 1))
    }

    func testItTellsThoseWhoWatch() {
        let state = ExpressiveDatePickerState(timeZone: .gmt)
        var count = 0
        let watch = state.objectWillChange.sink { count += 1 }
        state.selection = date(2026, 8, 15)
        state.displayedMonth = date(2026, 8, 15)
        state.displayedMonth = date(2026, 8, 20)
        XCTAssertEqual(count, today().month == DatePickerMonth(year: 2026, month: 8) ? 1 : 2, "the same month is no change")
        watch.cancel()
    }

    // MARK: Ranges

    func testARange() {
        let state = ExpressiveDateRangePickerState(
            start: date(2026, 8, 15, hour: 9), end: date(2026, 8, 21, hour: 23), timeZone: .gmt
        )
        XCTAssertEqual(state.start, date(2026, 8, 15))
        XCTAssertEqual(state.end, date(2026, 8, 21))
        XCTAssertEqual(state.displayedMonth, date(2026, 8, 1))
        state.setSelection(start: date(2026, 9, 1), end: nil)
        XCTAssertEqual(state.start, date(2026, 9, 1))
        XCTAssertNil(state.end)
        state.setSelection(start: date(2026, 9, 2), end: date(2026, 9, 1))
        XCTAssertNil(state.start)
        XCTAssertNil(state.end)
        state.setSelection(start: nil, end: date(2026, 9, 1))
        XCTAssertNil(state.end, "an end needs a beginning")
    }

    func testChangingTheModeOfARangeGoesToItsBeginning() {
        let state = ExpressiveDateRangePickerState(timeZone: .gmt)
        state.setSelection(start: date(2030, 5, 5), end: date(2031, 5, 5))
        state.displayMode = .input
        XCTAssertEqual(state.displayedMonth, date(2030, 5, 1))
    }
}
