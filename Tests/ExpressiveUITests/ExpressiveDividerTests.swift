import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveDividerTests: XCTestCase {
    private func shot(_ divider: ExpressiveDivider, in size: CGSize) throws -> Shot {
        try Shot(
            VStack(spacing: 0) { divider; Color.white }
                .frame(width: size.width, height: size.height)
                .background(Color.white)
        )
    }

    private func isInk(_ colour: UInt32) -> Bool { colour < 0xF0F0F0 }

    func testItFillsTheWidthAndIsOnePointThick() throws {
        let drawn = try shot(ExpressiveDivider(color: .black), in: CGSize(width: 40, height: 20))
        XCTAssertEqual(try XCTUnwrap(drawn.extent(alongX: true, isInk)).1, 40)
        XCTAssertEqual(try XCTUnwrap(drawn.extent(alongX: false, isInk)).1, 1)
    }

    /// A hairline is drawn and takes up nothing: what follows it starts where it does.
    func testAHairlineIsAPixelWithNoRoomOfItsOwn() throws {
        let stack = VStack(spacing: 0) {
            Color.white.frame(height: 10)
            ExpressiveDivider(thickness: ExpressiveDivider.hairline, color: .black)
        }
        .frame(width: 40)
        .padding(.bottom, 5)
        .background(Color.white)
        .environment(\.displayScale, 3)
        let drawn = try Shot(stack)
        XCTAssertEqual(CGFloat(drawn.height) / 3, 15)
        let line = try XCTUnwrap(drawn.extent(alongX: false, isInk))
        XCTAssertEqual(line.0, 10)
        XCTAssertEqual(line.1 - line.0, 1 / 3, accuracy: 0.001)
    }

    func testAThicknessThatIsNotOneIsAHairline() throws {
        for thickness in [-4, .nan] as [CGFloat] {
            let drawn = try Shot(ExpressiveDivider(thickness: thickness).frame(width: 10).padding(5))
            XCTAssertEqual(CGFloat(drawn.height) / 3, 10)
        }
    }

    func testVertical() throws {
        let drawn = try Shot(
            ExpressiveDivider(.vertical, thickness: 2, color: .black)
                .frame(height: 30)
                .padding(.trailing, 10)
                .background(Color.white)
        )
        XCTAssertEqual(try XCTUnwrap(drawn.extent(alongX: true, isInk)).1, 2)
        XCTAssertEqual(try XCTUnwrap(drawn.extent(alongX: false, isInk)).1, 30)
    }
}
