import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveToolbarGeometryTests: XCTestCase {
    /// Four buttons with their touch targets.
    private let buttons: [CGFloat] = [48, 48, 48, 48]

    private func gaps(_ offsets: [CGFloat], _ widths: [CGFloat]) -> [CGFloat] {
        zip(zip(offsets, widths), offsets.dropFirst()).map { $1 - $0.0 - $0.1 }
    }

    // MARK: Arrangements

    func testSpaceBetweenReachesBothPaddingsAndSplitsTheRest() {
        let offsets = ExpressiveToolbarRowGeometry.offsets(for: buttons, in: 400, arrangement: .spaceBetween)
        XCTAssertEqual(offsets.first, 16)
        XCTAssertEqual(offsets.last! + 48, 400 - 16, accuracy: 0.001)
        // 400 less 32 of padding is 368. Four buttons take 192, so three gaps share 176.
        for gap in gaps(offsets, buttons) { XCTAssertEqual(gap, 176 / 3, accuracy: 0.001) }
    }

    func testSpaceAroundLeavesHalfAGapAtTheEnds() {
        let offsets = ExpressiveToolbarRowGeometry.offsets(for: buttons, in: 400, arrangement: .spaceAround)
        XCTAssertEqual(offsets.first, 16 + 22)
        for gap in gaps(offsets, buttons) { XCTAssertEqual(gap, 44, accuracy: 0.001) }
    }

    func testSpaceEvenlyLeavesAWholeOne() {
        let offsets = ExpressiveToolbarRowGeometry.offsets(for: buttons, in: 400, arrangement: .spaceEvenly)
        XCTAssertEqual(offsets.first!, 16 + 176 / 5, accuracy: 0.001)
        for gap in gaps(offsets, buttons) { XCTAssertEqual(gap, 176 / 5, accuracy: 0.001) }
    }

    func testFixedHoldsThirtyTwoAndCentresTheGroup() {
        let items: [CGFloat] = [48, 48, 48]
        let offsets = ExpressiveToolbarRowGeometry.offsets(for: items, in: 400, arrangement: .fixed)
        for gap in gaps(offsets, items) { XCTAssertEqual(gap, 32, accuracy: 0.001) }
        // 144 of buttons and 64 of gaps.
        XCTAssertEqual(offsets.first!, (400 - 208) / 2, accuracy: 0.001)
    }

    /// Five buttons and four gaps of 32 want 368, and a phone 360 wide has 328.
    func testFixedClosesUpWhereThereIsNoRoomForItsGaps() {
        let items = Array(repeating: CGFloat(48), count: 5)
        let offsets = ExpressiveToolbarRowGeometry.offsets(for: items, in: 360, arrangement: .fixed)
        XCTAssertEqual(offsets.first, 16)
        XCTAssertEqual(offsets.last! + 48, 360 - 16, accuracy: 0.001)
    }

    func testOneItem() {
        func offset(_ arrangement: ExpressiveToolbarArrangement) -> [CGFloat] {
            ExpressiveToolbarRowGeometry.offsets(for: [48], in: 400, arrangement: arrangement)
        }
        XCTAssertEqual(offset(.spaceBetween), [16])
        XCTAssertEqual(offset(.spaceAround), [176])
        XCTAssertEqual(offset(.spaceEvenly), [176])
        XCTAssertEqual(offset(.fixed), [176])
    }

    /// More than the bar can hold run off the far end, without lying on one another.
    func testNothingEverOverlaps() {
        let crowded = Array(repeating: CGFloat(48), count: 8)
        for arrangement in ExpressiveToolbarArrangement.allCases {
            for width in [CGFloat(320), 100, 0] {
                let offsets = ExpressiveToolbarRowGeometry.offsets(for: crowded, in: width, arrangement: arrangement)
                XCTAssertEqual(offsets.first, 16)
                for gap in gaps(offsets, crowded) { XCTAssertEqual(gap, 0, accuracy: 0.001) }
            }
            XCTAssertTrue(ExpressiveToolbarRowGeometry.offsets(for: [], in: 400, arrangement: arrangement).isEmpty)
        }
    }

    func testThePaddingsCanDiffer() {
        let offsets = ExpressiveToolbarRowGeometry.offsets(
            for: buttons, in: 400, arrangement: .spaceBetween, leading: 0, trailing: 100
        )
        XCTAssertEqual(offsets.first, 0)
        XCTAssertEqual(offsets.last! + 48, 300, accuracy: 0.001)
    }

    // MARK: The FAB

    func testTheFABIsLargestByItself() {
        XCTAssertEqual(ExpressiveToolbarFABGeometry.fabSize(progress: 0), 80)
        XCTAssertEqual(ExpressiveToolbarFABGeometry.fabSize(progress: 0.5), 68)
        XCTAssertEqual(ExpressiveToolbarFABGeometry.fabSize(progress: 1), 56)
    }

    /// `fastSpatial` goes a tenth or so past the end, and the FAB with it.
    func testTheFABFollowsTheSpringPastBothEnds() {
        XCTAssertEqual(ExpressiveToolbarFABGeometry.fabSize(progress: 1.1), 53.6, accuracy: 0.001)
        XCTAssertEqual(ExpressiveToolbarFABGeometry.fabSize(progress: -0.1), 82.4, accuracy: 0.001)
        XCTAssertEqual(ExpressiveToolbarFABGeometry.fabSize(progress: 10), 0)
    }

    /// The toolbar does not: it is a window on its content.
    func testTheToolbarStopsAtItsLength() {
        XCTAssertEqual(ExpressiveToolbarFABGeometry.toolbarLength(toolbar: 200, progress: 0.5), 100)
        XCTAssertEqual(ExpressiveToolbarFABGeometry.toolbarLength(toolbar: 200, progress: 1.1), 200)
        XCTAssertEqual(ExpressiveToolbarFABGeometry.toolbarLength(toolbar: 200, progress: -0.1), 0)
    }

    /// Whatever the progress, the far edge of the FAB is where it was.
    func testTheFABStaysAtItsEnd() {
        XCTAssertEqual(ExpressiveToolbarFABGeometry.length(toolbar: 200), 264)
        for progress in stride(from: 0.0, through: 1.0, by: 0.1) {
            let size = ExpressiveToolbarFABGeometry.fabSize(progress: progress)
            XCTAssertEqual(
                ExpressiveToolbarFABGeometry.fabOffset(toolbar: 200, fabSize: size, position: .trailing) + size, 264,
                accuracy: 0.001
            )
            XCTAssertEqual(ExpressiveToolbarFABGeometry.fabOffset(toolbar: 200, fabSize: size, position: .leading), 0)
        }
    }

    /// The toolbar goes into the FAB: the end next to it stays, 8 from where the small FAB is.
    func testTheToolbarCollapsesTowardsItsFAB() {
        for length in [CGFloat(200), 120, 0] {
            XCTAssertEqual(
                ExpressiveToolbarFABGeometry.toolbarOffset(toolbar: 200, length: length, position: .trailing) + length,
                200
            )
            XCTAssertEqual(
                ExpressiveToolbarFABGeometry.toolbarOffset(toolbar: 200, length: length, position: .leading), 64
            )
        }
    }

    func testTheToolbarLeavesRoomForTheFAB() {
        XCTAssertEqual(ExpressiveToolbarFABGeometry.longestToolbar(in: 370), 306)
        XCTAssertEqual(ExpressiveToolbarFABGeometry.longestToolbar(in: 20), 0)
        XCTAssertEqual(ExpressiveToolbarFABGeometry.longestToolbar(in: .infinity), .infinity)
    }

    // MARK: Overflow

    private func visible(_ count: Int, in available: CGFloat?, max: Int = .max) -> Int {
        ExpressiveToolbarOverflow.visibleCount(
            of: Array(repeating: 48, count: count), indicator: 48, in: available, maxItemCount: max
        )
    }

    func testAllOfThemShowIfThereIsRoom() {
        XCTAssertEqual(visible(4, in: 192), 4, "the last takes the button's place")
        XCTAssertEqual(visible(4, in: nil), 4)
        XCTAssertEqual(visible(4, in: .infinity), 4)
        XCTAssertEqual(visible(0, in: 0), 0)
    }

    func testTheMenuButtonTakesAPlace() {
        XCTAssertEqual(visible(5, in: 239), 3, "three and the button, with 47 over")
        XCTAssertEqual(visible(5, in: 192), 3)
        XCTAssertEqual(visible(5, in: 60), 0)
        XCTAssertEqual(visible(5, in: 0), 0)
    }

    func testMaxItemCountCountsTheMenuButton() {
        XCTAssertEqual(visible(5, in: 1000, max: 3), 2)
        XCTAssertEqual(visible(5, in: 1000, max: 5), 5)
        XCTAssertEqual(visible(5, in: 1000, max: 1), 0)
        XCTAssertEqual(visible(5, in: 150, max: 4), 2, "the narrower of the two limits")
        for max in [0, -1] { XCTAssertEqual(visible(5, in: 1000, max: max), 0) }
    }

    /// What a row answers it can be laid out in, or it would come out differently from how it measured.
    func testARowFitsInWhatItAskedFor() {
        for lengths in [[48, 48, 48, 48], [100, 40], [64, 48, 48], [48, 48, 30], [30, 200]] as [[CGFloat]] {
            for available in stride(from: CGFloat(0), through: 400, by: 7) {
                let count = ExpressiveToolbarOverflow.visibleCount(of: lengths, indicator: 48, in: available)
                let answer = lengths.prefix(count).reduce(count < lengths.count ? 48 : 0, +)
                XCTAssertEqual(
                    ExpressiveToolbarOverflow.visibleCount(of: lengths, indicator: 48, in: answer), count,
                    "\(lengths) in \(available)"
                )
            }
        }
    }
}
