import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveOpticalCentringTests: XCTestCase {
    private func offset(
        _ shape: ExpressiveCornerShape, padding: CGFloat = 16, in size: CGSize = CGSize(width: 100, height: 40)
    ) -> CGFloat {
        let edges = EdgeInsets(top: 0, leading: padding, bottom: 0, trailing: padding)
        return ExpressiveOpticalCentring(shape: shape, padding: edges).offset(in: size)
    }

    func testAnEvenShapeShiftsNothing() {
        XCTAssertEqual(offset(ExpressiveCornerShape(.full)), 0)
        XCTAssertEqual(offset(ExpressiveCornerShape(top: 12, bottom: 0)), 0)
    }

    /// Eleven hundredths of the difference between the two sides, away from the rounder one.
    func testTheContentMovesTowardsTheSquarerSide() {
        XCTAssertEqual(offset(ExpressiveCornerShape(leading: .full, trailing: 4)), 0.11 * 16, accuracy: 0.0001)
        XCTAssertEqual(offset(ExpressiveCornerShape(leading: 4, trailing: .full)), -0.11 * 16, accuracy: 0.0001)
        // A side is the average of its two corners.
        XCTAssertEqual(offset(ExpressiveCornerShape(topLeading: 20)), 0.11 * 10, accuracy: 0.0001)
    }

    func testItNeverMovesPastThePadding() {
        let tall = CGSize(width: 400, height: 200)
        XCTAssertEqual(offset(ExpressiveCornerShape(leading: .full), padding: 4, in: tall), 4)
        XCTAssertEqual(offset(ExpressiveCornerShape(leading: .none, trailing: .full), padding: 4, in: tall), -4)
        XCTAssertEqual(offset(ExpressiveCornerShape(leading: .full), padding: 0, in: tall), 0)
    }

    func testAnEmptyContainerIsHarmless() {
        XCTAssertEqual(offset(ExpressiveCornerShape(leading: .full), in: .zero), 0)
    }

    /// The first column that is inked, for a bar in the middle of a container rounder on its leading
    /// side: right of the middle left to right, and left of it right to left.
    func testItIsMirroredRightToLeft() throws {
        func firstInk(_ direction: LayoutDirection) throws -> Int {
            let view = Rectangle().fill(.black)
                .frame(width: 20, height: 20)
                .frame(width: 200, height: 200)
                .expressiveOpticallyCentred(
                    in: ExpressiveCornerShape(leading: .full),
                    padding: EdgeInsets(top: 0, leading: 50, bottom: 0, trailing: 50)
                )
                .environment(\.layoutDirection, direction)
            let image = try XCTUnwrap(ImageRenderer(content: view).cgImage)
            var pixels = [UInt8](repeating: 0, count: 200 * 200 * 4)
            let context = try XCTUnwrap(CGContext(
                data: &pixels, width: 200, height: 200, bitsPerComponent: 8, bytesPerRow: 800,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ))
            context.draw(image, in: CGRect(x: 0, y: 0, width: 200, height: 200))
            return try XCTUnwrap((0..<200).first { pixels[100 * 800 + $0 * 4 + 3] > 200 })
        }
        // The bar starts at 90, and moves by 0.11 of a radius of 100.
        XCTAssertEqual(try firstInk(.leftToRight), 101)
        XCTAssertEqual(try firstInk(.rightToLeft), 79)
    }
}
