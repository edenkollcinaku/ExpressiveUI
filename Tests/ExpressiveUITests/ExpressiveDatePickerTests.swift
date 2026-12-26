#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveDatePickerTests: XCTestCase {
    private let american = Locale(identifier: "en_US")

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        DatePickerDay(year: year, month: month, day: day).date(in: .gmt)
    }

    private func state(mode: ExpressiveDatePickerMode = .calendar) -> ExpressiveDatePickerState {
        ExpressiveDatePickerState(selection: date(2026, 8, 15), displayMode: mode, timeZone: .gmt)
    }

    private func context(
        years: ClosedRange<Int> = 1900...2100, selectable: ExpressiveSelectableDates = .all
    ) -> DatePickerContext {
        DatePickerOptions(
            showsModeToggle: true, focusesInput: false, formatter: .init(), colors: .init(), strings: .init()
        )
        .context(
            yearRange: years, selectableDates: selectable, timeZone: .gmt, scheme: ExpressiveColors.baseline(for: .light),
            locale: american
        )
    }

    // MARK: Sizes

    private func size<V: View>(of view: V, width: CGFloat? = nil) -> CGSize {
        let controller = NSHostingController(rootView: view.environment(\.locale, american))
        return controller.sizeThatFits(in: CGSize(width: width ?? 10_000, height: 10_000))
    }

    func testTheHeightsAreThoseOfThePhone() {
        // The header's 120, the row of buttons, the initials and six weeks.
        XCTAssertEqual(size(of: ExpressiveDatePicker(state: state()), width: 402), CGSize(width: 402, height: 512))
        XCTAssertEqual(size(of: ExpressiveDatePicker(state: state()), width: 360).height, 512)
        // The field is in the middle of 10 and 32.
        XCTAssertEqual(size(of: ExpressiveDatePicker(state: state(mode: .input)), width: 402).height, 226, accuracy: 4)
    }

    func testAMonthWithFourWeeksIsAsHighAsOneWithSix() {
        let february = ExpressiveDatePickerState(selection: date(2026, 2, 1), timeZone: .gmt)
        XCTAssertEqual(size(of: ExpressiveDatePicker(state: february), width: 402).height, 512)
    }

    func testWithoutAHeaderThereIsNoLineEither() {
        let bare = ExpressiveDatePicker(state: state(), showsModeToggle: false, title: {}, headline: {})
        XCTAssertEqual(size(of: bare, width: 402).height, 392)
        let toggle = ExpressiveDatePicker(state: state(), title: {}, headline: {})
        XCTAssertEqual(size(of: toggle, width: 402).height, 392 + 48 + 12 + 1)
    }

    func testARangeIsAsHighAsItIsLet() {
        let range = ExpressiveDateRangePicker(start: .constant(nil), end: .constant(nil))
        let log = layOut(in: CGSize(width: 402, height: 700)) { log in
            range.logFrame("range", to: log).frame(width: 402, height: 700)
        }
        XCTAssertEqual(log["range"].size, CGSize(width: 402, height: 700))
    }

    func testTheDaysAreInSevenColumns() {
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let log = layOut(in: CGSize(width: 378, height: 288), direction: direction) { log in
                DatePickerGrid(rows: 6) {
                    ForEach([0, 6, 41], id: \.self) { cell in
                        Color.clear.logFrame("\(cell)", to: log).layoutValue(key: DatePickerGrid.Cell.self, value: cell)
                    }
                }
            }
            let leading = CGRect(x: 5.25, y: 0, width: 48, height: 48), trailing = CGRect(x: 324.75, y: 0, width: 48, height: 48)
            let isLeft = direction == .leftToRight
            XCTAssertEqual(log["0"].minX, (isLeft ? leading : trailing).minX, accuracy: 0.5)
            XCTAssertEqual(log["6"].minX, (isLeft ? trailing : leading).minX, accuracy: 0.5)
            XCTAssertEqual(log["41"].minX, log["6"].minX)
            XCTAssertEqual(abs(log["41"].minY - log["6"].minY), 240)
        }
    }

    func testTheLastDateOfARangeTakesWhatIsLeft() {
        func headline(width: CGFloat) -> FrameLog {
            layOut(in: CGSize(width: 400, height: 200)) { log in
                DateRangeHeadlineLayout {
                    Color.clear.frame(width: 100, height: 28).logFrame("start", to: log)
                    Color.clear.frame(width: 10, height: 28).logFrame("dash", to: log)
                    Color.clear.frame(minWidth: 50, idealWidth: 100, maxWidth: 100, minHeight: 56).logFrame("end", to: log)
                }
                .frame(width: width)
            }
        }
        let side = headline(width: 200)
        XCTAssertEqual(side["end"].minX - side["start"].minX, 118)
        XCTAssertEqual(side["end"].width, 82)
        XCTAssertEqual(side["end"].midY, side["start"].midY)
        let under = headline(width: 150)
        XCTAssertEqual(under["end"].minX, under["start"].minX, "32 is no room for a date")
        XCTAssertEqual(abs(under["end"].midY - under["start"].midY), 42)
        XCTAssertEqual(under["dash"].midY, under["start"].midY)
    }

    // MARK: Pressing

    func testADayIsChosenByItsFullName() {
        let state = state()
        let picker = ExpressiveDatePicker(state: state).environment(\.locale, american)
        XCTAssertTrue(pressWithVoiceOver("Tuesday, August 18, 2026", in: picker))
        XCTAssertEqual(state.selection, date(2026, 8, 18))
        XCTAssertEqual(state.displayedMonth, date(2026, 8, 1))
    }

    func testABindingGetsTheStartOfTheDay() {
        var chosen: Date?
        let picker = ExpressiveDatePicker(
            selection: Binding(get: { chosen }, set: { chosen = $0 }), yearRange: 2026...2026, timeZone: .gmt
        )
        let month = DatePickerDay.today(in: .gmt).month
        let shown = DatePickerMonth(year: 2026, month: month.year == 2026 ? month.month : month.year < 2026 ? 1 : 12)
        let day = shown.firstDay + 9
        let isToday = day == .today(in: .gmt)
        let name = DatePickerLocale.model(for: american).spokenDate(day)
        XCTAssertTrue(pressWithVoiceOver((isToday ? "Today, " : "") + name, in: picker.environment(\.locale, american)))
        XCTAssertEqual(chosen, day.date(in: .gmt))
    }

    func testADayThatMayNotBeChosenIsNot() {
        let state = ExpressiveDatePickerState(
            selection: date(2026, 8, 15), selectableDates: ExpressiveSelectableDates { $0 < self.date(2026, 8, 18) },
            timeZone: .gmt
        )
        let picker = ExpressiveDatePicker(state: state).environment(\.locale, american)
        XCTAssertFalse(pressWithVoiceOver("Tuesday, August 18, 2026", in: picker))
        XCTAssertEqual(state.selection, date(2026, 8, 15))
        XCTAssertTrue(pressWithVoiceOver("Monday, August 17, 2026", in: picker))
        XCTAssertEqual(state.selection, date(2026, 8, 17))
    }

    /// What VoiceOver finds in `view`, by name.
    private func names<Content: View>(in view: Content) -> [String] {
        let window = offscreenWindow(view.environment(\.locale, american), size: CGSize(width: 402, height: 874))
        defer { window.close() }
        return accessibleWords(in: window)
    }

    func testOnlyTheMonthInViewIsRead() {
        let names = names(in: ExpressiveDatePicker(state: state()))
        XCTAssertTrue(names.contains("Saturday, August 1, 2026"))
        XCTAssertTrue(names.contains("Wednesday"))
        XCTAssertFalse(names.contains { $0.contains("July") || $0.contains("September") }, "ready, but out of sight")
    }

    func testAFieldIsReadOnce() {
        let state = ExpressiveDatePickerState(selection: date(2026, 8, 15), displayMode: .input, timeZone: .gmt)
        let names = names(in: ExpressiveDatePicker(state: state))
        XCTAssertEqual(names.filter { $0.contains("MM/DD/YYYY") }, ["Date, MM/DD/YYYY"])
    }

    func testARangeOpensAtItsMonth() {
        // Heights that do not end on a pixel add up over two hundred years of months.
        for scale in [1, 1.5555, 5 / 3] as [CGFloat] {
            var typography = ExpressiveTypography()
            typography.titleSmall = typography.titleSmall.scaled(by: scale)
            for month in [date(1900, 3, 1), date(2026, 8, 1), date(2090, 11, 1)] {
                let state = ExpressiveDateRangePickerState(start: month, timeZone: .gmt)
                let dialog = DatePickerDialogContent(content: ExpressiveDateRangePicker(state: state), actions: Button("OK") {})
                    .expressiveTypography(typography)
                    .frame(width: 360, height: 568)
                let window = offscreenWindow(dialog, size: CGSize(width: 402, height: 874))
                settle(0.15)
                XCTAssertEqual(state.displayedMonth, month, "with titles \(scale) times as large")
                window.close()
            }
        }
    }

    func testAScrolledRangeTellsItsMonth() throws {
        let state = ExpressiveDateRangePickerState(start: date(2026, 8, 15), timeZone: .gmt)
        let window = offscreenWindow(ExpressiveDateRangePicker(state: state), size: CGSize(width: 360, height: 512))
        defer { window.close() }
        settle(0.1)
        func scrollView(in view: NSView) -> NSScrollView? {
            view as? NSScrollView ?? view.subviews.lazy.compactMap(scrollView).first
        }
        let list = try XCTUnwrap(window.contentView.flatMap(scrollView))
        let start = list.contentView.bounds.origin.y
        func scroll(by months: CGFloat) {
            // 336 is a month with its title.
            list.contentView.scroll(to: CGPoint(x: 0, y: start + months * 336))
            list.reflectScrolledClipView(list.contentView)
            settle(0.1)
        }
        scroll(by: 1.9)
        XCTAssertEqual(state.displayedMonth, date(2026, 9, 1))
        scroll(by: 2.1)
        XCTAssertEqual(state.displayedMonth, date(2026, 10, 1))
        scroll(by: -0.1)
        XCTAssertEqual(state.displayedMonth, date(2026, 7, 1))
        XCTAssertEqual(list.contentView.bounds.origin.y, start - 33.6, accuracy: 1, "it stays where it was put")

        state.displayedMonth = date(2030, 1, 1)
        settle(0.1)
        XCTAssertEqual(state.displayedMonth, date(2030, 1, 1))
        XCTAssertEqual(list.contentView.bounds.origin.y, start + 41 * 336, accuracy: 1)
    }

    func testAMonthSetFromOutsideStays() {
        let state = state()
        let window = offscreenWindow(ExpressiveDatePicker(state: state), size: CGSize(width: 402, height: 520))
        defer { window.close() }
        state.displayedMonth = date(2030, 1, 20)
        settle(0.1)
        XCTAssertEqual(state.displayedMonth, date(2030, 1, 1))
    }

    func testTheArrowsTurnTheMonth() throws {
        let state = ExpressiveDatePickerState(selection: date(2030, 1, 20), timeZone: .gmt)
        let picker = ExpressiveDatePicker(state: state).environment(\.locale, american)
        XCTAssertTrue(pressWithVoiceOver("Change to next month", in: picker, settling: 0.6))
        try XCTSkipIf(CGDisplayIsAsleep(CGMainDisplayID()) != 0, "nothing moves on a display that is asleep")
        XCTAssertEqual(state.displayedMonth, date(2030, 2, 1))
        XCTAssertTrue(pressWithVoiceOver("Change to previous month", in: picker, settling: 0.6))
        XCTAssertEqual(state.displayedMonth, date(2030, 1, 1))
    }

    func testThereIsNoMonthBeforeTheFirst() {
        let state = ExpressiveDatePickerState(selection: date(2026, 1, 15), yearRange: 2026...2026, timeZone: .gmt)
        let picker = ExpressiveDatePicker(state: state).environment(\.locale, american)
        XCTAssertFalse(pressWithVoiceOver("Change to previous month", in: picker))
        state.displayedMonth = date(2026, 12, 1)
        XCTAssertFalse(pressWithVoiceOver("Change to next month", in: picker))
    }

    func testTheButtonChangesTheMode() {
        let state = state()
        let picker = ExpressiveDatePicker(state: state, focusesInput: false).environment(\.locale, american)
        XCTAssertTrue(pressWithVoiceOver("Switch to text input mode", in: picker))
        XCTAssertEqual(state.displayMode, .input)
        XCTAssertTrue(pressWithVoiceOver("Switch to calendar input mode", in: picker))
        XCTAssertEqual(state.displayMode, .calendar)
    }

    func testARangeIsChosenWithTwoTaps() {
        let state = ExpressiveDateRangePickerState(displayedMonth: date(2026, 8, 1), timeZone: .gmt)
        let picker = ExpressiveDateRangePicker(state: state).environment(\.locale, american)
        XCTAssertTrue(pressWithVoiceOver("Tuesday, August 4, 2026", in: picker))
        XCTAssertEqual(state.start, date(2026, 8, 4))
        XCTAssertNil(state.end)
        XCTAssertTrue(pressWithVoiceOver("Friday, August 7, 2026", in: picker))
        XCTAssertEqual(state.end, date(2026, 8, 7))
        XCTAssertTrue(pressWithVoiceOver("In range, Wednesday, August 5, 2026", in: picker))
        XCTAssertEqual(state.start, date(2026, 8, 5))
        XCTAssertNil(state.end)
    }

    // MARK: What is said

    func testDaysSayWhatTheyAre() {
        let words = DatePickerTheme.Words(ExpressiveDatePickerStrings(), in: american)
        let month = DatePickerMonth(year: 2026, month: 8)
        let range = DatePickerRange(start: month.firstDay + 3, end: month.firstDay + 6)
        let model = DatePickerMonthModel(
            month, range: range, today: month.firstDay + 4, selectableDates: .all, timeZone: .gmt,
            locale: .model(for: american)
        )
        XCTAssertEqual(words.description(of: model.days[0]), "Saturday, August 1, 2026")
        XCTAssertEqual(words.description(of: model.days[3]), "Start date, Tuesday, August 4, 2026")
        XCTAssertEqual(words.description(of: model.days[4]), "In range, Today, Wednesday, August 5, 2026")
        XCTAssertEqual(words.description(of: model.days[6]), "End date, Friday, August 7, 2026")
    }

    func testTheMonthIsAnnouncedWhenItChanges() {
        var said: [String] = []
        ExpressiveAnnouncement.observer = { said.append($0) }
        defer { ExpressiveAnnouncement.observer = nil }
        let state = state()
        let window = offscreenWindow(
            ExpressiveDatePicker(state: state).environment(\.locale, american), size: CGSize(width: 402, height: 520)
        )
        defer { window.close() }
        XCTAssertEqual(said, [], "nothing on opening")
        state.displayedMonth = date(2026, 11, 1)
        settle(0.1)
        XCTAssertEqual(said, ["November 2026"])
    }

    // MARK: Typing

    func testWhatIsWrongWithATypedDate() {
        let context = context(years: 2000...2030, selectable: ExpressiveSelectableDates { $0 != self.date(2026, 8, 15) })
        func problem(_ digits: String) -> String? { DatePickerEntry(digits: digits).problem(in: context) }
        XCTAssertNil(problem("0815202"), "there is more to come")
        XCTAssertNil(problem("08142026"))
        XCTAssertEqual(problem("13142026"), "Date does not match expected pattern: MM/DD/YYYY")
        XCTAssertEqual(problem("08151999"), "Date out of expected year range 2000 - 2030")
        XCTAssertEqual(problem("08152026"), "Date not allowed: Aug 15, 2026")
        XCTAssertNil(DatePickerEntry(digits: "08152026").day(in: context))
        XCTAssertEqual(DatePickerEntry(digits: "08142026").day(in: context), DatePickerDay(year: 2026, month: 8, day: 14))
    }

    /// The field a date is typed in, and what is in it.
    private func field(in window: NSWindow) -> NSTextField? {
        func find(_ view: NSView?) -> NSTextField? {
            guard let view else { return nil }
            if let field = view as? NSTextField, field.isEditable { return field }
            return view.subviews.lazy.compactMap(find).first
        }
        return find(window.contentView)
    }

    func testWhatStandsBetweenAppearsWhileTyping() throws {
        let state = ExpressiveDatePickerState(displayMode: .input, timeZone: .gmt)
        let window = offscreenWindow(
            ExpressiveDatePicker(state: state, focusesInput: false).environment(\.locale, american),
            size: CGSize(width: 402, height: 300)
        )
        defer { window.close() }
        let field = try XCTUnwrap(field(in: window))
        window.makeFirstResponder(field)
        let editor = try XCTUnwrap(field.currentEditor() as? NSTextView)
        func type(_ text: String) {
            editor.insertText(text, replacementRange: editor.selectedRange())
            settle(0.05)
        }
        type("0")
        XCTAssertEqual(editor.string, "0")
        type("8")
        XCTAssertEqual(editor.string, "08/")
        "152026".forEach { type(String($0)) }
        XCTAssertEqual(editor.string, "08/15/2026")
        XCTAssertEqual(state.selection, date(2026, 8, 15))
        type("6")
        XCTAssertEqual(editor.string, "08/15/2026", "there is no room for another")

        editor.selectAll(nil)
        "08132026".forEach { editor.insertText(String($0), replacementRange: editor.selectedRange()) }
        settle(0.05)
        XCTAssertEqual(editor.string, "08/13/2026", "however fast it is typed")
        XCTAssertEqual(state.selection, date(2026, 8, 13))

        editor.setSelectedRange(NSRange(location: 3, length: 0))
        editor.deleteBackward(nil)
        settle(0.05)
        XCTAssertEqual(editor.string, "01/32/026", "the digit before the stroke goes")
        XCTAssertEqual(editor.selectedRange().location, 1)
        XCTAssertNil(state.selection)

        // As SwiftUI does on a busy Mac.
        editor.string = "01/32/026"
        NotificationCenter.default.post(
            name: NSControl.textDidChangeNotification, object: field, userInfo: ["NSFieldEditor": editor]
        )
        settle(0.05)
        XCTAssertEqual(editor.selectedRange().location, 1, "that was no key")
    }

    func testAnEmptyFieldAfterTheSelectionIsTakenAway() {
        let state = state(mode: .input)
        let window = offscreenWindow(
            ExpressiveDatePicker(state: state, focusesInput: false).environment(\.locale, american),
            size: CGSize(width: 402, height: 300)
        )
        defer { window.close() }
        XCTAssertEqual(field(in: window)?.stringValue, "08/15/2026")
        state.selection = nil
        settle(0.1)
        XCTAssertEqual(field(in: window)?.stringValue, "")
        state.selection = date(2027, 1, 2)
        settle(0.1)
        XCTAssertEqual(field(in: window)?.stringValue, "01/02/2027")
    }

    // MARK: Colours

    func testTheColoursOfADay() {
        let scheme = ExpressiveColors.baseline(for: .light)
        let palette = ExpressiveDatePickerColors().resolved(in: scheme)
        func day(_ number: Int, isEnabled: Bool = true) -> DatePickerMonthModel.Day {
            let month = DatePickerMonth(year: 2026, month: 8)
            return DatePickerMonthModel(
                month, range: DatePickerRange(start: month.firstDay + 3, end: month.firstDay + 6),
                today: month.firstDay, selectableDates: isEnabled ? .all : ExpressiveSelectableDates { _ in false },
                timeZone: .gmt, locale: .model(for: american)
            ).days[number - 1]
        }
        XCTAssertEqual(palette.content(of: day(2), isEnabled: true), scheme.onSurface)
        XCTAssertEqual(palette.content(of: day(1), isEnabled: true), scheme.primary)
        XCTAssertEqual(palette.content(of: day(4), isEnabled: true), scheme.onPrimary)
        XCTAssertEqual(palette.content(of: day(5), isEnabled: true), scheme.onSecondaryContainer)
        XCTAssertEqual(palette.container(of: day(4), isEnabled: true), scheme.primary)
        XCTAssertEqual(palette.content(of: day(1), isEnabled: false), scheme.onSurface.opacity(0.38), "today or not")
        XCTAssertEqual(palette.container(of: day(4), isEnabled: false), scheme.primary.opacity(0.38))
    }

    func testADayIsPressedInTheColourOfWhatItIsOn() {
        let scheme = ExpressiveColors.baseline(for: .light)
        XCTAssertEqual(scheme.dayRipple(on: scheme.primary, in: scheme.onSurface), scheme.onPrimary)
        XCTAssertEqual(scheme.dayRipple(on: nil, in: scheme.onSurface), scheme.onSurface)
        XCTAssertEqual(scheme.dayRipple(on: .orange, in: scheme.onSurface), scheme.onSurface, "no role has that colour")
    }

    func testAColourOfOnesOwnTakesItsDisabledOneWithIt() {
        let palette = ExpressiveDatePickerColors(day: .red, selectedDayContainer: .green)
            .resolved(in: .baseline(for: .light))
        XCTAssertEqual(palette.day, .red)
        XCTAssertEqual(palette.selectedDayContainer, .green)
        XCTAssertEqual(palette.disabledDay, ExpressiveDatePickerColors().resolved(in: .baseline(for: .light)).disabledDay)
    }

    // MARK: The dialog

    func testTheDialogIsAsHighAsAnAndroidOne() {
        let dialog = DatePickerDialogContent(
            content: ExpressiveDatePicker(state: state()),
            actions: Group { Button("OK") {}; Button("Cancel") {} }
        )
        let log = layOut(in: CGSize(width: 360, height: 900)) { log in
            dialog.frame(width: 360).fixedSize(horizontal: false, vertical: true)
                .environment(\.locale, american).logFrame("dialog", to: log)
        }
        XCTAssertEqual(log["dialog"].size, CGSize(width: 360, height: DatePickerMetrics.dialogHeight))
    }
}
#endif
