import XCTest
@testable import ExpressiveUI

extension ExpressiveOutputTransformation {
    /// A card number in fours.
    fileprivate static var fours: Self {
        Self { text in
            for index in [4, 9, 14] where text.count > index { text.insert(" ", at: index) }
        }
    }

    /// The phone number of Google's own sample: (555) 123-4567.
    fileprivate static var phone: Self {
        Self { text in
            if text.count > 0 { text.insert("(", at: 0) }
            if text.count > 4 { text.insert(") ", at: 4) }
            if text.count > 9 { text.insert("-", at: 9) }
        }
    }
}

/// The tables in the comment of Compose's `OffsetMappingCalculator`.
final class ExpressiveTextMappingTests: XCTestCase {
    private func mapping(_ changes: (at: Int, removed: Int, inserted: Int)...) -> ExpressiveTextMapping {
        var mapping = ExpressiveTextMapping()
        for change in changes { mapping.record(at: change.at, removed: change.removed, inserted: change.inserted) }
        return mapping
    }

    private func check(
        _ mapping: ExpressiveTextMapping, shown: [ClosedRange<Int>], held: [ClosedRange<Int>],
        file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertEqual(shown.indices.map(mapping.shown), shown, file: file, line: line)
        XCTAssertEqual(held.indices.map(mapping.held), held, file: file, line: line)
    }

    func testInserting() {
        check(mapping((1, 0, 3)), shown: [0...0, 1...4, 5...5], held: [0...0, 1...1, 1...1, 1...1, 1...1, 2...2])
    }

    func testDeleting() {
        check(mapping((1, 3, 0)), shown: [0...0, 1...1, 1...1, 1...1, 1...1, 2...2], held: [0...0, 1...4, 5...5])
    }

    func testReplacingOneWithOne() {
        check(mapping((1, 1, 1)), shown: [0...0, 1...1, 2...2, 3...3], held: [0...0, 1...1, 2...2, 3...3])
    }

    func testReplacingOneWithSeveral() {
        check(mapping((1, 1, 2)), shown: [0...0, 1...1, 3...3, 4...4], held: [0...0, 1...1, 1...2, 2...2, 3...3])
    }

    func testReplacingSeveralWithFewer() {
        check(
            mapping((1, 3, 2)),
            shown: [0...0, 1...1, 1...3, 1...3, 3...3, 4...4], held: [0...0, 1...1, 1...4, 4...4, 5...5]
        )
    }

    func testInsertingTwice() {
        check(
            mapping((1, 0, 1), (4, 0, 1)),
            shown: [0...0, 1...2, 3...3, 4...5, 6...6], held: [0...0, 1...1, 1...1, 2...2, 3...3, 3...3, 4...4]
        )
    }

    func testReplacingTheSameTwice() {
        check(
            mapping((1, 2, 2), (1, 2, 2)),
            shown: [0...0, 1...1, 1...3, 3...3, 4...4], held: [0...0, 1...1, 1...3, 3...3, 4...4]
        )
    }
}

final class ExpressiveTextFieldBufferTests: XCTestCase {
    func testChangesFollowOnEachOther() {
        XCTAssertEqual(ExpressiveShownText("5551234567", .phone).shown, "(555) 123-4567")
        XCTAssertEqual(ExpressiveShownText("5", .phone).shown, "(5")
        XCTAssertEqual(ExpressiveShownText("", .phone).shown, "")
        XCTAssertEqual(ExpressiveShownText("1234567812345678", .fours).shown, "1234 5678 1234 5678")
        XCTAssertEqual(ExpressiveShownText("1234", .fours).shown, "1234")
    }

    func testAPositionOutsideTheTextIsBroughtToItsEnd() {
        var buffer = ExpressiveTextFieldBuffer("abc")
        buffer.insert("<", at: -4)
        buffer.insert(">", at: 40)
        XCTAssertEqual(buffer.text, "<abc>")
        buffer.delete(3..<90)
        XCTAssertEqual(buffer.text, "<ab")
        buffer.delete(7..<9)
        XCTAssertEqual(buffer.text, "<ab")
        buffer.replace(1..<3, with: "xyz")
        buffer.append("!")
        XCTAssertEqual(buffer.text, "<xyz!")
        XCTAssertEqual(buffer.count, 5)
    }

    /// Positions are characters and the mapping is in UTF-16 units.
    func testAnEmojiIsOneCharacter() {
        let text = ExpressiveShownText("👩‍🚀👋🏽b", ExpressiveOutputTransformation { $0.insert("-", at: 1) })
        XCTAssertEqual(text.shown, "👩‍🚀-👋🏽b")
        let astronaut = "👩‍🚀".utf16.count
        XCTAssertEqual(text.held((astronaut + 1)..<(astronaut + 1)), astronaut..<astronaut)
        XCTAssertEqual(text.edited(to: "👩‍🚀-b", caret: astronaut + 1).held, "👩‍🚀b")
    }
}

