#if os(macOS)
import SwiftUI
import XCTest
@testable import ExpressiveUI

/// Where everything in a time picker is, against pictures of Compose's on a phone.
@MainActor
final class ExpressiveTimePickerLayoutTests: XCTestCase {
    private typealias Dialog = TimePickerDialogLayout

    private let phone = CGSize(width: 402, height: 874)

    private func state(_ is24Hour: Bool = false) -> ExpressiveTimePickerState {
        ExpressiveTimePickerState(hour: 10, minute: 30, is24Hour: is24Hour)
    }

    private func size(of view: some View, in space: CGSize? = nil) -> CGSize {
        layOut(in: space ?? phone) { view.logFrame("it", to: $0) }["it"].size
    }

    func testTheClock() {
        XCTAssertEqual(size(of: ExpressiveTimePicker(state: state())), CGSize(width: 272, height: 396))
        // Without AM and PM it is as wide as the dial.
        XCTAssertEqual(size(of: ExpressiveTimePicker(state: state(true))), CGSize(width: 256, height: 396))
    }

    func testTheVibrantClock() {
        XCTAssertEqual(size(of: ExpressiveTimePicker(state: state(), variant: .vibrant)), CGSize(width: 288, height: 388))
        XCTAssertEqual(
            size(of: ExpressiveTimePicker(state: state(true), variant: .vibrant)), CGSize(width: 280, height: 388)
        )
    }

    func testTheClockBesideTheTime() {
        let picker = ExpressiveTimePicker(state: state(), layout: .horizontal)
        XCTAssertEqual(size(of: picker, in: CGSize(width: 874, height: 402)), CGSize(width: 216 + 36 + 256, height: 256))
        XCTAssertEqual(size(of: picker, in: CGSize(width: 874, height: 383)), CGSize(width: 216 + 36 + 238, height: 238))
        XCTAssertEqual(size(of: picker, in: CGSize(width: 874, height: 300)), CGSize(width: 216 + 36 + 200, height: 200))
        // Offered the height it has asked for, it does not ask for less.
        for height in [CGFloat(1000), 350, 100] {
            let dial = TimePickerMetrics.dial(maxHeight: height)
            XCTAssertEqual(TimePickerMetrics.dial(maxHeight: dial), dial)
        }
        let vibrant = ExpressiveTimePicker(state: state(), variant: .vibrant, layout: .horizontal)
        XCTAssertEqual(size(of: vibrant, in: CGSize(width: 874, height: 300)), CGSize(width: 216 + 52 + 256, height: 256))
    }

    func testFieldsAndWheels() {
        XCTAssertEqual(size(of: ExpressiveTimeInput(state: state())).width, 272)
        // With room for two lines under the fields, whether or not anything is wrong.
        XCTAssertEqual(size(of: ExpressiveTimeInput(state: state())).height, 72 + 7 + 32)
        XCTAssertEqual(size(of: ExpressiveTimeInput(state: state(), variant: .vibrant)), CGSize(width: 280, height: 120))
        XCTAssertEqual(size(of: ExpressiveTimeScroll(state: state())), CGSize(width: 280, height: 120))
        XCTAssertEqual(size(of: ExpressiveTimeScroll(state: state(true))), CGSize(width: 216, height: 120))
        // With a button of the caller's beside them they are higher, whichever clock it is.
        let alone = ExpressiveTimeInput(state: state()) { Color.red }
        XCTAssertEqual(size(of: alone).height, 140)
        XCTAssertEqual(size(of: ExpressiveTimeScroll(state: state(true)) { Color.red }).width, 216 + 4 + 48)
    }

    func testAMBesideTheFieldsIsAsWideAsItIsHigh() throws {
        var colors = ExpressiveTimePickerColors()
        colors.periodSelectedContainer = Color(hex: 0xFF0000)
        let palette = TimePickerPalette(colors, variant: .vibrant, isEnabled: true, in: .baselineLight)
        let shot = try Shot(
            TimePickerSideColumn(state: state(), palette: palette, strings: ExpressiveTimePickerStrings()) { Color.clear }
        )
        for alongX in [true, false] {
            let (first, last) = try XCTUnwrap(shot.extent(alongX: alongX) { $0 == 0xFF0000 })
            XCTAssertEqual(last - first, 40, accuracy: 0.7)
        }
    }

