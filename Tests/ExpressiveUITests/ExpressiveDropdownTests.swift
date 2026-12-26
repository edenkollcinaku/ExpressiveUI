import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveDropdownPositionTests: XCTestCase {
    /// An iPhone 18 Pro, with its bars.
    private func geometry(
        field: CGRect, menu: CGSize = CGSize(width: 280, height: 256), keyboard: CGFloat = 0,
        direction: LayoutDirection = .leftToRight
    ) -> ExpressivePopupGeometry {
        let window = CGSize(width: 402, height: 874)
        let bottom = max(keyboard, 34)
        return ExpressivePopupGeometry(
            anchor: field, popup: menu, window: window,
            safeArea: CGRect(x: 0, y: 62, width: window.width, height: window.height - 62 - bottom),
            layoutDirection: direction
        )
    }

    private func field(y: CGFloat) -> CGRect { CGRect(x: 16, y: y, width: 280, height: 56) }

    func testGoesUnderTheField() {
        let placement = ExpressiveDropdownPosition.placement(in: geometry(field: field(y: 80)))
        XCTAssertEqual(placement.origin, CGPoint(x: 16, y: 136))
        XCTAssertEqual(placement.transformOrigin, UnitPoint(x: 0.5, y: 0))
    }

    func testGoesOverAFieldWithNoRoomUnderIt() {
        let placement = ExpressiveDropdownPosition.placement(in: geometry(field: field(y: 600)))
        XCTAssertEqual(placement.origin, CGPoint(x: 16, y: 344))
        XCTAssertEqual(placement.transformOrigin, UnitPoint(x: 0.5, y: 1))
    }

    func testStaysUnderTheFieldDownToTheEdgeOfTheSafeArea() {
        // 840 is where the safe area ends. The margin of 48 is for the height, not for this.
        XCTAssertEqual(ExpressiveDropdownPosition.placement(in: geometry(field: field(y: 528))).origin.y, 584)
        XCTAssertEqual(ExpressiveDropdownPosition.placement(in: geometry(field: field(y: 529))).origin.y, 273)
    }

    func testTheKeyboardIsInTheWay() {
        let field = field(y: 300)
        XCTAssertEqual(ExpressiveDropdownPosition.placement(in: geometry(field: field)).origin.y, 356)
        XCTAssertEqual(ExpressiveDropdownPosition.placement(in: geometry(field: field, keyboard: 336)).origin.y, 44)
        // 300 less the bar and the margin over it, against 538 less 356 and the margin under it.
        XCTAssertEqual(ExpressiveDropdownPosition.maxHeight(in: geometry(field: field)), 436)
        XCTAssertEqual(ExpressiveDropdownPosition.maxHeight(in: geometry(field: field, keyboard: 336)), 190)
    }

    func testAsTallAsItMayBeItNeverCoversTheField() {
        for keyboard in [CGFloat(0), 336] {
            for y in stride(from: CGFloat(62), through: 482, by: 7) {
                let field = field(y: y)
                var geometry = geometry(field: field, keyboard: keyboard)
                geometry.popup.height = ExpressiveDropdownPosition.maxHeight(in: geometry)
                let menu = CGRect(
                    origin: ExpressiveDropdownPosition.placement(in: geometry).origin, size: geometry.popup
                )
                XCTAssertFalse(menu.intersects(field), "\(menu) over \(field)")
                XCTAssertGreaterThanOrEqual(menu.minY, geometry.safeArea.minY)
                XCTAssertLessThanOrEqual(menu.maxY, geometry.safeArea.maxY)
            }
        }
    }

    func testAFieldThatHasScrolledAwayLeavesTheWholeWindow() {
        let above = geometry(field: field(y: -200))
        XCTAssertEqual(ExpressiveDropdownPosition.maxHeight(in: above), 778 - 96)
        XCTAssertEqual(ExpressiveDropdownPosition.placement(in: above).origin.y, 48)
        XCTAssertEqual(ExpressiveDropdownPosition.placement(in: geometry(field: field(y: 1200))).origin.y, 536)
        // Longer than there is room for: in the middle.
        let long = geometry(field: field(y: 1200), menu: CGSize(width: 280, height: 800))
        XCTAssertEqual(ExpressiveDropdownPosition.placement(in: long).origin.y, 20)
    }

    func testNoRoomAtAll() {
        var geometry = geometry(field: CGRect(x: 0, y: 40, width: 280, height: 56))
        geometry.safeArea = CGRect(x: 0, y: 0, width: 402, height: 100)
        XCTAssertEqual(ExpressiveDropdownPosition.maxHeight(in: geometry), 0)
    }

    func testAMenuOfItsOwnWidthLinesUpWithAnEndOfTheField() {
        let menu = CGSize(width: 120, height: 100)
        let field = CGRect(x: 300, y: 80, width: 90, height: 56)
        let leading = CGRect(x: 100, y: 80, width: 200, height: 56)
        func x(_ field: CGRect, _ menu: CGSize, _ direction: LayoutDirection) -> CGFloat {
            ExpressiveDropdownPosition.placement(in: geometry(field: field, menu: menu, direction: direction)).origin.x
        }
        XCTAssertEqual(x(leading, menu, .leftToRight), 100)
        XCTAssertEqual(x(leading, menu, .rightToLeft), 180)
        XCTAssertEqual(x(field, menu, .leftToRight), 270, "it would run off the window")
        XCTAssertEqual(x(field, CGSize(width: 395, height: 100), .leftToRight), 7, "neither end will do")
    }
}