/// Typing in a field that shows more than it holds. The sequences on `12345678` were played on
/// Android, and `Holds … at …` read off its screen.
final class ExpressiveShownTextTests: XCTestCase {
    /// A platform field: it changes what it shows at the caret, and is then told what to show.
    private struct Field {
        let transformation: ExpressiveOutputTransformation
        var held: String
        var caret: Int
        var selected = 0
        /// Whatever a binding of the caller's does to what it is given.
        var tidy: (String) -> String = { $0 }

        init(_ held: String, _ transformation: ExpressiveOutputTransformation, caret: Int? = nil, selected: Int = 0) {
            self.held = held
            self.transformation = transformation
            self.selected = selected
            self.caret = caret ?? ExpressiveShownText(held, transformation).shown.utf16.count
        }

        var shown: String { ExpressiveShownText(held, transformation).shown }

        private mutating func change(_ range: Range<Int>, to replacement: String) {
            let text = ExpressiveShownText(held, transformation)
            var units = Array(text.shown.utf16)
            units.replaceSubrange(range, with: Array(replacement.utf16))
            let edit = text.edited(
                to: String(decoding: units, as: UTF16.self), caret: range.lowerBound + replacement.utf16.count
            )
            held = tidy(edit.held)
            let position = ExpressiveShownText.caret(edit.caret, from: edit.held, to: held)
            caret = ExpressiveShownText(held, transformation).shown(position..<position).lowerBound
            selected = 0
        }

        mutating func type(_ text: String) { change(caret..<(caret + selected), to: text) }
        mutating func delete() { change(selected > 0 ? caret..<(caret + selected) : max(caret - 1, 0)..<caret, to: "") }
        mutating func deleteForward() { change(caret..<min(caret + 1, shown.utf16.count), to: "") }
    }

    private func check(
        _ field: Field, holds: String, shows: String, caret: Int, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertEqual(field.held, holds, file: file, line: line)
        XCTAssertEqual(field.shown, shows, file: file, line: line)
        XCTAssertEqual(field.caret, caret, file: file, line: line)
    }

    func testTypingFromTheStart() {
        var field = Field("", .fours)
        for character in "123456789" { field.type(String(character)) }
        check(field, holds: "123456789", shows: "1234 5678 9", caret: 11)
        var phone = Field("", .phone)
        for character in "5551" { phone.type(String(character)) }
        check(phone, holds: "5551", shows: "(555) 1", caret: 7)
    }

    /// The space comes when there is something to put behind it, and goes with it.
    func testDeletingFromTheEnd() {
        var field = Field("12345", .fours)
        field.delete()
        check(field, holds: "1234", shows: "1234", caret: 4)
        field.delete()
        check(field, holds: "123", shows: "123", caret: 3)
        for _ in 0..<5 { field.delete() }
        check(field, holds: "", shows: "", caret: 0)
    }

    /// Android: `DEL` behind the space deletes nothing and steps over it, and the next one deletes the 4.
    func testDeletingBehindTheSpaceStepsOverIt() {
        var field = Field("12345678", .fours, caret: 5)
        field.delete()
        check(field, holds: "12345678", shows: "1234 5678", caret: 4)
        field.delete()
        check(field, holds: "1235678", shows: "1235 678", caret: 3)
        field.type("9")
        check(field, holds: "12395678", shows: "1239 5678", caret: 4)
    }

    /// Android: `FORWARD_DEL` in front of the space does nothing, however often.
    func testDeletingForwardStopsAtTheSpace() {
        var field = Field("12345678", .fours, caret: 4)
        field.deleteForward()
        field.deleteForward()
        check(field, holds: "12345678", shows: "1234 5678", caret: 4)
    }

    /// Android: a 9 typed behind the space gives `1234 9567 8` at 5, and the caret is behind the 9.
    func testTypingInTheMiddle() {
        for caret in [4, 5] {
            var field = Field("12345678", .fours, caret: caret)
            field.type("9")
            check(field, holds: "123495678", shows: "1234 9567 8", caret: 6)
        }
    }

    /// The caret is what tells one 1 from another.
    func testTypingWhatIsThereAlready() {
        for caret in 0...9 {
            var field = Field("11111111", .fours, caret: caret)
            field.type("1")
            let held = caret > 4 ? caret : caret + 1
            XCTAssertEqual(field.held, "111111111")
            XCTAssertEqual(field.caret, held + (held > 8 ? 2 : held > 4 ? 1 : 0), "typed at \(caret)")
        }
    }

    func testPasting() {
        var field = Field("1278", .fours, caret: 2)
        field.type("3456")
        check(field, holds: "12345678", shows: "1234 5678", caret: 7)
        // Over a selection that has a space in it.
        field = Field("12345678", .fours, caret: 3, selected: 3)
        field.type("00")
        check(field, holds: "12300678", shows: "1230 0678", caret: 6)
        field = Field("12345678", .fours, caret: 0, selected: 9)
        field.type("9")
        check(field, holds: "9", shows: "9", caret: 1)
    }

