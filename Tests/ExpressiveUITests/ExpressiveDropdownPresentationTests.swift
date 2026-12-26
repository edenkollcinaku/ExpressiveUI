#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import ExpressiveUI

/// Real windows, clicks and keys: what opens the menu of a field, what closes it, and who has the
/// keyboard in the meantime.
@MainActor
final class ExpressiveDropdownPresentationTests: XCTestCase {
    @MainActor private final class Model: ObservableObject {
        @Published var isExpanded = false
        @Published var size: String?
        @Published var text = ""
        @Published var isMenuEnabled = true
        @Published var isDisabled = false
        var pageClicks = 0
        var cancels = 0
        let frames = FrameLog()
    }

    private struct Page<Field: View>: View {
        let model: Model
        var top: CGFloat = 60
        @ViewBuilder let field: Field

        var body: some View {
            Color.gray
                .contentShape(Rectangle())
                .onTapGesture { model.pageClicks += 1 }
                .overlay(alignment: .topLeading) {
                    field.frame(width: 280).padding(.leading, 20).padding(.top, top)
                }
                .ignoresSafeArea()
        }
    }

    /// A field at (20, 60), 280 by 56, and a menu of three options under it, of which the second is
    /// disabled.
    private struct ReadOnly: View {
        @ObservedObject var model: Model

        var body: some View {
            Page(model: model) {
                ExpressiveTextField("Size", text: .constant(model.size ?? ""), isReadOnly: true) {
                } trailingIcon: {
                    ExpressiveDropdownIcon()
                }
                .expressiveExposedDropdownMenu(
                    isExpanded: $model.isExpanded, isMenuEnabled: model.isMenuEnabled,
                    items: ["S", "M", "L"].map { size in
                        ExpressiveMenuItem("", isEnabled: size != "M", isSelected: model.size == size) {
                            model.size = size
                        }
                        .labelContent { Text(verbatim: size).logFrame(size, to: model.frames) }
                    }
                )
            }
        }
    }

    private struct Editable: View {
        @ObservedObject var model: Model

        var body: some View {
            Page(model: model) {
                ExpressiveDropdownField("Size", text: $model.text, options: ["Small", "Medium", "Large"])
            }
        }
    }

    /// 120 of something, from a field that has 24 under it.
    private struct Low: View {
        @ObservedObject var model: Model

        var body: some View {
            Page(model: model, top: 340) {
                ExpressiveTextField("Size", text: .constant(""), isReadOnly: true)
                    .expressiveExposedDropdownMenu(isExpanded: $model.isExpanded, isMenuEnabled: model.isMenuEnabled) {
                        Color.red.frame(height: 120).logFrame("menu", to: model.frames)
                    }
                    .disabled(model.isDisabled)
            }
        }
    }

    /// Two menus in one popup, of which the first opens another.
    private struct Several: View {
        @ObservedObject var model: Model

        private func item(_ size: String) -> ExpressiveMenuItem {
            ExpressiveMenuItem("") { model.size = (model.size ?? "") + size }
                .labelContent { Text(verbatim: size).logFrame(size, to: model.frames) }
        }

        var body: some View {
            Page(model: model) {
                ExpressiveTextField("Size", text: .constant(""), isReadOnly: true)
                    .expressiveExposedDropdownMenu(isExpanded: $model.isExpanded, matchesFieldWidth: false) {
                        ExpressiveDropdownMenu(items: [
                            item("S"),
                            ExpressiveMenuItem("More", submenu: [ExpressiveMenuGroup(items: [item("XL")])]),
                        ])
                        ExpressiveDropdownMenu(items: [item("M")])
                    }
            }
        }
    }

    /// Forty options, more than there is room for, and a note of each time one is chosen.
    private struct Long: View {
        @ObservedObject var model: Model

        var body: some View {
            Page(model: model) {
                ExpressiveTextField("Size", text: .constant(""), isReadOnly: true)
                    .expressiveExposedDropdownMenu(isExpanded: $model.isExpanded, items: (0..<40).map { size in
                        ExpressiveMenuItem("\(size)") { model.text += "\(size) " }
                    })
            }
        }
    }

    /// Two fields in a dialog, with a button there that Escape presses.
    private struct InDialog: View {
        @ObservedObject var model: Model

        var body: some View {
            Color.gray.expressiveDialog(isPresented: .constant(true)) {
                VStack(spacing: 0) {
                    ExpressiveDropdownField("Size", selection: $model.size, options: ["S", "M", "L"])
                        .logFrame("first", to: model.frames)
                    ExpressiveDropdownField("Size", text: $model.text, options: ["Small", "Medium", "Large"])
                        .logFrame("second", to: model.frames)
                    Button("Cancel") { model.cancels += 1 }.keyboardShortcut(.cancelAction)
                }
            }
        }
    }

