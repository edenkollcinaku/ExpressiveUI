import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveFABMenuTests: XCTestCase {
    private typealias Stagger = ExpressiveFABMenuStagger

    // MARK: - The order they come in

    /// One at a time from the FAB up, and the last two together, because an integer's spring is done
    /// once it is within one of its end.
    func testOpening() {
        let shown = stride(from: CGFloat(0), through: 6, by: 0.5).map { Stagger.shown($0, of: 6, isOpen: true) }
        XCTAssertEqual(shown, [0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 6, 6, 6])
    }

    /// The top one goes at once, and the last two together again.
    func testClosing() {
        XCTAssertEqual(Stagger.shown(6, of: 6, isOpen: false), 6)
        XCTAssertEqual(Stagger.shown(5.99, of: 6, isOpen: false), 5)
        XCTAssertEqual(Stagger.shown(2.1, of: 6, isOpen: false), 2)
        XCTAssertEqual(Stagger.shown(1, of: 6, isOpen: false), 0)
        XCTAssertEqual(Stagger.shown(0, of: 6, isOpen: false), 0)
    }

    func testMenusWithNothingToStagger() {
        XCTAssertEqual(Stagger.shown(0, of: 0, isOpen: true), 0)
        XCTAssertEqual(Stagger.shown(0, of: 1, isOpen: true), 1)
        XCTAssertEqual(Stagger.shown(1, of: 1, isOpen: false), 0)
        XCTAssertEqual(Stagger.shown(-0.2, of: 6, isOpen: false), 0, "a spring can undershoot")
        XCTAssertEqual(Stagger.shown(.nan, of: 6, isOpen: true), 6)
    }

    // MARK: - Layout

    /// Closed it is the FAB and nothing more, or a menu in a row would hold the row open.
    func testAClosedMenuIsTheSizeOfItsFAB() {
        XCTAssertEqual(fabSize(of: menu(count: 6, isOpen: false)), CGSize(width: 56, height: 56))
        XCTAssertEqual(fabSize(of: menu(count: 6, isOpen: false, size: .large)), CGSize(width: 96, height: 96))
    }

    /// 56 an item and 4 between them, then 8 and the FAB. The reference app has the first item at 414
    /// and the bottom of the FAB at 834.
    func testAnOpenMenu() {
        XCTAssertEqual(fabSize(of: menu(count: 6, isOpen: true)).height, 420)
        XCTAssertEqual(fabSize(of: menu(count: 1, isOpen: true)).height, 56 + 8 + 56)
        // A large FAB closes down to 56 at the top of its own 96.
        XCTAssertEqual(fabSize(of: menu(count: 1, isOpen: true, size: .large)).height, 56 + 8 + 96)
    }

    func testAMenuTallerThanItsSpaceStaysInIt() {
        XCTAssertEqual(fabSize(of: menu(count: 30, isOpen: true), in: CGSize(width: 400, height: 700)).height, 700)
    }

    func testAnEmptyMenuIsJustItsFAB() {
        XCTAssertEqual(fabSize(of: menu(count: 0, isOpen: true)).width, 56)
    }

    /// Google's sample cuts a wrapped label down to its longest line, so that there is no more space after
    /// it than after any other. The lines of this one do not fill the 180 there is for them.
    func testALongLabelWraps() {
        let item = ExpressiveFABMenuItem(
            systemImage: "tag", label: "A label that is a good deal too long for one line of a menu", action: {}
        )
        let size = fabSize(of: ExpressiveFABMenu(isOpen: .constant(true), items: [item]), in: CGSize(width: 260, height: 1000))
        XCTAssertEqual(size.width, 240, accuracy: 4)
        XCTAssertGreaterThan(size.height, 56 + 8 + 56)
    }

    // MARK: - Call sites

    /// Every way of making one, the original two included.
    func testEveryInitialiser() {
        let items = [
            ExpressiveFABMenuItem(systemImage: "tag", label: "Label") {},
            ExpressiveFABMenuItem(label: Text(verbatim: "Own"), containerColor: .red) {} icon: { Circle() },
        ]
        let plain = ExpressiveFABMenu(
            systemImage: "plus", accessibilityLabel: "Open menu", closeAccessibilityLabel: "Close menu", items: items
        )
        XCTAssertEqual(fabSize(of: plain), CGSize(width: 56, height: 56))
        let bound = ExpressiveFABMenu(isOpen: .constant(true), systemImage: "plus", items: items)
        let own = ExpressiveFABMenu(isOpen: .constant(true), items: items) { Image(systemName: $0 > 0.5 ? "xmark" : "plus") }
        XCTAssertEqual(fabSize(of: bound).height, 56 + 4 + 56 + 8 + 56)
        XCTAssertEqual(fabSize(of: own), fabSize(of: bound))
    }

    private func menu(count: Int, isOpen: Bool, size: ExpressiveFABSize = .baseline) -> some View {
        ExpressiveFABMenu(
            isOpen: .constant(isOpen), size: size,
            items: (0..<count).map { _ in ExpressiveFABMenuItem(systemImage: "tag", label: "Label") {} }
        )
    }
}
