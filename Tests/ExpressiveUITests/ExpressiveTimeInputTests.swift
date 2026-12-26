import SwiftUI
import XCTest
@testable import ExpressiveUI

/// Typing a time, against `TimeInputTransformation`.
final class ExpressiveTimeInputTests: XCTestCase {
    private func hour(
        _ old: String, _ new: String, is24Hour: Bool = false, isPM: Bool = false
    ) -> TimeInputEdit {
        TimeInputEdit(from: old, to: new, in: .hour, is24Hour: is24Hour, isPM: isPM)
    }

    private func minute(_ old: String, _ new: String) -> TimeInputEdit {
        TimeInputEdit(from: old, to: new, in: .minute, is24Hour: false, isPM: false)
    }

    func testAThirdDigitStartsAgain() {
        // In front of the two, between them and behind them.
        XCTAssertEqual(minute("30", "430").text, "4")
        XCTAssertEqual(minute("30", "340").text, "4")
        XCTAssertEqual(minute("30", "304").text, "4")
        XCTAssertEqual(minute("30", "304").value, 4)
        XCTAssertEqual(minute("33", "333").text, "3")
        XCTAssertEqual(hour("10", "210").value, 2)
        XCTAssertTrue(hour("10", "210").isComplete)
    }

    func testWhatIsNoNumberIsLeftOut() {
        XCTAssertEqual(minute("3", "3a").text, "3")
        XCTAssertNil(minute("30", "3-0").value)
        XCTAssertFalse(minute("30", "3-0").isRejected)
        XCTAssertEqual(minute("30", " ").text, "30")
        XCTAssertEqual(minute("30", "½").text, "30")
    }

    func testTooMuchAtOnceIsRejected() {
        XCTAssertEqual(minute("3", "3456").text, "3")
        XCTAssertTrue(minute("3", "3456").isRejected)
        XCTAssertNil(minute("3", "3456").value)
        // Three digits where there were two, but not by adding one.
        XCTAssertTrue(minute("30", "415").isRejected)
    }

    func testAnEmptyFieldIsMidnightOrNoon() {
        XCTAssertEqual(hour("5", "").value, 0)
        XCTAssertEqual(hour("5", "", isPM: true).value, 12)
        XCTAssertEqual(hour("5", "", is24Hour: true, isPM: true).value, 0)
        XCTAssertEqual(minute("5", "").value, 0)
        XCTAssertFalse(hour("5", "").isComplete)
        XCTAssertEqual(hour("5", "").text, "")
    }

    func testTheTwelveHoursOfEachHalf() {
        XCTAssertEqual(hour("1", "12").value, 0)
        XCTAssertEqual(hour("1", "12", isPM: true).value, 12)
        XCTAssertEqual(hour("", "7", isPM: true).value, 19)
        XCTAssertEqual(hour("", "7").value, 7)
        XCTAssertEqual(hour("1", "17", is24Hour: true).value, 17)
        // Taken as typed, to be shown to be wrong.
        XCTAssertEqual(hour("1", "15", isPM: true).value, 27)
        XCTAssertEqual(hour("9", "99").value, 99)
    }

    func testWhenTheHourIsComplete() {
        // One more digit could still make it 10, 11 or 12.
        XCTAssertFalse(hour("", "1").isComplete)
        XCTAssertFalse(hour("", "0").isComplete)
        XCTAssertTrue(hour("", "2").isComplete)
        XCTAssertTrue(hour("", "9", isPM: true).isComplete)
        XCTAssertTrue(hour("1", "11").isComplete)
        XCTAssertFalse(hour("1", "13").isComplete, "there is no such hour to be done with")
        // On the other clock it takes both.
        XCTAssertFalse(hour("", "2", is24Hour: true).isComplete)
        XCTAssertTrue(hour("2", "23", is24Hour: true).isComplete)
        XCTAssertFalse(hour("2", "24", is24Hour: true).isComplete)
        XCTAssertFalse(minute("3", "30").isComplete)
    }

    func testTakingADigitAwayIsNotTypingAnHour() {
        XCTAssertFalse(hour("05", "5").isComplete)
        XCTAssertFalse(hour("33", "3").isComplete)
        // A field whose text was all selected, as it is on a Mac.
        XCTAssertTrue(hour("10", "5").isComplete)
    }

    func testTheDigitsOfOtherScripts() {
        XCTAssertEqual(minute("", "٣").value, 3)
        XCTAssertEqual(minute("٣", "٣٠").value, 30)
        XCTAssertEqual(minute("٣٠", "٣٠٤").text, "٤")
    }
}