    /// The half that is not being typed is a box, in what the caller has given a field without the keyboard.
    func testTheColoursOfAFieldGoForItsBoxToo() throws {
        var colors = ExpressiveTimePickerColors()
        colors.textField.container.unfocused = Color(hex: 0xFF0000)
        let shot = try Shot(ExpressiveTimeInput(state: state(true), colors: colors))
        XCTAssertEqual(shot.colour(x: 96 + 24 + 10, y: 10), 0xFF0000)
        let palette = TimePickerPalette(colors, variant: .standard, in: .baselineLight)
        XCTAssertEqual(palette.time.container, ExpressiveColors.baselineLight.surfaceContainerHighest, "a clock has no fields")
    }

    // MARK: The dialog

    func testTheDialogOnAPhoneHeldUpright() {
        let frames = Dialog.frames(
            title: CGSize(width: 70, height: 16), content: CGSize(width: 272, height: 396),
            actions: CGSize(width: 272, height: 48), height: 778, variant: .standard, layout: .vertical
        )
        XCTAssertEqual(frames.size, CGSize(width: 320, height: 528))
        XCTAssertEqual(frames.title, CGPoint(x: 24, y: 24))
        XCTAssertEqual(frames.content, CGPoint(x: 24, y: 60))
        XCTAssertEqual(frames.actions, CGPoint(x: 24, y: 456))
        XCTAssertEqual(Dialog.verticalClockHeight, frames.size.height)
    }

    func testTheVibrantDialogOnAPhoneHeldUpright() {
        let frames = Dialog.frames(
            title: .zero, content: CGSize(width: 280, height: 120), actions: CGSize(width: 280, height: 48),
            height: nil, variant: .vibrant, layout: .vertical
        )
        XCTAssertEqual(frames.size, CGSize(width: 304, height: 204))
        XCTAssertEqual(frames.content, CGPoint(x: 12, y: 12))
        XCTAssertEqual(frames.actions, CGPoint(x: 12, y: 144))
    }

    func testTheDialogOnAPhoneOnItsSide() {
        func frames(_ height: CGFloat, _ variant: ExpressiveTimePickerVariant = .standard) -> Dialog.Frames {
            Dialog.frames(
                title: CGSize(width: 70, height: 16),
                content: CGSize(width: 508, height: TimePickerMetrics.dial(maxHeight: height)),
                actions: CGSize(width: 508, height: 48), height: height, variant: variant, layout: .horizontal
            )
        }
        // As high as the window, with the picker in the middle of what the buttons leave.
        let high = frames(400)
        XCTAssertEqual(high.size, CGSize(width: 556, height: 400))
        XCTAssertEqual(high.content.y, 16 + 34)
        XCTAssertEqual(high.actions.y, 50 + 256 + 4 + 34 - 16)
        let low = frames(360)
        XCTAssertEqual(low.content.y, 16 + 23)
        XCTAssertEqual(low.actions.y + 48 + 8, 360, "the buttons are at the foot of it")
        let vibrant = frames(400, .vibrant)
        XCTAssertEqual(vibrant.content, CGPoint(x: 24, y: 12 + 24))
        XCTAssertEqual(vibrant.actions.y, 36 + 256 + 24)
    }

    /// Fields over a keyboard, on a phone on its side.
    func testAShortWindowTakesTheMarginsFirst() {
        func height(_ available: CGFloat) -> CGFloat {
            Dialog.frames(
                title: CGSize(width: 70, height: 16), content: CGSize(width: 272, height: 111),
                actions: CGSize(width: 272, height: 48), height: available, variant: .standard, layout: .horizontal
            ).size.height
        }
        XCTAssertEqual(height(243), 243)
        XCTAssertEqual(height(220), 220)
        XCTAssertEqual(height(100), 203)
    }

