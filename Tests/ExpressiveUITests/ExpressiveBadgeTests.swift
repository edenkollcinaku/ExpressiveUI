import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveBadgeTests: XCTestCase {
    func testCounts() {
        func text(_ count: Int, _ maximum: Int = 999) -> String {
            ExpressiveBadgeMetrics.text(for: count, maximum: maximum)
        }
        XCTAssertEqual(text(0), 0.formatted())
        XCTAssertEqual(text(999), 999.formatted())
        XCTAssertEqual(text(1000), 999.formatted() + "+")
        XCTAssertEqual(text(.max), 999.formatted() + "+")
        XCTAssertEqual(text(100, 99), 99.formatted() + "+")
        // No separator: there is no room for one.
        XCTAssertEqual(text(1234, 9999).count, 4)
    }

    /// "99+" follows the layout, as Android's does, and not the digits.
    func testThePlusSignComesAfterTheNumberInTheLayoutsDirection() throws {
        func pixels(_ text: String, _ direction: LayoutDirection) throws -> Shot {
            try Shot(ExpressiveBadge { Text(verbatim: text) }.environment(\.layoutDirection, direction))
        }
        let plusFirst = try pixels("+99", .leftToRight), plusLast = try pixels("99+", .leftToRight)
        let apart = plusFirst.difference(from: plusLast)
        XCTAssertLessThan(try pixels("99+", .rightToLeft).difference(from: plusFirst), apart / 3)
        // A word is spelt the same way round in both.
        let word = try pixels("New", .leftToRight)
        XCTAssertLessThan(try pixels("New", .rightToLeft).difference(from: word), apart / 3)
    }

    /// The anchor is 24pt square with its corner at 50, 50 of a 100pt page. Only the badge is red.
    private func badge<Badge: View>(
        direction: LayoutDirection = .leftToRight, @ViewBuilder _ badge: () -> Badge
    ) throws -> CGRect? {
        let shot = try Shot(
            Color.black
                .frame(width: 24, height: 24)
                .expressiveBadge(badge: badge)
                .padding(38)
                .background(Color.white)
                .environment(\.layoutDirection, direction)
        )
        XCTAssertEqual(CGFloat(shot.width) / 3, 100, "the badge changed the anchor's size")
        guard let across = shot.extent(alongX: true, isRed), let down = shot.extent(alongX: false, isRed) else { return nil }
        return CGRect(x: across.0, y: down.0, width: across.1 - across.0, height: down.1 - down.0)
    }

    private let red = Color(.sRGB, red: 1, green: 0, blue: 0, opacity: 1)

    /// Any red at all, over black or over white: the outermost pixel of a curve is mostly page.
    private func isRed(_ colour: UInt32) -> Bool { Int(colour >> 16) - Int(colour & 0xFF) > 8 }

    /// `BadgeOffset`: the dot's leading edge is 6 in from the anchor's trailing one, and its bottom 6
    /// down from the anchor's top.
    func testTheDotSitsOnTheCorner() throws {
        let frame = try XCTUnwrap(badge { ExpressiveBadge(color: red) })
        XCTAssertEqual(frame, CGRect(x: 56, y: 38, width: 6, height: 6))
    }

    /// 12 in and 14 down for one with something in it, however wide.
    func testContentSitsOverTheCorner() throws {
        for width in [8, 40] as [CGFloat] {
            let frame = try XCTUnwrap(
                badge { ExpressiveBadge(color: red) { Color.clear.frame(width: width, height: 8) } }
            )
            XCTAssertEqual(frame.minX, 50)
            XCTAssertEqual(frame.maxY, 52)
            XCTAssertEqual(frame.height, 16)
            XCTAssertEqual(frame.width, max(width + 8, 16))
        }
    }

    /// One pill, whether the slot holds two views or none.
    func testABadgeIsOnePillWhateverIsInIt() throws {
        let block = Color.clear.frame(width: 10, height: 8)
        let two = try XCTUnwrap(badge { ExpressiveBadge(color: red) { block; block } })
        XCTAssertEqual(two, CGRect(x: 50, y: 36, width: 28, height: 16))
        let never = false
        let none = try XCTUnwrap(badge { ExpressiveBadge(color: red) { if never { block } } })
        XCTAssertEqual(none, CGRect(x: 50, y: 36, width: 16, height: 16))
    }

    func testRightToLeftIsTheMirrorImage() throws {
        let dot = try XCTUnwrap(badge(direction: .rightToLeft) { ExpressiveBadge(color: red) })
        XCTAssertEqual(dot, CGRect(x: 38, y: 38, width: 6, height: 6))
        let large = try XCTUnwrap(
            badge(direction: .rightToLeft) { ExpressiveBadge(color: red) { Color.clear.frame(width: 20, height: 8) } }
        )
        XCTAssertEqual(large.maxX, 50)
        XCTAssertEqual(large.maxY, 52)
    }

    func testNothingIsDrawnForNothing() throws {
        let anchor = Color.black.frame(width: 24, height: 24)
        for view in [
            AnyView(anchor.expressiveBadge(0, color: red)), AnyView(anchor.expressiveBadge(-2, color: red)),
            AnyView(anchor.expressiveBadge(false, color: red)),
        ] {
            let shot = try Shot(view.padding(20).background(Color.white))
            XCTAssertNil(shot.extent(alongX: true, isRed))
        }
    }

    /// `BadgeEndRuler`: a badge too wide for its place gives up its offset rather than leave it.
    func testABadgeStaysInsideItsBounds() throws {
        guard #available(macOS 14, *) else { return }
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let shot = try Shot(
                Color.black
                    .frame(width: 24, height: 24)
                    .expressiveBadge { ExpressiveBadge(color: red) { Color.clear.frame(width: 30, height: 8) } }
                    .frame(width: 60, height: 28)
                    .expressiveBadgeBounds()
                    .padding(20)
                    .background(Color.white)
                    .environment(\.layoutDirection, direction)
            )
            let across = try XCTUnwrap(shot.extent(alongX: true, isRed))
            let down = try XCTUnwrap(shot.extent(alongX: false, isRed))
            if direction == .leftToRight {
                XCTAssertEqual(across.1, 80)
                XCTAssertEqual(across.0, 42)
            } else {
                XCTAssertEqual(across.0, 20)
                XCTAssertEqual(across.1, 58)
            }
            // 14 down from the anchor's top would be above the bounds' own.
            XCTAssertEqual(down.0, 20)
        }
    }
}