/// The field itself, typed in as a keyboard does.
@MainActor
final class ExpressiveTimeInputFieldTests: XCTestCase {
    private func type(_ keys: String, in window: NSWindow) throws {
        for key in keys {
            let editor = try XCTUnwrap(window.firstResponder as? NSTextView, "there is no field to type \(key) in")
            if key == "\t" {
                window.sendEvent(try XCTUnwrap(NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
                    context: nil, characters: "\t", charactersIgnoringModifiers: "\t", isARepeat: false, keyCode: 48
                )))
            } else {
                editor.insertText(String(key), replacementRange: NSRange(location: NSNotFound, length: 0))
            }
            settle(0.05)
        }
    }

    private func window(_ state: ExpressiveTimePickerState) -> NSWindow {
        let window = offscreenWindow(ExpressiveTimeInput(state: state), size: CGSize(width: 402, height: 400))
        settle(0.2)
        return window
    }

    func testAnHourAndAMinuteInOneGo() throws {
        let state = ExpressiveTimePickerState(hour: 10, minute: 30, is24Hour: false)
        let window = window(state)
        defer { window.close() }
        let field = window.firstResponder
        try type("945", in: window)
        XCTAssertEqual(state.hour, 9)
        XCTAssertEqual(state.minute, 45)
        XCTAssertEqual(state.selection, .minute)
        // The keyboard has not been handed on, for a key to get lost meanwhile.
        XCTAssertNotNil(field)
        XCTAssertIdentical(window.firstResponder, field)
    }

    func testTheFieldSaysWhatIsBeingTyped() throws {
        let state = ExpressiveTimePickerState(hour: 10, minute: 30, is24Hour: true)
        let window = window(state)
        defer { window.close() }
        func text() -> String? { (window.firstResponder as? NSTextView)?.string }
        XCTAssertEqual(text(), "10")
        state.selection = .minute
        settle(0.1)
        XCTAssertEqual(text(), "30")
        try type("7", in: window)
        XCTAssertEqual(text(), "7")
        try type("5", in: window)
        XCTAssertEqual(text(), "75")
        XCTAssertFalse(state.isMinuteValid)
        state.selection = .hour
        settle(0.1)
        XCTAssertEqual(text(), "10")
        // What was typed is still there to be put right.
        state.selection = .minute
        settle(0.1)
        XCTAssertEqual(text(), "75")
        state.minute = 5
        settle(0.1)
        XCTAssertEqual(text(), "05")
        // The other half changing is nothing to this one.
        state.hour = 23
        settle(0.1)
        XCTAssertEqual(text(), "05")
    }

    func testAnEmptiedFieldSaysTheTimeOnceItIsComeBackTo() throws {
        let state = ExpressiveTimePickerState(hour: 10, minute: 30, is24Hour: true)
        let window = window(state)
        defer { window.close() }
        let editor = try XCTUnwrap(window.firstResponder as? NSTextView)
        editor.selectAll(nil)
        editor.deleteBackward(nil)
        settle(0.05)
        XCTAssertEqual(editor.string, "")
        XCTAssertEqual(state.hour, 0)
        state.selection = .minute
        settle(0.1)
        state.selection = .hour
        settle(0.1)
        XCTAssertEqual((window.firstResponder as? NSTextView)?.string, "00")
    }

    func testTabGoesOnToTheMinute() throws {
        guard #available(macOS 14.0, *) else { return }
        let state = ExpressiveTimePickerState(hour: 10, minute: 30, is24Hour: true)
        let window = window(state)
        defer { window.close() }
        try type("\t", in: window)
        XCTAssertEqual(state.selection, .minute)
        try type("15", in: window)
        XCTAssertEqual(state.minute, 15)
    }
}

@MainActor
final class ExpressiveTimePickerStateTests: XCTestCase {
    func testATimeOutOfRangeIsBroughtIntoIt() {
        let state = ExpressiveTimePickerState(hour: 31, minute: -4, is24Hour: true)
        XCTAssertEqual(state.hour, 23)
        XCTAssertEqual(state.minute, 0)
        state.hour = -1
        state.minute = 75
        XCTAssertEqual(state.hour, 0)
        XCTAssertEqual(state.minute, 59)
        XCTAssertTrue(state.isInputValid)
    }

    func testWhatIsTypedIsTheTimeOnlyIfItIsOne() {
        let state = ExpressiveTimePickerState(hour: 10, minute: 30, is24Hour: false)
        state.enter(15, for: .hour)
        XCTAssertEqual(state.hour, 10)
        XCTAssertEqual(state.hourInput, 15)
        XCTAssertFalse(state.isHourValid)
        XCTAssertFalse(state.isInputValid)
        // There is no afternoon of an hour that is not one.
        state.setPM(true)
        XCTAssertEqual(state.hour, 10)

        state.enter(4, for: .hour)
        XCTAssertEqual(state.hour, 4)
        XCTAssertTrue(state.isInputValid)
        state.enter(75, for: .minute)
        XCTAssertFalse(state.isMinuteValid)
        XCTAssertEqual(state.minute, 30)
        state.discardInvalidInput()
        XCTAssertTrue(state.isInputValid)
        XCTAssertEqual(state.minuteInput, 30)
    }

