import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveMenuPositionTests: XCTestCase {
    /// The numbers in this file that say so were read off an Android phone 402 by 826, showing a menu
    /// 120 by 148 from a view 60 by 40.
    private let phone = CGSize(width: 402, height: 826)
    private let menu = CGSize(width: 120, height: 148)

    private enum Spot: CaseIterable {
        case topLeading, topTrailing, middle, bottomLeading, bottomTrailing

        var origin: CGPoint {
            switch self {
            case .topLeading: return CGPoint(x: 10, y: 60)
            case .topTrailing: return CGPoint(x: 330, y: 60)
            case .middle: return CGPoint(x: 170, y: 400)
            case .bottomLeading: return CGPoint(x: 10, y: 800)
            case .bottomTrailing: return CGPoint(x: 330, y: 800)
            }
        }
    }

    private func geometry(
        anchor: CGRect, popup: CGSize? = nil, window: CGSize? = nil, safeArea: CGRect? = nil,
        direction: LayoutDirection = .leftToRight
    ) -> ExpressivePopupGeometry {
        let window = window ?? phone
        return ExpressivePopupGeometry(
            anchor: anchor, popup: popup ?? menu, window: window,
            safeArea: safeArea ?? CGRect(origin: .zero, size: window), layoutDirection: direction
        )
    }

    private func origins(
        _ position: ExpressiveMenuAnchorPosition, _ direction: LayoutDirection
    ) -> [CGPoint] {
        Spot.allCases.map { spot in
            var anchor = CGRect(origin: spot.origin, size: CGSize(width: 60, height: 40))
            if direction == .rightToLeft { anchor.origin.x = phone.width - anchor.maxX }
            return position.placement(in: geometry(anchor: anchor, direction: direction)).origin
        }
    }

    private func points(_ values: (CGFloat, CGFloat)...) -> [CGPoint] {
        values.map { CGPoint(x: $0.0, y: $0.1) }
    }

    // MARK: Read off Android

    func testBelowAsOnAndroid() {
        XCTAssertEqual(
            origins(.below, .leftToRight),
            points((10, 100), (270, 100), (170, 440), (10, 630), (270, 630))
        )
        XCTAssertEqual(
            origins(.below, .rightToLeft),
            points((272, 100), (12, 100), (112, 440), (272, 630), (12, 630))
        )
    }

    func testAboveAsOnAndroid() {
        XCTAssertEqual(
            origins(.above, .leftToRight),
            points((10, 100), (270, 100), (170, 252), (10, 630), (270, 630))
        )
    }

    func testLeadingAsOnAndroid() {
        XCTAssertEqual(
            origins(.leading, .leftToRight),
            points((70, 60), (210, 60), (50, 400), (70, 630), (210, 630))
        )
        XCTAssertEqual(
            origins(.leading, .rightToLeft),
            points((212, 60), (72, 60), (232, 400), (212, 630), (72, 630))
        )
    }

    func testTrailingAsOnAndroid() {
        XCTAssertEqual(
            origins(.trailing, .leftToRight),
            points((70, 60), (210, 60), (230, 400), (70, 630), (210, 630))
        )
        XCTAssertEqual(
            origins(.trailing, .rightToLeft),
            points((212, 60), (72, 60), (52, 400), (212, 630), (72, 630))
        )
    }

    func testAnOffsetAsOnAndroid() {
        let anchor = CGRect(x: 170, y: 400, width: 60, height: 40)
        let offset = CGSize(width: 30, height: 10)
        XCTAssertEqual(
            ExpressiveMenuAnchorPosition.below.placement(in: geometry(anchor: anchor), offset: offset).origin,
            CGPoint(x: 200, y: 450)
        )
    }

    // MARK: Direction

    /// Left is left whichever way the text runs, which is what the name says and not what Android does.
    func testLeftAndRightDoNotTurnRound() {
        let anchor = CGRect(x: 170, y: 400, width: 60, height: 40)
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let geometry = geometry(anchor: anchor, direction: direction)
            XCTAssertEqual(ExpressiveMenuAnchorPosition.left.placement(in: geometry).origin.x, 50)
            XCTAssertEqual(ExpressiveMenuAnchorPosition.right.placement(in: geometry).origin.x, 230)
        }
    }

    func testAnOffsetCountsFromTheLeadingEdge() {
        let geometry = geometry(
            anchor: CGRect(x: 170, y: 400, width: 60, height: 40), direction: .rightToLeft
        )
        let plain = ExpressiveMenuAnchorPosition.below.placement(in: geometry).origin
        let moved = ExpressiveMenuAnchorPosition.below
            .placement(in: geometry, offset: CGSize(width: 30, height: 10)).origin
        XCTAssertEqual(moved, CGPoint(x: plain.x - 30, y: plain.y + 10))
    }

    // MARK: Margins

    /// A segmented menu keeps 8 from the sides and the baseline one goes up to them.
    func testTheHorizontalMargin() {
        let geometry = geometry(anchor: CGRect(x: 0, y: 200, width: 402, height: 48), popup: CGSize(width: 390, height: 148))
        XCTAssertEqual(ExpressiveMenuAnchorPosition.below.placement(in: geometry).origin.x, 6, "too wide, so centred")
        XCTAssertEqual(ExpressiveMenuAnchorPosition.below.placement(in: geometry, horizontalMargin: 0).origin.x, 0)
    }

    /// An iPhone's bars are inside its window and taller than the margin at the top.
    func testTheBarsCountWhenTheyAreTallerThanTheMargin() {
        let window = CGSize(width: 402, height: 874)
        let safeArea = CGRect(x: 0, y: 62, width: 402, height: 778)
        let atTheTop = geometry(anchor: CGRect(x: 10, y: 0, width: 60, height: 20), window: window, safeArea: safeArea)
        // Under the view would be behind the bar, over it is off the window, so the last resort.
        XCTAssertEqual(ExpressiveMenuAnchorPosition.below.placement(in: atTheTop).origin.y, 62)

        let atTheBottom = geometry(anchor: CGRect(x: 10, y: 760, width: 60, height: 40), window: window, safeArea: safeArea)
        XCTAssertEqual(ExpressiveMenuAnchorPosition.below.placement(in: atTheBottom).origin.y, 760 - 148)
    }

    func testAMenuAsTallAsTheWindowStaysBetweenTheBars() {
        let window = CGSize(width: 402, height: 874)
        let safeArea = CGRect(x: 0, y: 62, width: 402, height: 778)
        let geometry = geometry(
            anchor: CGRect(x: 16, y: 80, width: 48, height: 48), popup: CGSize(width: 120, height: 778),
            window: window, safeArea: safeArea
        )
        XCTAssertEqual(ExpressiveMenuAnchorPosition.below.placement(in: geometry).origin.y, 62)
    }

    /// Too tall for the margins and not for the window: in the middle of what is between the bars.
    func testAMenuTooTallForTheMarginsIsCentred() {
        let window = CGSize(width: 402, height: 874)
        let safeArea = CGRect(x: 0, y: 62, width: 402, height: 778)
        let geometry = geometry(
            anchor: CGRect(x: 16, y: 80, width: 48, height: 48), popup: CGSize(width: 120, height: 770),
            window: window, safeArea: safeArea
        )
        XCTAssertEqual(ExpressiveMenuAnchorPosition.below.placement(in: geometry).origin.y, 66)
    }

    /// The keyboard makes the window's usable part shorter than its margins allow for, and the menu, which
    /// is never taller than that part, scrolls in what is left.
    func testAWindowWithHardlyAnyRoom() {
        let safeArea = CGRect(x: 0, y: 62, width: 402, height: 40)
        let geometry = geometry(
            anchor: CGRect(x: 16, y: 70, width: 48, height: 48), popup: CGSize(width: 120, height: 40),
            window: CGSize(width: 402, height: 874), safeArea: safeArea
        )
        XCTAssertEqual(ExpressiveMenuAnchorPosition.below.placement(in: geometry).origin.y, 62)
    }

    /// Nobody means these, and a layout that divides by zero comes up with them.
    func testAnOffsetThatIsNotANumberStillLandsInTheWindow() {
        let geometry = geometry(anchor: CGRect(x: 170, y: 400, width: 60, height: 40))
        for amount in [CGFloat.nan, .infinity, -.infinity] {
            let placement = ExpressiveMenuAnchorPosition.below
                .placement(in: geometry, offset: CGSize(width: amount, height: amount))
            XCTAssertEqual(placement.origin, CGPoint(x: 8, y: 48))
        }
    }

    // MARK: Where it grows from

    func testAMenuGrowsFromTheSideItsAnchorIsOn() {
        let anchor = CGRect(x: 170, y: 400, width: 60, height: 40)
        let below = ExpressiveMenuAnchorPosition.below.placement(in: geometry(anchor: anchor)).transformOrigin
        XCTAssertEqual(below, UnitPoint(x: 30.0 / 120, y: 0))
        let above = ExpressiveMenuAnchorPosition.above.placement(in: geometry(anchor: anchor)).transformOrigin
        XCTAssertEqual(above, UnitPoint(x: 30.0 / 120, y: 1))
        let trailing = ExpressiveMenuAnchorPosition.trailing.placement(in: geometry(anchor: anchor)).transformOrigin
        XCTAssertEqual(trailing, UnitPoint(x: 0, y: 20.0 / 148))
        let leading = ExpressiveMenuAnchorPosition.leading.placement(in: geometry(anchor: anchor)).transformOrigin
        XCTAssertEqual(leading, UnitPoint(x: 1, y: 20.0 / 148))
    }

    /// Before it has been measured a popup has no size, and there is a division by it.
    func testAMenuOfNoSize() {
        let placement = ExpressiveMenuAnchorPosition.below.placement(
            in: geometry(anchor: CGRect(x: 170, y: 400, width: 60, height: 40), popup: .zero)
        )
        XCTAssertEqual(placement.origin, CGPoint(x: 170, y: 440))
        XCTAssertTrue(placement.transformOrigin.x.isFinite && placement.transformOrigin.y.isFinite)
    }

    // MARK: Places of your own

    func testCustomPlacesAreTriedInOrder() {
        let position = ExpressiveMenuAnchorPosition.custom(
            x: { [$0.window.width, $0.anchor.midX] }, y: { _ in [0, 300] }
        )
        let geometry = geometry(anchor: CGRect(x: 170, y: 400, width: 60, height: 40))
        XCTAssertEqual(position.placement(in: geometry).origin, CGPoint(x: 200, y: 300))
    }

    func testNowhereToTryStillLandsInTheWindow() {
        let position = ExpressiveMenuAnchorPosition.custom(x: { _ in [] }, y: { _ in [] })
        let geometry = geometry(anchor: CGRect(x: 170, y: 400, width: 60, height: 40))
        XCTAssertEqual(position.placement(in: geometry).origin, CGPoint(x: 8, y: 48))
    }
}
