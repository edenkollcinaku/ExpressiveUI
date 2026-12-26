import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveMenuShapesTests: XCTestCase {
    private let corners = ExpressiveCornerScale()

    private func group(_ index: Int, of count: Int) -> ExpressiveCornerShape {
        ExpressiveMenuShapes.group(index: index, count: count, in: corners)
    }

    private func item(_ index: Int, of count: Int) -> ExpressiveCornerShape {
        ExpressiveMenuShapes.item(index: index, count: count, in: corners)
    }

    func testALoneGroupIsRoundAtBothEnds() {
        XCTAssertEqual(group(0, of: 1), ExpressiveCornerShape(16))
    }

    /// The ends of a run face the outside with the outer radius and each other with the inner one,
    /// which is what makes a stack of groups read as one card cut into pieces.
    func testARunOfGroupsRoundsOnlyItsOutsideEdges() {
        XCTAssertEqual(group(0, of: 3), ExpressiveCornerShape(top: 16, bottom: 8))
        XCTAssertEqual(group(1, of: 3), ExpressiveCornerShape(8))
        XCTAssertEqual(group(2, of: 3), ExpressiveCornerShape(top: 8, bottom: 16))
    }

    func testItemsFollowTheSameRuleAtTheirOwnRadii() {
        XCTAssertEqual(item(0, of: 3), ExpressiveCornerShape(top: 12, bottom: 4))
        XCTAssertEqual(item(1, of: 3), ExpressiveCornerShape(4))
        XCTAssertEqual(item(2, of: 3), ExpressiveCornerShape(top: 4, bottom: 12))
    }

    /// Compose's `defaultMenuStandaloneItemShapes` has the small corner, where a group on its own
    /// has the large one.
    func testAnItemOnItsOwnIsTheExceptionToTheRule() {
        XCTAssertEqual(item(0, of: 1), ExpressiveCornerShape(4))
    }

    func testAnItemThatIsOnIsRoundAllTheWayRound() {
        XCTAssertEqual(ExpressiveMenuShapes.selectedItem(in: corners), ExpressiveCornerShape(12))
    }

    /// Dividers and views of the caller's sit between items without breaking up the run.
    func testOnlyItemsTakeAPlaceInTheRun() {
        let items: [ExpressiveMenuItem] = [
            .custom { EmptyView() }, .init("One") {}, .divider, .init("Two", isOn: .constant(false)),
        ]
        let chips = ExpressiveMenuItems.places(in: items, where: \.isRow)
        XCTAssertEqual(chips.count, 2)
        XCTAssertEqual(chips.indices, [1: 0, 3: 1])
        // In the baseline menu a plain item is a row, and the chips are a run without it.
        XCTAssertEqual(ExpressiveMenuItems.places(in: items, where: \.isToggle).indices, [3: 0])
        XCTAssertEqual(ExpressiveMenuItems.places(in: [], where: \.isRow).count, 0)
    }
}