final class ExpressiveDropdownFilterTests: XCTestCase {
    private func matches(_ text: String, _ options: [String]) -> [String] {
        options.filter { ExpressiveDropdownFilter.subsequence.match($0, text) != nil }
    }

    /// Some of the options in the sample, and what Android showed for "an".
    func testOffersWhatAndroidDoes() {
        let options = ["Android", "Base", "Cupcake", "Ice Cream Sandwich", "Jelly Bean", "Vanilla Ice Cream", "Oreo"]
        XCTAssertEqual(matches("an", options), ["Android", "Ice Cream Sandwich", "Jelly Bean", "Vanilla Ice Cream"])
        XCTAssertEqual(matches("", options), options)
        XCTAssertEqual(matches("anzz", options), [])
        XCTAssertEqual(matches("Oreo ", options), [])
        XCTAssertEqual(matches("a", []), [])
    }

    private func underlined(_ option: String, _ text: String) throws -> [String] {
        let label = try XCTUnwrap(ExpressiveDropdownFilter.subsequence.label(for: option, matching: text))
        XCTAssertEqual(String(label.characters), option)
        return label.runs.filter { $0.underlineStyle != nil }.map { String(label[$0.range].characters) }
    }

    func testUnderlinesTheLettersInOrder() throws {
        XCTAssertEqual(try underlined("Android", "AN"), ["An"])
        XCTAssertEqual(try underlined("Ice Cream Sandwich", "an"), ["a", "n"])
        XCTAssertEqual(try underlined("Android", ""), [])
        XCTAssertEqual(try underlined("aaa", "aaa"), ["aaa"])
        XCTAssertNil(ExpressiveDropdownFilter.subsequence.label(for: "aaa", matching: "aaaa"))
    }

    func testAFilterOfTheCallersOwn() throws {
        let prefix = ExpressiveDropdownFilter { option, text in
            option.hasPrefix(text) ? [option.startIndex..<option.index(option.startIndex, offsetBy: text.count)] : nil
        }
        XCTAssertNil(prefix.label(for: "Jelly Bean", matching: "Bean"))
        XCTAssertNotNil(prefix.label(for: "Jelly Bean", matching: "Jelly"))
        XCTAssertEqual(ExpressiveDropdownFilter.none.label(for: "Oreo", matching: "x"), AttributedString("Oreo"))

        // Parts that overlap, or come in the wrong order, are drawn as far as they make sense.
        let muddled = ExpressiveDropdownFilter { option, _ in
            let middle = option.index(option.startIndex, offsetBy: 2)
            return [middle..<option.endIndex, option.startIndex..<middle]
        }
        XCTAssertEqual(String(try XCTUnwrap(muddled.label(for: "Oreo", matching: "")).characters), "Oreo")
    }
}

final class ExpressiveDropdownKeyboardTests: XCTestCase {
    private let rows = [0, 2, 3].map { ExpressiveSubmenus.ID(item: $0) }

    private func opened(isEditable: Bool, with key: ExpressiveDropdownKeyboard.Key = .enter) -> ExpressiveDropdownKeyboard {
        var keyboard = ExpressiveDropdownKeyboard()
        XCTAssertEqual(keyboard.press(key, isExpanded: false, isEditable: isEditable), .toggle)
        keyboard.rowsChanged(to: rows)
        return keyboard
    }

    /// As the phone does it: the first item has the focus as soon as the menu is open.
    func testAMenuOpenedFromTheKeyboardStartsAtItsFirstItem() {
        for key in [ExpressiveDropdownKeyboard.Key.enter, .space] {
            var keyboard = opened(isEditable: false, with: key)
            XCTAssertEqual(keyboard.highlight.item, rows[0])
            XCTAssertEqual(keyboard.press(.next, isExpanded: true, isEditable: false), .handled)
            XCTAssertEqual(keyboard.highlight.item, rows[1], "a disabled item is not among the rows")
            XCTAssertEqual(keyboard.press(.enter, isExpanded: true, isEditable: false), .handled)
            XCTAssertEqual(keyboard.highlight.activations, 1)
        }
    }

    func testTheMenuOfAFieldBeingTypedInWaitsForAnArrow() {
        var keyboard = opened(isEditable: true)
        XCTAssertNil(keyboard.highlight.item)
        XCTAssertEqual(keyboard.press(.enter, isExpanded: true, isEditable: true), .toggle)
        XCTAssertEqual(keyboard.press(.next, isExpanded: true, isEditable: true), .handled)
        XCTAssertEqual(keyboard.highlight.item, rows[0])
    }

