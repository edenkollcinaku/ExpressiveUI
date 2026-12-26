#if os(macOS)
import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveShortNavigationBarTests: XCTestCase {
    private typealias Columns = ExpressiveNavigationRow.Columns
    private typealias Geometry = ExpressiveNavigationItemGeometry
    private let icon = CGSize(width: 24, height: 24)

    private func bar(
        _ arrangement: ExpressiveShortNavigationBarArrangement = .equalWeight,
        _ iconPosition: ExpressiveNavigationIconPosition = .top,
        direction: LayoutDirection = .leftToRight, labels: [CGFloat?] = [34, 40, 48], labelHeight: CGFloat = 16
    ) -> FrameLog {
        layOut(in: CGSize(width: 402, height: 300), direction: direction) { log in
            VStack(spacing: 0) {
                ExpressiveShortNavigationBar(arrangement: arrangement, iconPosition: iconPosition) {
                    MeasuredDestinations(log: log, labels: labels, labelHeight: labelHeight)
                }
                .logFrame("bar", to: log)
                Spacer(minLength: 0)
            }
        }
    }

    // MARK: The bar on a phone 402dp wide, as `uiautomator` reports it

    func testIconsOnTop() {
        let log = bar()
        XCTAssertEqual(log["bar"], CGRect(x: 0, y: 0, width: 402, height: 64))
        for index in 0..<3 {
            XCTAssertEqual(log["item\(index)"], CGRect(x: CGFloat(index) * 134, y: 0, width: 134, height: 64))
            XCTAssertEqual(log["icon\(index)"].minY, 10)
            XCTAssertEqual(log["label\(index)"].minY, 42)
        }
    }

    func testIconsBesideTheLabelsInTheMiddle() {
        let log = bar(.centered, .leading)
        for (index, frame) in [(49.7, 94.0), (143.7, 100), (244, 108)].enumerated() {
            XCTAssertEqual(log["item\(index)"].minX, frame.0, accuracy: 0.7)
            XCTAssertEqual(log["item\(index)"].width, frame.1, accuracy: 0.7)
            XCTAssertEqual(log["item\(index)"].height, 64)
        }
        XCTAssertEqual(log["icon0"].minX, 65.7, accuracy: 0.7)
        XCTAssertEqual(log["label0"].minX, 93.7, accuracy: 0.7)
        XCTAssertEqual(log["icon0"].minY, 20)
        XCTAssertEqual(log["label0"].minY, 24)
    }

    func testRightToLeft() {
        let log = bar(.centered, .leading, direction: .rightToLeft)
        XCTAssertGreaterThan(log["item0"].minX, log["item2"].maxX)
        XCTAssertGreaterThan(log["icon0"].minX, log["label0"].maxX)
    }

    /// Every item is as high as the highest, and the icons stay in line.
    func testOneTallLabelMakesEveryItemHigher() {
        let log = bar(labelHeight: 32)
        XCTAssertEqual(log["bar"].height, 80)
        for index in 0..<3 {
            XCTAssertEqual(log["item\(index)"].height, 80)
            XCTAssertEqual(log["icon\(index)"].minY, 10)
        }
    }

    func testABarWithNothingInIt() {
        XCTAssertEqual(bar(labels: [])["bar"], CGRect(x: 0, y: 0, width: 402, height: 64))
        XCTAssertEqual(bar(.centered, .leading, labels: [])["bar"], CGRect(x: 0, y: 0, width: 402, height: 64))
    }

    // MARK: Arrangement

    private func columns(_ naturalWidths: [CGFloat], in width: CGFloat?) -> Columns {
        Columns(
            arrangement: .centered, spacing: 0, count: naturalWidths.count, width: width,
            naturalWidths: { naturalWidths }
        )
    }

    /// `calculateCenteredContentHorizontalPadding`: 60% of the bar for three, 70 for four, and so on.
    func testCentredDestinationsTakeMoreOfTheBarTheMoreThereAre() {
        for (count, share) in [(3, 0.6), (4, 0.7), (5, 0.8), (6, 0.9), (7, 1), (9, 1)] {
            let columns = columns(Array(repeating: 10, count: count), in: 1000)
            XCTAssertEqual(columns.widths.reduce(0, +), 1000 * share, accuracy: 0.001)
            XCTAssertEqual(columns.starts[0], 500 * (1 - share), accuracy: 0.001)
            XCTAssertEqual(Set(columns.widths.map { ($0 * 100).rounded() }).count, 1)
        }
    }

    func testAWideLabelTakesFromTheMarginsAndNotFromItsNeighbours() {
        let columns = columns([100, 300, 100], in: 1000)
        XCTAssertEqual(columns.widths, [200, 300, 200])
        XCTAssertEqual(columns.starts, [150, 350, 650])
    }

    func testNoDestinationIsWiderThanAnEqualShare() {
        let columns = columns([100, 900, 100], in: 900)
        XCTAssertEqual(columns.widths, [180, 300, 180])
        XCTAssertEqual(columns.end + columns.starts[0], 900, accuracy: 0.001)
    }

    func testWithoutAWidthTheItemsHaveTheirOwn() {
        XCTAssertEqual(columns([50, 60], in: nil).widths, [50, 60])
        XCTAssertEqual(columns([], in: 400), Columns(arrangement: .equalWeight, spacing: 0, count: 0, width: 400) { [] })
    }

    // MARK: Item

    func testThePillAroundAnIconAndItsLabel() {
        let label = CGSize(width: 40, height: 16)
        func item(_ selection: CGFloat) -> Geometry {
            .iconBesideLabel(icon: icon, label: label, width: 120, height: 64, selection: selection)
        }
        XCTAssertEqual(item(1).stateLayer, CGRect(x: 10, y: 12, width: 100, height: 40))
        XCTAssertEqual(item(0.5).indicator, CGRect(x: 35, y: 12, width: 50, height: 40))
        XCTAssertEqual(item(0).icon, CGPoint(x: 26, y: 20))
        XCTAssertEqual(item(0).label, CGPoint(x: 54, y: 24))
    }

    func testThePillStaysInItsItem() {
        let item = Geometry.iconBesideLabel(
            icon: icon, label: CGSize(width: 92, height: 16), width: 120, height: 64, selection: 1.2
        )
        XCTAssertEqual(item.stateLayer.width, 120)
        XCTAssertEqual(item.indicator.width, 120)
    }

    func testAnItemWithoutALabel() {
        XCTAssertEqual(
            Geometry.iconOnTop(icon: icon, label: nil, width: 134, height: 64, selection: 1).indicator,
            CGRect(x: 39, y: 16, width: 56, height: 32)
        )
        XCTAssertEqual(
            Geometry.iconBesideLabel(icon: icon, label: nil, width: 134, height: 64, selection: 1).indicator,
            CGRect(x: 39, y: 12, width: 56, height: 40)
        )
    }
}
#endif