    private struct Nothing: View {
        @ObservedObject var model: Model

        var body: some View {
            Page(model: model) { ExpressiveDropdownField("Size", selection: $model.size, options: []) }
        }
    }

    private let model = Model()
    private var window: NSWindow!
    private var menu: NSWindow? { window.childWindows?.first }

    private let field = CGPoint(x: 100, y: 88)
    private let arrow = CGPoint(x: 276, y: 88)
    /// Under a padding of 8, three rows of 48.
    private let small = CGPoint(x: 100, y: 148)
    private let medium = CGPoint(x: 100, y: 196)
    private let outside = CGPoint(x: 420, y: 380)

    private func show<Content: View>(_ content: Content) {
        window = KeyWindow(
            contentRect: CGRect(x: -3000, y: -3000, width: 500, height: 420),
            styleMask: [.borderless], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = Host(rootView: content)
        window.makeKeyAndOrderFront(nil)
        settle(0.1)
    }

    /// A test is never the app in front, and a window behind that one has no keyboard and no first click.
    private final class KeyWindow: NSWindow {
        override var canBecomeKey: Bool { true }
        override var isKeyWindow: Bool { true }
    }

    private final class Host<Content: View>: NSHostingView<Content> {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    private func wait(file: StaticString = #filePath, line: UInt = #line, until isDone: () -> Bool) {
        let deadline = Date().addingTimeInterval(4)
        while !isDone(), Date() < deadline { settle(0.02) }
        XCTAssertTrue(isDone(), "it never happened", file: file, line: line)
    }

    /// By way of the queue, as the pointer's own events come: that is where a press outside is noticed.
    private func send(_ type: NSEvent.EventType, _ point: CGPoint, to window: NSWindow) {
        post(type, point, to: window)
        dispatch(type, within: 4)
    }

    private func post(_ type: NSEvent.EventType, _ point: CGPoint, to window: NSWindow) {
        let height = window.contentView?.bounds.height ?? 0
        NSApp.postEvent(
            NSEvent.mouseEvent(
                with: type, location: CGPoint(x: point.x, y: height - point.y), modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1
            )!,
            atStart: false
        )
    }

    /// Hands out events until this one has been. The machine may be busy, and it comes when it comes.
    private func dispatch(_ type: NSEvent.EventType, within seconds: TimeInterval) {
        let deadline = Date().addingTimeInterval(seconds)
        while let event = NSApp.nextEvent(matching: .any, until: deadline, inMode: .default, dequeue: true) {
            NSApp.sendEvent(event)
            if event.type == type { return }
        }
    }

    /// Both halves at once: a text field that is pressed takes the release out of the queue itself, and does
    /// not return until it has.
    private func click(_ point: CGPoint, in window: NSWindow?) throws {
        let window = try XCTUnwrap(window)
        post(.leftMouseDown, point, to: window)
        post(.leftMouseUp, point, to: window)
        dispatch(.leftMouseDown, within: 4)
        dispatch(.leftMouseUp, within: 0.1)
        settle(0.05)
    }

    private func press(
        _ characters: String, _ code: UInt16, _ modifiers: NSEvent.ModifierFlags = [], in window: NSWindow? = nil
    ) {
        let window = window ?? self.window!
        for type in [NSEvent.EventType.keyDown, .keyUp] {
            NSApp.sendEvent(
                NSEvent.keyEvent(
                    with: type, location: .zero, modifierFlags: modifiers, timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber, context: nil, characters: characters,
                    charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code
                )!
            )
        }
        settle(0.05)
    }

    private func pressDown(in window: NSWindow? = nil) { press("\u{F701}", 125, in: window) }
    private func pressReturn(in window: NSWindow? = nil) { press("\r", 36, in: window) }
    private func pressEscape(in window: NSWindow? = nil) { press("\u{1B}", 53, in: window) }

    func testATapOpensAndAChoiceCloses() throws {
        show(ReadOnly(model: model))
        defer { window.close() }
        try click(field, in: window)
        wait { self.menu != nil && self.model.frames["S"].minX == 48 }
        XCTAssertTrue(model.isExpanded)
        // An item that is off has the room of a tick before its text, on top of the 4 and the 16.
        XCTAssertEqual(model.frames["S"].midY, 148, accuracy: 0.5)
        try click(small, in: menu)
        wait { self.menu == nil }
        XCTAssertEqual(model.size, "S")
        XCTAssertFalse(model.isExpanded)
    }

    func testADisabledOptionIsNotChosen() throws {
        show(ReadOnly(model: model))
        defer { window.close() }
        try click(field, in: window)
        wait { self.model.frames["S"].minX == 48 }
        try click(medium, in: menu)
        settle(0.3)
        XCTAssertNil(model.size)
        XCTAssertTrue(model.isExpanded)
    }

    func testTheMenuIsAsWideAsTheFieldAndGoesOverItAtTheBottom() throws {
        show(Low(model: model))
        defer { window.close() }
        try click(CGPoint(x: 100, y: 368), in: window)
        wait { self.model.frames["menu"] == CGRect(x: 20, y: 220, width: 280, height: 120) }
    }

    func testAFieldWhoseMenuIsDisabledIsLeftToItself() throws {
        for isDisabled in [false, true] {
            model.isMenuEnabled = isDisabled
            model.isDisabled = isDisabled
            show(Low(model: model))
            defer { window.close() }
            try click(CGPoint(x: 100, y: 368), in: window)
            pressReturn()
            settle(0.2)
            XCTAssertFalse(model.isExpanded)
            XCTAssertNil(menu)
        }
    }

    /// The press shuts it, as any press outside the menu does, and the release must not open it again.
    func testATapOnTheFieldClosesTheMenu() throws {
        show(ReadOnly(model: model))
        defer { window.close() }
        for _ in 0..<2 {
            try click(field, in: window)
            wait { self.model.isExpanded && self.menu != nil }
            settle(0.2)
            send(.leftMouseDown, field, to: window)
            wait { !self.model.isExpanded }
            send(.leftMouseUp, field, to: window)
            settle(0.4)
            XCTAssertFalse(model.isExpanded)
        }
    }

    func testAPressOutsideClosesAndReachesThePage() throws {
        show(ReadOnly(model: model))
        defer { window.close() }
        try click(field, in: window)
        wait { self.menu != nil }
        settle(0.2)
        try click(outside, in: window)
        wait { !self.model.isExpanded }
        XCTAssertEqual(model.pageClicks, 1)
        // And that has not been taken for a press on the field.
        try click(field, in: window)
        wait { self.model.isExpanded }
    }

    func testTheKeyboardOpensMovesAndChooses() throws {
        guard #available(macOS 14.0, *) else { throw XCTSkip("no key presses before macOS 14") }
        show(ReadOnly(model: model))
        defer { window.close() }
        try click(field, in: window)
        wait { self.menu != nil }
        pressEscape()
        wait { self.menu == nil }
        pressReturn()
        wait { self.menu != nil && self.model.isExpanded }
        settle(0.2)
        pressDown()
        pressReturn()
        wait { self.model.size == "L" }
        wait { !self.model.isExpanded }
    }

    /// Each a character that only a Mac sends.
    func testShiftTabGoesBackAndTheNumberPadHasAnEnter() throws {
        guard #available(macOS 14.0, *) else { throw XCTSkip("no key presses before macOS 14") }
        show(ReadOnly(model: model))
        defer { window.close() }
        try click(field, in: window)
        wait { self.menu != nil }
        settle(0.2)
        press("\t", 48)
        press("\t", 48)
        press("\u{19}", 48, .shift)
        press("\u{3}", 76, .numericPad)
        wait { self.model.size == "S" }
    }

    /// `menuAnchor(enabled: false)`: the field does not open it, and it is a menu like any other once the
    /// app has.
    func testAMenuThatOnlyTheAppOpensHasTheKeyboardToo() throws {
        guard #available(macOS 14.0, *) else { throw XCTSkip("no key presses before macOS 14") }
        model.isMenuEnabled = false
        show(ReadOnly(model: model))
        defer { window.close() }
        model.isExpanded = true
        wait { self.menu != nil }
        settle(0.2)
        pressReturn()
        XCTAssertTrue(model.isExpanded, "with no item to choose it is not a key for the menu")
        pressEscape()
        wait { self.menu == nil }
        model.isExpanded = true
        wait { self.menu != nil }
        settle(0.2)
        pressDown()
        pressReturn()
        wait { self.model.size == "S" }
    }

    func testKeysGoToOneMenuWhenThereAreTwo() throws {
        guard #available(macOS 14.0, *) else { throw XCTSkip("no key presses before macOS 14") }
        show(Several(model: model))
        defer { window.close() }
        try click(field, in: window)
        wait { self.menu != nil }
        settle(0.2)
        pressDown()
        pressReturn()
        wait { self.menu == nil }
        XCTAssertEqual(model.size, "S")
    }

    /// It is in a window of its own, and pressing it is not pressing outside the menu.
    func testAPressInASubmenuLeavesTheMenuOpenUntilItIsLifted() throws {
        show(Several(model: model))
        defer { window.close() }
        try click(field, in: window)
        wait { self.menu != nil && self.model.frames["S"] != .null }
        settle(0.2)
        try click(CGPoint(x: model.frames["S"].midX, y: model.frames["S"].midY + 48), in: menu)
        wait { self.menu?.childWindows?.isEmpty == false }
        settle(0.3)
        let submenu = try XCTUnwrap(menu?.childWindows?.first)
        let item = CGPoint(x: model.frames["XL"].midX, y: model.frames["XL"].midY)
        send(.leftMouseDown, item, to: submenu)
        settle(0.3)
        XCTAssertTrue(model.isExpanded)
        send(.leftMouseUp, item, to: submenu)
        wait { self.menu == nil }
        XCTAssertEqual(model.size, "XL")
    }

    func testWithNothingToChooseFromThereIsNoMenu() throws {
        show(Nothing(model: model))
        defer { window.close() }
        try click(field, in: window)
        settle(0.3)
        XCTAssertNil(menu)
    }

    func testTheKeyboardGoesThroughALongMenuAndChoosesOnce() throws {
        guard #available(macOS 14.0, *) else { throw XCTSkip("no key presses before macOS 14") }
        show(Long(model: model))
        defer { window.close() }
        try click(field, in: window)
        wait { self.menu != nil }
        settle(0.2)
        for _ in 0...20 { pressDown() }
        pressReturn()
        wait { self.menu == nil }
        XCTAssertEqual(model.text, "20 ")
    }

    private func showDialog() throws -> NSWindow {
        show(InDialog(model: model))
        wait { self.menu != nil }
        settle(0.6)
        return try XCTUnwrap(window.childWindows?.first)
    }

    private func openMenu(of field: String, in dialog: NSWindow) throws {
        let frame = model.frames[field]
        try click(CGPoint(x: frame.midX, y: frame.midY), in: dialog)
        wait { dialog.childWindows?.isEmpty == false }
        settle(0.2)
    }

    /// `BackHandler`: first the menu, and only then whatever else Escape is for. More than once, as which of
    /// two shortcuts SwiftUI goes by is not always the same one.
    func testEscapeClosesTheMenuBeforeTheDialog() throws {
        let dialog = try showDialog()
        defer { window.close() }
        for field in ["first", "second", "first"] {
            try openMenu(of: field, in: dialog)
            pressEscape(in: dialog)
            wait { dialog.childWindows?.isEmpty != false }
            XCTAssertEqual(model.cancels, 0)
        }
        pressEscape(in: dialog)
        wait { self.model.cancels == 1 }
    }

    /// A dialog fades in, and SwiftUI leaves what it meets fully transparent out of the focus for good.
    func testAFieldInADialogHasTheKeyboard() throws {
        guard #available(macOS 14.0, *) else { throw XCTSkip("no key presses before macOS 14") }
        let dialog = try showDialog()
        defer { window.close() }
        try openMenu(of: "first", in: dialog)
        pressDown(in: dialog)
        pressDown(in: dialog)
        pressReturn(in: dialog)
        wait { self.model.size == "M" }
    }

    func testTypingFiltersAndTheMenuComesBack() throws {
        show(Editable(model: model))
        defer { window.close() }
        try click(field, in: window)
        wait { self.menu != nil }
        XCTAssertTrue(window.isKeyWindow)
        XCTAssertTrue(window.firstResponder is NSText, "the field is being typed in")
        press("m", 46)
        XCTAssertEqual(model.text, "m")
        XCTAssertNotNil(menu)
        press("x", 7)
        wait { self.menu == nil }
        press("\u{7F}", 51)
        XCTAssertEqual(model.text, "m")
        wait { self.menu != nil }
    }

    func testTheArrowIsAsGoodAsTheField() throws {
        show(Editable(model: model))
        defer { window.close() }
        try click(arrow, in: window)
        wait { self.menu != nil }
        XCTAssertTrue(window.firstResponder is NSText)
        settle(0.2)
        try click(arrow, in: window)
        wait { self.menu == nil }
        settle(0.2)
        XCTAssertNil(menu)
    }

    func testChoosingFillsInWhatWasTyped() throws {
        guard #available(macOS 14.0, *) else { throw XCTSkip("no key presses before macOS 14") }
        show(Editable(model: model))
        defer { window.close() }
        try click(field, in: window)
        wait { self.menu != nil }
        press("m", 46)
        settle(0.1)
        pressDown()
        pressDown()
        pressReturn()
        wait { self.model.text == "Medium" }
        wait { self.menu == nil }
        XCTAssertTrue(window.firstResponder is NSText, "and typing can go on")
    }
}
#endif