    func testTheSpaceBarTypesASpaceUntilAnItemIsReached() {
        var keyboard = opened(isEditable: true)
        XCTAssertEqual(keyboard.press(.space, isExpanded: true, isEditable: true), .ignored)
        _ = keyboard.press(.previous, isExpanded: true, isEditable: true)
        XCTAssertEqual(keyboard.press(.space, isExpanded: true, isEditable: true), .handled)
        XCTAssertEqual(keyboard.highlight.activations, 1)
    }

    func testStopsAtTheEnds() {
        var keyboard = opened(isEditable: false)
        _ = keyboard.press(.previous, isExpanded: true, isEditable: false)
        XCTAssertEqual(keyboard.highlight.item, rows[0])
        for _ in 0..<5 { _ = keyboard.press(.next, isExpanded: true, isEditable: false) }
        XCTAssertEqual(keyboard.highlight.item, rows[2])
    }

    func testAMenuThatIsShutLeavesTheKeysToThePage() {
        var keyboard = ExpressiveDropdownKeyboard()
        for key in [ExpressiveDropdownKeyboard.Key.next, .previous, .other] {
            XCTAssertEqual(keyboard.press(key, isExpanded: false, isEditable: false), .ignored)
        }
    }

    func testTypingGoesOnWithTheMenuOpen() {
        var keyboard = opened(isEditable: true)
        _ = keyboard.press(.next, isExpanded: true, isEditable: true)
        XCTAssertEqual(keyboard.press(.other, isExpanded: true, isEditable: true), .ignored)
        XCTAssertNil(keyboard.highlight.item)
    }

    func testAKeyThatMeansNothingLeavesTheItemHighlighted() {
        var keyboard = opened(isEditable: false)
        _ = keyboard.press(.next, isExpanded: true, isEditable: false)
        XCTAssertEqual(keyboard.press(.other, isExpanded: true, isEditable: false), .ignored)
        XCTAssertEqual(keyboard.highlight.item, rows[1])
    }

    func testEscapeClosesTheMenuAndIsOtherwiseThePages() {
        for isEditable in [false, true] {
            var keyboard = opened(isEditable: isEditable)
            XCTAssertEqual(keyboard.press(.escape, isExpanded: true, isEditable: isEditable), .close)
            XCTAssertEqual(keyboard.press(.escape, isExpanded: false, isEditable: isEditable), .ignored)
        }
    }

    func testAnItemThatIsFilteredAwayIsNotHighlighted() {
        var keyboard = opened(isEditable: true)
        for _ in 0..<3 { _ = keyboard.press(.next, isExpanded: true, isEditable: true) }
        keyboard.rowsChanged(to: [rows[0]])
        XCTAssertNil(keyboard.highlight.item)
        keyboard.rowsChanged(to: [])
        _ = keyboard.press(.next, isExpanded: true, isEditable: true)
        XCTAssertNil(keyboard.highlight.item)
    }

    func testClosingForgetsThePlace() {
        var keyboard = opened(isEditable: false)
        keyboard.menuClosed()
        XCTAssertNil(keyboard.highlight.item)
        keyboard.rowsChanged(to: rows)
        XCTAssertNil(keyboard.highlight.item, "it was opened with a finger this time")
    }
}

@MainActor
final class ExpressiveDropdownFieldTests: XCTestCase {
    private struct Country: Hashable {
        let name: String
    }

    private let countries = [Country(name: "Albania"), Country(name: "Kosovo")]

    private func height<V: View>(_ view: V) -> CGFloat {
        #if os(macOS)
        NSHostingView(rootView: view.frame(width: 280)).fittingSize.height
        #else
        UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: 280, height: 1000)).height
        #endif
    }

    /// Each way of calling it that Docs/DropdownField.md gives, and that the closure on its own is the
    /// title and not the icon.
    func testIsAsTallAsATextField() {
        let country = Binding<Country?>.constant(countries[0])
        let certain = Binding.constant(countries[0])
        XCTAssertEqual(height(ExpressiveDropdownField("Size", selection: .constant("M"), options: ["S", "M"])), 56)
        XCTAssertEqual(height(ExpressiveDropdownField("Country", selection: country, options: countries) { $0.name }), 56)
        XCTAssertEqual(
            height(ExpressiveDropdownField("Country", selection: certain, options: countries, variant: .outlined) {
                $0.name
            } leadingIcon: {
                Image(systemName: "globe")
            }),
            64
        )
        XCTAssertEqual(height(ExpressiveDropdownField("City", text: .constant(""), options: ["Tirana"])), 56)
    }

    /// An optional value could be taken for one that always is there, and the field would say "nil".
    func testAnOptionalSelectionIsEmptyWhileItIsNil() {
        let none = Binding<String?>.constant(nil)
        let sizes = ["S", "M"]
        XCTAssertTrue(type(of: ExpressiveDropdownField("Size", selection: none, options: [])) == ExpressiveDropdownField<String, EmptyView>.self)
        XCTAssertTrue(type(of: ExpressiveDropdownField("Size", selection: none, options: sizes)) == ExpressiveDropdownField<String, EmptyView>.self)
    }
}