    func testDeletingASelection() {
        var field = Field("12345678", .fours, caret: 3, selected: 3)
        field.delete()
        check(field, holds: "123678", shows: "1236 78", caret: 3)
        // Nothing but the space.
        field = Field("12345678", .fours, caret: 4, selected: 1)
        field.delete()
        check(field, holds: "12345678", shows: "1234 5678", caret: 4)
    }

    /// A binding that takes only digits, sixteen of them.
    func testABindingThatTidiesKeepsTheCaret() {
        let digits: (String) -> String = { String($0.filter(\.isNumber).prefix(16)) }
        var field = Field("12345678", .fours, caret: 5)
        field.tidy = digits
        field.type("x")
        check(field, holds: "12345678", shows: "1234 5678", caret: 4)
        field.type("9 9-9")
        check(field, holds: "12349995678", shows: "1234 9995 678", caret: 8)
        field = Field("", .fours)
        field.tidy = digits
        field.type("1234 5678 1234 5678")
        check(field, holds: "1234567812345678", shows: "1234 5678 1234 5678", caret: 19)
        field.caret = 2
        field.type("0")
        check(field, holds: "1203456781234567", shows: "1203 4567 8123 4567", caret: 3)
    }

    /// A caret that is no help: autocorrection changes a word it has already left.
    func testAChangeAwayFromTheCaret() {
        let text = ExpressiveShownText("teh cat", ExpressiveOutputTransformation { $0.insert("\"", at: 0); $0.append("\"") })
        XCTAssertEqual(text.shown, "\"teh cat\"")
        let edit = text.edited(to: "\"the cat\"", caret: 8)
        XCTAssertEqual(edit.held, "the cat")
        XCTAssertEqual(edit.caret, 7)
        XCTAssertEqual(text.edited(to: "\"the cat\"", caret: 1).held, "the cat")
    }

    /// Text that is replaced, not added to: what is shown for it is all of it or none.
    func testReplacedText() {
        let text = ExpressiveShownText("a:b", ExpressiveOutputTransformation { $0.replace(1..<2, with: " → ") })
        XCTAssertEqual(text.shown, "a → b")
        XCTAssertEqual(text.held(2..<3), 1..<2)
        XCTAssertEqual(text.caretPosition(nearest: 2), 1)
        XCTAssertEqual(text.caretPosition(nearest: 3), 4)
        XCTAssertEqual(text.edited(to: "a →b", caret: 3).held, "ab")
    }

    func testDeletedTextIsHeldAllTheSame() {
        let text = ExpressiveShownText("1.234", ExpressiveOutputTransformation { $0.delete(1..<2) })
        XCTAssertEqual(text.shown, "1234")
        XCTAssertEqual(text.edited(to: "12345", caret: 5).held, "1.2345")
        XCTAssertEqual(text.held(0..<4), 0..<5)
    }

    /// The caret goes to either side of what was inserted and never in it.
    func testTheCaretIsKeptOutOfWhatWasInserted() {
        let text = ExpressiveShownText("5551234567", .phone)
        XCTAssertEqual((0...14).map { text.caretPosition(nearest: $0) }, [0, 1, 2, 3, 4, 6, 6, 7, 8, 9, 10, 11, 12, 13, 14])
        // An arrow key moves it one place at a time, and goes across whichever way it came.
        XCTAssertEqual(text.caretPosition(nearest: 5, from: 4), 6)
        XCTAssertEqual(text.caretPosition(nearest: 5, from: 6), 4)
    }

    func testAnEmptyTextIsNoTrouble() {
        let text = ExpressiveShownText("", .phone)
        XCTAssertEqual(text.edited(to: "", caret: 0).held, "")
        XCTAssertEqual(text.edited(to: "5", caret: 99).held, "5")
        XCTAssertEqual(text.edited(to: "5", caret: -1).held, "5")
        XCTAssertEqual(text.shown(0..<0), 0..<0)
        XCTAssertEqual(text.caretPosition(nearest: 0), 0)
        XCTAssertEqual(ExpressiveShownText.caret(4, from: "", to: ""), 0)
    }

    func testHalfAnEmojiIsNeverLeft() {
        let text = ExpressiveShownText("a😀b", ExpressiveOutputTransformation { $0.append("!") })
        // The two share their first half.
        let edit = text.edited(to: "a😁b!", caret: 3)
        XCTAssertEqual(edit.held, "a😁b")
        XCTAssertEqual(edit.caret, 3)
        // These share their second.
        XCTAssertEqual(ExpressiveShownText("a\u{1F600}b", ExpressiveOutputTransformation { _ in })
            .edited(to: "a\u{1FA00}b", caret: 3).held, "a\u{1FA00}b")
    }
}
