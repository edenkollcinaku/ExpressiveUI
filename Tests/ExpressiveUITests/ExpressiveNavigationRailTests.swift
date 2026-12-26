#if os(macOS)
import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveNavigationRailTests: XCTestCase {
    private func rail<Header: View>(
        direction: LayoutDirection = .leftToRight, labels: [CGFloat?] = [34, 40, 48], alwaysShowLabel: Bool = true,
        @ViewBuilder header: @escaping (FrameLog) -> Header
    ) -> FrameLog {
        layOut(in: CGSize(width: 402, height: 800), direction: direction) { log in
            HStack(spacing: 0) {
                ExpressiveNavigationRail(alwaysShowLabel: alwaysShowLabel) {
                    header(log)
                } content: {
                    MeasuredDestinations(log: log, labels: labels)
                }
                .logFrame("rail", to: log)
                Color.clear.logFrame("page", to: log)
            }
        }
    }

    /// What `uiautomator` reports of the same rail on a phone, less the 24dp of its status bar.
    func testTheRailOnAPhone() {
        let log = rail { log in
            Color.clear.frame(width: 48, height: 48).logFrame("menu", to: log)
            Color.clear.frame(width: 56, height: 56).logFrame("fab", to: log)
        }
        XCTAssertEqual(log["rail"], CGRect(x: 0, y: 0, width: 80, height: 800))
        XCTAssertEqual(log["page"].minX, 80)
        XCTAssertEqual(log["menu"], CGRect(x: 16, y: 4, width: 48, height: 48))
        XCTAssertEqual(log["fab"], CGRect(x: 12, y: 56, width: 56, height: 56))
        for index in 0..<3 {
            XCTAssertEqual(log["item\(index)"], CGRect(x: 0, y: 128 + CGFloat(index) * 60, width: 80, height: 56))
            XCTAssertEqual(log["icon\(index)"].minY, log["item\(index)"].minY + 4)
            XCTAssertEqual(log["label\(index)"].minY, log["item\(index)"].minY + 36)
        }
    }

    func testWithoutAHeaderTheItemsBeginAtTheTop() {
        XCTAssertEqual(rail { _ in EmptyView() }["item0"].minY, 4)
    }

    func testTheRailIsOnTheRightInARightToLeftLayout() {
        XCTAssertEqual(rail(direction: .rightToLeft) { _ in EmptyView() }["rail"].minX, 322)
    }

    /// `IndicatorVerticalPaddingNoLabel`: a circle, where a bar has a pill.
    func testAnItemWithoutALabelHasACircle() {
        let item = ExpressiveNavigationItemGeometry.baseline(
            icon: CGSize(width: 24, height: 24), label: nil, width: nil, minWidth: 80, minHeight: 56,
            circlesUnlabelledIcon: true, alwaysShowsLabel: true, selection: 1
        )
        XCTAssertEqual(item.size, CGSize(width: 80, height: 56))
        XCTAssertEqual(item.indicator, CGRect(x: 12, y: 0, width: 56, height: 56))
        XCTAssertEqual(item.icon, CGPoint(x: 28, y: 16))
    }

    func testTheIconsWithoutTheirLabelsWaitInTheMiddle() {
        let log = rail(alwaysShowLabel: false) { _ in EmptyView() }
        XCTAssertEqual(log["icon0"].minY - log["item0"].minY, 4)
        XCTAssertEqual(log["icon1"].minY - log["item1"].minY, 16)
    }

    func testAWideLabelMakesTheRailWider() {
        XCTAssertEqual(rail(labels: [34, 100]) { _ in EmptyView() }["rail"].width, 100)
    }

    // MARK: Use

    /// The destinations are the tabs of one bar. The menu button over them is not one of them.
    func testOnlyTheDestinationsAreTabs() {
        let items = [ExpressiveNavigationBarItem(value: 0, systemImage: "house", label: "Home")]
        let rail = ExpressiveNavigationRail(selection: .constant(0), items: items) { Button("Menu") {} }
        XCTAssertEqual(readsAsTab("Home", in: rail), true)
        XCTAssertEqual(readsAsTab("Menu", in: rail), false)
        XCTAssertEqual(readsAsTab("Home", in: ExpressiveNavigationBar(selection: .constant(0), items: items)), true)
        XCTAssertEqual(readsAsTab("Home", in: ExpressiveShortNavigationBar(selection: .constant(0), items: items)), true)
    }

    func testASecondTapOnTheCurrentDestination() {
        var reselected: [Int] = []
        let rail = ExpressiveNavigationRail(
            selection: .constant(4), items: [.init(value: 4, systemImage: "house", label: "Home")]
        ) {
            Text("Header")
        } onReselect: {
            reselected.append($0)
        }
        XCTAssertTrue(pressWithVoiceOver("Home", in: rail))
        XCTAssertEqual(reselected, [4])
    }
}
#endif
