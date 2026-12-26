import SwiftUI
import XCTest
@testable import ExpressiveUI

/// The shadows are measured, not chosen: a white surface on a white page at each of Material's
/// elevations, rendered by Compose on a phone at 3x, and read back as how much darker than white
/// each point is, out of 255. These hold the SwiftUI side to that.
@MainActor
final class ExpressiveElevationTests: XCTestCase {
    private struct Falloff {
        /// Every 2pt going down from the middle of the bottom edge.
        var below: [Int]
        /// Every 2pt going out from the middle of the leading edge.
        var side: [Int]
    }

    private let android: [(ExpressiveElevation, Falloff)] = [
        (.level1, Falloff(below: [15, 0, 0], side: [10, 0, 0])),
        (.level2, Falloff(below: [34, 14, 5, 1, 0], side: [22, 6, 1, 0])),
        (.level3, Falloff(below: [44, 30, 22, 15, 9, 5, 2, 1], side: [25, 12, 7, 4, 1])),
        (.level4, Falloff(below: [49, 40, 33, 27, 21, 16, 11, 7], side: [26, 15, 10, 6, 4])),
        (.level5, Falloff(below: [51, 48, 44, 40, 36, 33, 29, 25], side: [24, 18, 13, 10, 7])),
    ]

    func testNoLevelIsHeavierThanAndroid() throws {
        for (level, expected) in android {
            let drawn = try falloff(of: level)
            for (index, value) in expected.below.enumerated() {
                XCTAssertLessThanOrEqual(drawn.below[index], value + 3, "\(level), \(index * 2)pt below")
            }
            for (index, value) in expected.side.enumerated() {
                XCTAssertLessThanOrEqual(drawn.side[index], value + 3, "\(level), \(index * 2)pt beside")
            }
        }
    }

    /// Lighter is the intention and invisible is not: the edge keeps at least two thirds of what
    /// Android gives it.
    func testEveryLevelIsStillThere() throws {
        for (level, expected) in android {
            let drawn = try falloff(of: level)
            XCTAssertGreaterThan(Double(drawn.below[0]), Double(expected.below[0]) * 0.66, "\(level)")
        }
    }

    func testLevelZeroCastsNothing() throws {
        let drawn = try falloff(of: .level0)
        XCTAssertEqual(drawn.below.max(), 0)
        XCTAssertEqual(drawn.side.max(), 0)
    }

    private func falloff(of level: ExpressiveElevation) throws -> Falloff {
        let page = RoundedRectangle(cornerRadius: 12)
            .fill(.white)
            .frame(width: 160, height: 60)
            .expressiveElevation(level)
            .frame(width: 300, height: 200)
            .background(Color.white)
        let renderer = ImageRenderer(content: page)
        renderer.scale = 3
        let image = try XCTUnwrap(renderer.cgImage)
        let width = image.width
        var pixels = [UInt8](repeating: 0, count: width * image.height)
        let context = try XCTUnwrap(
            CGContext(
                data: &pixels, width: width, height: image.height, bitsPerComponent: 8,
                bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0
            )
        )
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: image.height))
        func darkness(x: Int, y: Int) -> Int { 255 - Int(pixels[y * width + x]) }
        return Falloff(
            below: (0..<10).map { darkness(x: 450, y: 390 + $0 * 6 + 1) },
            side: (0..<10).map { darkness(x: 210 - $0 * 6 - 2, y: 300) }
        )
    }
}