    /// With the largest text there are three lines under a wrong hour.
    func testHighFieldsAreNotTakenForAClock() {
        let frames = Dialog.frames(
            title: CGSize(width: 100, height: 40), content: CGSize(width: 272, height: 240),
            actions: CGSize(width: 272, height: 48), height: 778, variant: .standard, layout: .vertical
        )
        XCTAssertEqual(frames.size, CGSize(width: 320, height: 24 + 60 + 240 + 48 + 24))
    }

    func testWhichWayAWindowIs() {
        XCTAssertEqual(Dialog.pickerLayout(in: CGSize(width: 402, height: 778)), .vertical)
        XCTAssertEqual(Dialog.pickerLayout(in: CGSize(width: 750, height: 381)), .horizontal)
        // A tablet or a Mac is wider than it is high too, and has the room.
        XCTAssertEqual(Dialog.pickerLayout(in: CGSize(width: 1194, height: 790)), .vertical)
        XCTAssertEqual(Dialog.pickerLayout(in: CGSize(width: 402, height: 400)), .horizontal)
        XCTAssertEqual(Dialog.pickerLayout(in: .zero), .vertical)
    }

    private func dialog(
        _ picker: some View, _ space: CGSize, variant: ExpressiveTimePickerVariant = .standard
    ) -> CGSize {
        let content = TimePickerDialogContent(
            variant: variant, content: picker, title: variant == .standard ? Text(verbatim: "Select Time") : nil,
            modeToggle: ExpressiveTimePickerModeButton(mode: .constant(.clock)), actions: Group {
                Button("OK") {}
                Button("Cancel") {}
            }
        )
        return layOut(in: space) { log in
            ExpressiveDialogPlacement(width: Dialog.width) {
                content.logFrame("it", to: log).environment(\.expressiveDialogSpace, space)
            }
        }["it"].size
    }

    func testAWholeDialog() {
        XCTAssertEqual(dialog(ExpressiveTimePicker(state: state()), phone), CGSize(width: 320, height: 528))
        XCTAssertEqual(
            dialog(ExpressiveTimeScroll(state: state()), phone, variant: .vibrant), CGSize(width: 304, height: 204)
        )
        XCTAssertEqual(
            dialog(ExpressiveTimePicker(state: state()), CGSize(width: 750, height: 381)),
            CGSize(width: 216 + 36 + 238 + 48, height: 381)
        )
        // Fields are not made to fill the height.
        XCTAssertEqual(
            dialog(ExpressiveTimeInput(state: state()), CGSize(width: 750, height: 381)),
            CGSize(width: 320, height: 24 + 36 + 111 + 48 + 24)
        )
    }
}

/// The pickers under VoiceOver and the keyboard, and what they give back.
@MainActor
final class ExpressiveTimePickerTests: XCTestCase {
    private func state(_ hour: Int = 10, _ is24Hour: Bool = false) -> ExpressiveTimePickerState {
        ExpressiveTimePickerState(hour: hour, minute: 30, is24Hour: is24Hour)
    }

    func testVoiceOverChoosesNumbersOnTheDial() {
        let state = state(22)
        XCTAssertTrue(pressWithVoiceOver("5 o'clock", in: ExpressiveTimePicker(state: state)))
        XCTAssertEqual(state.hour, 17)
        state.selection = .minute
        XCTAssertFalse(pressWithVoiceOver("5 o'clock", in: ExpressiveTimePicker(state: state)))
        XCTAssertTrue(pressWithVoiceOver("25 minutes", in: ExpressiveTimePicker(state: state)))
        XCTAssertEqual(state.minute, 25)

        let other = self.state(10, true)
        XCTAssertTrue(pressWithVoiceOver("0 hours", in: ExpressiveTimePicker(state: other)))
        XCTAssertEqual(other.hour, 0)
        let inner = self.state(10, true)
        XCTAssertTrue(pressWithVoiceOver("12 hours", in: ExpressiveTimePicker(state: inner, variant: .vibrant)))
        XCTAssertEqual(inner.hour, 12)
    }