    /// A field that is not ours has to be able to say the same.
    func testWhatIsTypedCanBeSetFromOutside() {
        let state = ExpressiveTimePickerState(hour: 22, minute: 30, is24Hour: false)
        state.hourInput = 27
        state.minuteInput = 99
        XCTAssertEqual([state.hour, state.minute, state.hourInput, state.minuteInput], [22, 30, 27, 99])
        XCTAssertFalse(state.isInputValid)
        state.hourInput = 14
        state.minuteInput = 0
        XCTAssertEqual([state.hour, state.minute, state.hourInput, state.minuteInput], [14, 0, 14, 0])
        XCTAssertTrue(state.isInputValid)
    }

    func testAFieldSaysWhatHasBeenTyped() {
        let state = ExpressiveTimePickerState(hour: 22, minute: 30, is24Hour: false)
        XCTAssertEqual([state.input(for: .hour), state.input(for: .minute)], [10, 30])
        state.hourInput = 27
        state.minuteInput = 75
        XCTAssertEqual([state.input(for: .hour), state.input(for: .minute)], [15, 75])
        state.hourInput = -4
        state.minuteInput = 1000
        XCTAssertEqual([state.input(for: .hour), state.input(for: .minute)], [0, 99], "two digits and no sign")
    }

    /// 15 is no hour of the morning, and one of the day.
    func testAnotherClockCanMakeAnHourOfWhatWasTyped() {
        let state = ExpressiveTimePickerState(hour: 10, minute: 30, is24Hour: false)
        state.hourInput = 15
        XCTAssertFalse(state.isHourValid)
        state.is24Hour = true
        XCTAssertTrue(state.isHourValid)
        XCTAssertEqual(state.hour, 15)
        state.hourInput = 45
        state.is24Hour = false
        XCTAssertFalse(state.isHourValid)
        XCTAssertEqual(state.hour, 15)
    }

    func testThereIsNoFifteenOClock() {
        let state = ExpressiveTimePickerState(hour: 22, minute: 0, is24Hour: false)
        XCTAssertTrue(state.isValid(hour: 12))
        XCTAssertTrue(state.isValid(hour: 23))
        XCTAssertFalse(state.isValid(hour: 11))
        XCTAssertFalse(state.isValid(hour: 27))
        state.is24Hour = true
        XCTAssertTrue(state.isValid(hour: 11))
        XCTAssertFalse(state.isValid(hour: 24))
    }

    func testAMAndPM() {
        let state = ExpressiveTimePickerState(hour: 0, minute: 0, is24Hour: false)
        XCTAssertEqual(state.hourForDisplay, 12)
        XCTAssertFalse(state.isPM)
        state.setPM(true)
        XCTAssertEqual(state.hour, 12)
        XCTAssertEqual(state.hourForDisplay, 12)
        state.setPM(true)
        XCTAssertEqual(state.hour, 12)
        state.setPM(false)
        XCTAssertEqual(state.hour, 0)
        state.is24Hour = true
        XCTAssertEqual(state.hourForDisplay, 0)
    }

    func testTheLocaleKnowsItsClock() {
        XCTAssertFalse(Locale(identifier: "en_US").timePickerHas24Hours)
        XCTAssertTrue(Locale(identifier: "en_GB").timePickerHas24Hours)
        XCTAssertTrue(Locale(identifier: "de_DE").timePickerHas24Hours)
        // The switch in Settings comes with the locale.
        XCTAssertTrue(Locale(identifier: "en_US@hours=h23").timePickerHas24Hours)
        XCTAssertFalse(Locale(identifier: "de_DE@hours=h12").timePickerHas24Hours)
    }

    func testADateStaysOnItsDay() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Berlin"))
        let day = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 3, day: 29, hour: 23, minute: 5, second: 42)))
        XCTAssertEqual(TimePickerTime(day, in: calendar), TimePickerTime(hour: 23, minute: 5))

        let morning = TimePickerTime(hour: 6, minute: 45).date(on: day, in: calendar)
        XCTAssertEqual(
            calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: morning),
            DateComponents(year: 2026, month: 3, day: 29, hour: 6, minute: 45, second: 0)
        )
        // The clocks went from two to three that night.
        let skipped = TimePickerTime(hour: 2, minute: 30).date(on: day, in: calendar)
        XCTAssertTrue(calendar.isDate(skipped, inSameDayAs: day))
        XCTAssertEqual(calendar.component(.hour, from: skipped), 3)
        XCTAssertEqual(TimePickerTime(hour: 0, minute: 0).date(on: day, in: calendar), calendar.startOfDay(for: day))
    }
}
