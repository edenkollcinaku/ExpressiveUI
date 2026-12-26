#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import ExpressiveUI

/// Lets the main queue and SwiftUI finish. In turns of the run loop, since a busy Mac may get to none of them
/// in any given time.
@MainActor
private func takeTurns() {
    for _ in 0..<10 { RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.003)) }
}

/// Typing in a real field, in a window, whose binding holds something other than what it shows.
@MainActor
final class ExpressiveTransformedInputTests: XCTestCase {
    private final class Model: ObservableObject {
        @Published var text: String
        @Published var selection: Any?
        @Published var isLong = false
        /// What a binding of the app's does to what it is given.
        var tidy: (String) -> String = { $0 }
        /// What the app does once it hears of a change.
        var tidyLater: ((String) -> String)?

        init(_ text: String) { self.text = text }
    }

    private struct Form: View {
        @ObservedObject var model: Model
        let transformation: ExpressiveOutputTransformation
        var lineLimits = ExpressiveTextFieldLineLimits.singleLine
        var followsSelection = false

        var body: some View {
            let field = ExpressiveTextField(
                "Number", text: Binding { model.text } set: { model.text = model.tidy($0) },
                lineLimits: lineLimits, outputTransformation: transformation
            )
            Group {
                if followsSelection, #available(macOS 15.0, *) {
                    field.selection(Binding { model.selection as? TextSelection } set: { model.selection = $0 })
                } else {
                    field
                }
            }
            .onChange(of: model.text) { _, text in
                if let tidy = model.tidyLater { model.text = tidy(text) }
            }
            .frame(width: 300)
        }
    }

    /// The field on the screen with the caret in it.
    @MainActor
    private struct Screen {
        let window: NSWindow
        let field: NSTextField
        let editor: NSTextView

        var caret: Int { editor.selectedRange().location }

        func type(_ text: String) {
            for character in text { insert(String(character)) }
        }

        func insert(_ text: String) {
            editor.insertText(text, replacementRange: NSRange(location: NSNotFound, length: 0))
            takeTurns()
        }

        func delete() {
            editor.deleteBackward(nil)
            takeTurns()
        }

        func select(_ range: Range<Int>) {
            editor.setSelectedRange(NSRange(range))
            takeTurns()
        }
    }

    private static let fours = ExpressiveOutputTransformation { text in
        for index in [4, 9, 14] where text.count > index { text.insert(" ", at: index) }
    }

    private static let phone = ExpressiveOutputTransformation { text in
        if text.count > 0 { text.insert("(", at: 0) }
        if text.count > 4 { text.insert(") ", at: 4) }
        if text.count > 9 { text.insert("-", at: 9) }
    }

    private var windows: [NSWindow] = []

    override func tearDown() async throws {
        windows.forEach { $0.close() }
        windows = []
    }

    private func open<Content: View>(_ form: Content) throws -> Screen {
        let window = offscreenWindow(form, size: CGSize(width: 320, height: 200))
        windows.append(window)
        func field(in view: NSView) -> NSTextField? {
            (view as? NSTextField) ?? view.subviews.lazy.compactMap(field).first
        }
        let input = try XCTUnwrap(window.contentView.flatMap(field))
        XCTAssertTrue(window.makeFirstResponder(input))
        takeTurns()
        let editor = try XCTUnwrap(input.currentEditor() as? NSTextView)
        // One for all windows, with what was typed in the last test.
        editor.undoManager?.removeAllActions()
        editor.setSelectedRange(NSRange(location: editor.string.utf16.count, length: 0))
        takeTurns()
        return Screen(window: window, field: input, editor: editor)
    }

    private func check(
        _ screen: Screen, _ model: Model, shows: String, holds: String, caret: Int? = nil,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertEqual(screen.editor.string, shows, "shown", file: file, line: line)
        XCTAssertEqual(model.text, holds, "held", file: file, line: line)
        if let caret { XCTAssertEqual(screen.caret, caret, "caret", file: file, line: line) }
    }

    func testTypingAndDeleting() throws {
        let model = Model("")
        let screen = try open(Form(model: model, transformation: Self.fours))
        screen.type("12345")
        check(screen, model, shows: "1234 5", holds: "12345", caret: 6)
        screen.type("6789")
        check(screen, model, shows: "1234 5678 9", holds: "123456789", caret: 11)
        screen.delete()
        check(screen, model, shows: "1234 5678", holds: "12345678", caret: 9)
        screen.select(2..<2)
        screen.type("90")
        check(screen, model, shows: "1290 3456 78", holds: "1290345678", caret: 4)
        screen.select(5..<5)
        screen.delete()
        check(screen, model, shows: "1290 3456 78", holds: "1290345678", caret: 4)
        screen.delete()
        check(screen, model, shows: "1293 4567 8", holds: "129345678", caret: 3)
        screen.select(3..<6)
        screen.insert("00")
        check(screen, model, shows: "1290 0567 8", holds: "129005678", caret: 6)
    }

    func testPastingOverASelection() throws {
        let model = Model("129345678")
        let screen = try open(Form(model: model, transformation: Self.fours))
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        pasteboard.setString("00", forType: .string)
        screen.select(3..<6)
        XCTAssertTrue(screen.editor.readSelection(from: pasteboard))
        takeTurns()
        check(screen, model, shows: "1290 0567 8", holds: "129005678", caret: 6)
    }

    /// Three things done before the first of them has been given its form.
    func testAMacThatIsTooBusyToKeepUp() throws {
        guard #available(macOS 15.0, *) else { throw XCTSkip("Told of the caret from macOS 15") }
        let model = Model("12345678")
        let screen = try open(Form(model: model, transformation: Self.fours))
        let nowhere = NSRange(location: NSNotFound, length: 0)
        screen.editor.insertText("9", replacementRange: nowhere)
        screen.editor.setSelectedRange(NSRange(location: 2, length: 0))
        screen.editor.insertText("0", replacementRange: nowhere)
        takeTurns()
        check(screen, model, shows: "1203 4567 89", holds: "1203456789", caret: 3)

        screen.editor.insertText("5", replacementRange: nowhere)
        screen.editor.setSelectedRange(NSRange(1..<4))
        takeTurns()
        check(screen, model, shows: "1205 3456 789", holds: "12053456789", caret: 1)
        XCTAssertEqual(screen.editor.selectedRange().length, 3)
    }

    func testAFieldOfSeveralLines() throws {
        let model = Model("")
        let screen = try open(Form(model: model, transformation: Self.fours, lineLimits: .multiLine(1...3)))
        screen.type("123456789")
        check(screen, model, shows: "1234 5678 9", holds: "123456789", caret: 11)
        screen.select(2..<2)
        screen.type("0")
        check(screen, model, shows: "1203 4567 89", holds: "1203456789", caret: 3)
    }

    /// The first digit brings a bracket with it, and the caret is behind both.
    func testTheFirstCharacterBringsMoreWithIt() throws {
        let model = Model("")
        let screen = try open(Form(model: model, transformation: Self.phone))
        screen.type("5")
        check(screen, model, shows: "(5", holds: "5", caret: 2)
        screen.type("551234567")
        check(screen, model, shows: "(555) 123-4567", holds: "5551234567", caret: 14)
        for _ in 0..<9 { screen.delete() }
        check(screen, model, shows: "(5", holds: "5", caret: 2)
        screen.delete()
        check(screen, model, shows: "", holds: "", caret: 0)
    }

    func testABindingThatTidiesIsSeenAtOnce() throws {
        let model = Model("1234")
        model.tidy = { String($0.filter(\.isNumber).prefix(16)) }
        let screen = try open(Form(model: model, transformation: Self.fours))
        screen.select(2..<2)
        screen.type("x")
        check(screen, model, shows: "1234", holds: "1234", caret: 2)
        screen.insert("9 9-9")
        check(screen, model, shows: "1299 934", holds: "1299934", caret: 6)
    }

    func testAnAppThatTidiesAfterwardsKeepsTheCaret() throws {
        let model = Model("12345678")
        model.tidyLater = { String($0.filter(\.isNumber).prefix(16)) }
        let screen = try open(Form(model: model, transformation: Self.fours))
        screen.select(2..<2)
        screen.type("x")
        check(screen, model, shows: "1234 5678", holds: "12345678", caret: 2)
        screen.type("9")
        check(screen, model, shows: "1293 4567 8", holds: "129345678", caret: 3)
    }

    func testTheAppCanChangeTheTextOfAFieldInUse() throws {
        let model = Model("12345678")
        let screen = try open(Form(model: model, transformation: Self.fours))
        model.text = ""
        takeTurns()
        check(screen, model, shows: "", holds: "", caret: 0)
        screen.type("12345")
        check(screen, model, shows: "1234 5", holds: "12345", caret: 6)
        model.text = "99999"
        takeTurns()
        check(screen, model, shows: "9999 9", holds: "99999", caret: 6)
        screen.type("8")
        check(screen, model, shows: "9999 98", holds: "999998", caret: 7)
        // These two differ in their second half only.
        for emoji in ["😀", "😁"] {
            model.text = emoji
            takeTurns()
            check(screen, model, shows: emoji, holds: emoji)
        }
    }

    /// Text that an input method is still working on is left as it is until it is finished. AppKit does not
    /// tell of it before that.
    func testAnInputMethodIsNotDisturbed() throws {
        let quotes = ExpressiveOutputTransformation { if $0.count > 0 { $0.insert("<", at: 0); $0.append(">") } }
        let model = Model("")
        let screen = try open(Form(model: model, transformation: quotes))
        let nowhere = NSRange(location: NSNotFound, length: 0)
        for (count, text) in ["か", "かん"].enumerated() {
            screen.editor.setMarkedText(
                text, selectedRange: NSRange(location: count + 1, length: 0), replacementRange: nowhere
            )
            takeTurns()
            XCTAssertEqual(screen.editor.string, text)
            XCTAssertTrue(screen.editor.hasMarkedText())
        }
        screen.insert("漢")
        check(screen, model, shows: "<漢>", holds: "漢", caret: 2)
        screen.type("字")
        check(screen, model, shows: "<漢字>", holds: "漢字", caret: 3)
    }

    /// Every step shows a text in its proper form, and holds what was held for it.
    func testUndoAndRedo() throws {
        let model = Model("")
        let screen = try open(Form(model: model, transformation: Self.fours))
        screen.type("12345678")
        screen.select(2..<2)
        screen.type("9")
        check(screen, model, shows: "1293 4567 8", holds: "129345678")
        let manager = try XCTUnwrap(screen.editor.undoManager)

        var undone: [String] = []
        while manager.canUndo, undone.count < 20 {
            manager.undo()
            takeTurns()
            undone.append(screen.editor.string)
            check(screen, model, shows: undone.last!, holds: undone.last!.filter { $0 != " " })
        }
        XCTAssertEqual(undone, ["1234 5678", "1234 5", ""])

        var redone: [String] = []
        while manager.canRedo, redone.count < 20 {
            manager.redo()
            takeTurns()
            redone.append(screen.editor.string)
            check(screen, model, shows: redone.last!, holds: redone.last!.filter { $0 != " " })
        }
        XCTAssertEqual(redone, ["1234 5", "1234 5678", "1293 4567 8"])
        screen.type("0")
        XCTAssertEqual(model.text.count, 10)
    }

    // MARK: Selection

    func testTheCaretStaysOutOfWhatWasInserted() throws {
        guard #available(macOS 15.0, *) else { throw XCTSkip("There is no hearing of the caret before macOS 15") }
        let screen = try open(Form(model: Model("5551234567"), transformation: Self.phone))
        screen.select(5..<5)
        XCTAssertEqual(screen.caret, 6)
        screen.editor.moveLeft(nil)
        takeTurns()
        XCTAssertEqual(screen.caret, 4)
        screen.editor.moveRight(nil)
        takeTurns()
        XCTAssertEqual(screen.caret, 6)
    }

    /// Swift's indices count in UTF-8 and the platform's in UTF-16, and either may be of a text that is gone.
    func testAnIndexIsUnderstoodWhateverItCountsIn() throws {
        guard #available(macOS 15.0, *) else { throw XCTSkip("TextSelection") }
        let long = "é漢字abcdefghij"
        for text in ["é漢字ab", String(NSString(string: "é漢字ab"))] {
            for old in [long, String(NSString(string: long))] {
                for offset in 0...long.utf16.count {
                    let index = old.utf16.index(old.startIndex, offsetBy: offset)
                    let expected = min(offset, text.utf16.count)
                    XCTAssertEqual(TextSelection(insertionPoint: index).bounds(in: text), expected..<expected)
                }
                XCTAssertEqual(TextSelection(insertionPoint: old.endIndex).bounds(in: ""), 0..<0)
            }
        }
    }

    /// SwiftUI on its own puts the caret of such a text at its end.
    func testAPlainFieldTakesTheIndicesOfASwiftString() throws {
        guard #available(macOS 15.0, *) else { throw XCTSkip("TextSelection") }
        struct Plain: View {
            @ObservedObject var model: Model

            var body: some View {
                ExpressiveTextField("Name", text: $model.text)
                    .selection(Binding { model.selection as? TextSelection } set: { model.selection = $0 })
                    .frame(width: 300)
            }
        }
        let model = Model("é漢字abcd")
        let screen = try open(Plain(model: model))
        for offset in 0...model.text.count {
            model.selection = TextSelection(insertionPoint: model.text.index(model.text.startIndex, offsetBy: offset))
            takeTurns()
            XCTAssertEqual(screen.caret, offset)
        }
        screen.type("xy")
        XCTAssertEqual(model.text, "é漢字abcdxy")
        screen.select(1..<2)
        let selection = try XCTUnwrap(model.selection as? TextSelection)
        XCTAssertEqual(selection.bounds(in: model.text), 1..<2)
    }

    func testTheSelectionIsThatOfTheTextThatIsHeld() throws {
        guard #available(macOS 15.0, *) else { throw XCTSkip("TextSelection") }
        let model = Model("12345678")
        let screen = try open(Form(model: model, transformation: Self.fours, followsSelection: true))
        func held() -> Range<Int>? { (model.selection as? TextSelection)?.bounds(in: model.text) }
        screen.select(2..<7)
        XCTAssertEqual(held(), 2..<6)
        XCTAssertEqual(screen.editor.selectedRange(), NSRange(2..<7))
        // Behind the space is the same place as before it, and the caret stays where it was put.
        screen.select(5..<5)
        XCTAssertEqual(held(), 4..<4)
        XCTAssertEqual(screen.caret, 5)
        screen.type("9")
        XCTAssertEqual(held(), 5..<5)
        check(screen, model, shows: "1234 9567 8", holds: "123495678", caret: 6)

        model.selection = TextSelection(1..<9, in: model.text)
        takeTurns()
        XCTAssertEqual(screen.editor.selectedRange(), NSRange(1..<11))
        // The app takes something away, and hears where that leaves the caret.
        screen.select(6..<6)
        XCTAssertEqual(held(), 5..<5)
        model.text = "1234568"
        takeTurns()
        XCTAssertEqual(held(), 5..<5)
        model.text = "4568"
        takeTurns()
        XCTAssertEqual(held(), 2..<2)
        XCTAssertEqual(screen.caret, 2)
        // A selection of a text there is no more of.
        model.text = "1"
        takeTurns()
        check(screen, model, shows: "1", holds: "1")
        model.text = "123456"
        model.selection = TextSelection(5..<5, in: "123456")
        takeTurns()
        check(screen, model, shows: "1234 56", holds: "123456", caret: 6)
    }
}
#endif