    func testVoiceOverChoosesTheHalfOfTheDayAndOfTheTime() {
        let state = state()
        XCTAssertTrue(pressWithVoiceOver("PM", in: ExpressiveTimePicker(state: state)))
        XCTAssertEqual(state.hour, 22)
        XCTAssertTrue(pressWithVoiceOver("AM", in: ExpressiveTimeScroll(state: state)))
        XCTAssertEqual(state.hour, 10)
        XCTAssertTrue(pressWithVoiceOver("Select minutes", in: ExpressiveTimePicker(state: state)))
        XCTAssertEqual(state.selection, .minute)
        XCTAssertTrue(pressWithVoiceOver("Select hour", in: ExpressiveTimeInput(state: state)))
        XCTAssertEqual(state.selection, .hour)
    }

    func testADisabledPickerIsNotForPressing() {
        let state = state()
        _ = pressWithVoiceOver("5 o'clock", in: ExpressiveTimePicker(state: state).disabled(true))
        _ = pressWithVoiceOver("PM", in: ExpressiveTimePicker(state: state).disabled(true))
        XCTAssertEqual(state.hour, 10)
    }

    func testOtherWordsAndAnotherLanguage() {
        var strings = ExpressiveTimePickerStrings()
        strings.pm = "Afternoon"
        strings.hourValue = { "\($0) uhr" }
        let state = state()
        XCTAssertTrue(pressWithVoiceOver("Afternoon", in: ExpressiveTimePicker(state: state, strings: strings)))
        XCTAssertTrue(pressWithVoiceOver("3 uhr", in: ExpressiveTimePicker(state: state, strings: strings)))
        XCTAssertEqual(state.hour, 15)
        let greek = ExpressiveTimePicker(state: state).environment(\.locale, Locale(identifier: "el_GR"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "el_GR")
        XCTAssertNotEqual(calendar.amSymbol, "AM")
        XCTAssertTrue(pressWithVoiceOver(calendar.amSymbol, in: greek))
        XCTAssertEqual(state.hour, 3)
    }

    /// Shows one time and then another, as a page does that goes from alarm to alarm.
    private struct Swapping: View {
        let first, second: ExpressiveTimePickerState
        @State private var isSecond = false

        var body: some View {
            ExpressiveTimePicker(state: isSecond ? second : first).onAppear { isSecond = true }
        }
    }

    func testAPickerThatIsGivenAnotherTimeChangesThatOne() {
        let (first, second) = (state(10), state(20))
        XCTAssertTrue(pressWithVoiceOver("5 o'clock", in: Swapping(first: first, second: second)))
        XCTAssertEqual(first.hour, 10)
        XCTAssertEqual(second.hour, 17)
    }

    // MARK: A time that belongs to the caller

    private final class Alarm: ObservableObject {
        @Published var date: Date
        @Published var hour = 7
        @Published var minute = 5
        @Published var isPresented = true

        init(_ date: Date) { self.date = date }
    }

    private struct Alarms: View {
        @ObservedObject var alarm: Alarm
        var calendar: Calendar

        var body: some View {
            VStack {
                ExpressiveTimePicker(selection: $alarm.date, is24Hour: true)
                ExpressiveTimeScroll(hour: $alarm.hour, minute: $alarm.minute, is24Hour: false)
            }
            .environment(\.calendar, calendar)
            .environment(\.timeZone, calendar.timeZone)
        }
    }

    private func berlin() throws -> (calendar: Calendar, date: Date) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Berlin"))
        let date = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 8, day: 15, hour: 7, minute: 5)))
        return (calendar, date)
    }

    func testADateAndTwoNumbersFollowThePicker() throws {
        let (calendar, date) = try berlin()
        let alarm = Alarm(date)
        XCTAssertTrue(pressWithVoiceOver("19 hours", in: Alarms(alarm: alarm, calendar: calendar)))
        XCTAssertEqual(
            calendar.dateComponents([.year, .month, .day, .hour, .minute], from: alarm.date),
            DateComponents(year: 2026, month: 8, day: 15, hour: 19, minute: 5)
        )
        XCTAssertTrue(pressWithVoiceOver("PM", in: Alarms(alarm: alarm, calendar: calendar)))
        XCTAssertEqual(alarm.hour, 19)
        XCTAssertEqual(alarm.minute, 5)
    }

    func testLookingAtATimeDoesNotChangeIt() throws {
        let (calendar, date) = try berlin()
        let alarm = Alarm(date + 42)
        let window = offscreenWindow(Alarms(alarm: alarm, calendar: calendar), size: CGSize(width: 402, height: 874))
        settle(0.2)
        window.close()
        XCTAssertEqual(alarm.date, date + 42)
        XCTAssertEqual(alarm.hour, 7)
    }

    // MARK: The dialog

    func testTheModeButtonGoesBackAndForth() {
        var mode = ExpressiveTimePickerMode.scroll
        let binding = Binding(get: { mode }, set: { mode = $0 })
        XCTAssertTrue(pressWithVoiceOver("Switch to text input mode", in: ExpressiveTimePickerModeButton(mode: binding, picker: .scroll)))
        XCTAssertEqual(mode, .input)
        XCTAssertTrue(pressWithVoiceOver("Switch to scroll mode", in: ExpressiveTimePickerModeButton(mode: binding, picker: .scroll)))
        XCTAssertEqual(mode, .scroll)
        mode = .input
        // There is nothing to go back to but the clock.
        XCTAssertTrue(pressWithVoiceOver("Switch to clock mode", in: ExpressiveTimePickerModeButton(mode: binding, picker: .input)))
        XCTAssertEqual(mode, .clock)
    }

    private struct Draft: View {
        @ObservedObject var alarm: Alarm
        var calendar: Calendar
        var button: String

        var body: some View {
            TimePickerDialogDraftReader(
                selection: $alarm.date, is24Hour: true, mode: .clock, showsModeToggle: true,
                options: TimePickerOptions(variant: .standard, colors: .init(), strings: .init()),
                shape: nil, confirmTitle: "OK", cancelTitle: "Cancel", close: { alarm.isPresented = false }
            )
            .environment(\.calendar, calendar)
            .environment(\.timeZone, calendar.timeZone)
        }
    }

    func testTheButtonsOfTheDialogCloseIt() throws {
        let (calendar, date) = try berlin()
        for button in ["OK", "Cancel"] {
            let alarm = Alarm(date + 42)
            XCTAssertTrue(pressWithVoiceOver(button, in: Draft(alarm: alarm, calendar: calendar, button: button)))
            XCTAssertFalse(alarm.isPresented)
            // Confirming a time makes it that time on the dot.
            XCTAssertEqual(alarm.date, button == "OK" ? date : date + 42)
        }
        // The time on the dial is the dialog's own until then.
        let alarm = Alarm(date)
        XCTAssertTrue(pressWithVoiceOver("9 hours", in: Draft(alarm: alarm, calendar: calendar, button: "")))
        XCTAssertEqual(alarm.date, date)
        XCTAssertTrue(alarm.isPresented)
    }

    /// Every way of calling these that the documentation shows.
    func testTheCallSitesCompile() {
        let state = state()
        let date = Binding.constant(Date())
        let number = Binding.constant(1)
        let shown = Binding.constant(false)
        _ = ExpressiveTimePicker(selection: date)
        _ = ExpressiveTimePicker(hour: number, minute: number, variant: .vibrant, layout: .horizontal)
        _ = ExpressiveTimeInput(selection: date, is24Hour: true)
        _ = ExpressiveTimeInput(hour: number, minute: number)
        _ = ExpressiveTimeScroll(selection: date)
        _ = ExpressiveTimeScroll(state: state) { ExpressiveTimePickerModeButton(mode: .constant(.scroll), picker: .scroll) }
        _ = Color.clear.expressiveTimePickerDialog(isPresented: shown, selection: date)
        _ = Color.clear.expressiveTimePickerDialog(isPresented: shown, selection: date, mode: .scroll, variant: .vibrant)
        _ = Color.clear.expressiveTimePickerDialog(isPresented: shown) {
            ExpressiveTimePicker(state: state)
        } actions: {
            Button("OK") {}
        }
        _ = Color.clear.expressiveTimePickerDialog(isPresented: shown) {
            ExpressiveTimePicker(state: state)
        } title: {
            Text(verbatim: "Wake me at")
        } modeToggle: {
            ExpressiveTimePickerModeButton(mode: .constant(.clock))
        } actions: {
            Button("OK") {}
            Button("Cancel") {}
        }
    }
}
#endif
