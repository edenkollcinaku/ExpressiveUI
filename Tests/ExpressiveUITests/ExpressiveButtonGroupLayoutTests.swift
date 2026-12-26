import SwiftUI
import XCTest
@testable import ExpressiveUI

/// The arithmetic of a button group: `ButtonGroupMeasurePolicy`.
final class ExpressiveButtonGroupLayoutTests: XCTestCase {
    private func group(
        _ natural: [CGFloat], weights: [CGFloat?] = [], spacing: CGFloat = 12, in available: CGFloat? = nil,
        pixel: CGFloat = 1
    ) -> ExpressiveButtonGroupMetrics {
        ExpressiveButtonGroupMetrics(
            natural: natural, weights: weights, spacing: spacing, indicator: 48, available: available, pixel: pixel
        )
    }

    private func pressing(
        _ widths: [CGFloat], _ progress: [Double], ratio: CGFloat = 0.15, limits: [CGFloat?]? = nil,
        pixel: CGFloat = 0
    ) -> [CGFloat] {
        group(widths, pixel: 0.001).squeezed(
            by: ExpressivePressProgress(values: progress), ratio: ratio,
            limits: limits ?? widths.map { _ in 24 }, pixel: pixel
        )
    }

    private func assertEqual(
        _ widths: [CGFloat], _ expected: [CGFloat], file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertEqual(widths.count, expected.count, file: file, line: line)
        for (width, expected) in zip(widths, expected) {
            XCTAssertEqual(width, expected, accuracy: 0.01, file: file, line: line)
        }
    }

    // MARK: Who fits

    func testAGroupIsAsWideAsItsButtons() {
        let metrics = group([74, 76, 86], in: 370)
        assertEqual(metrics.widths, [74, 76, 86])
        XCTAssertEqual(metrics.width, 74 + 76 + 86 + 24)
        XCTAssertNil(metrics.indicator)
    }

    /// Google's sample on a phone 402 wide: four buttons, the gap, and the three dots.
    func testWhatDoesNotFitGivesWayToTheIndicator() {
        let metrics = group(Array(repeating: 58, count: 10), in: 370)
        XCTAssertEqual(metrics.widths.count, 4)
        XCTAssertEqual(metrics.width, 4 * 70 + 48)
    }

    func testAnExactFitNeedsNoIndicator() {
        XCTAssertNil(group([100, 100, 100], in: 324).indicator)
        XCTAssertNil(group([100, 100, 100], in: 323.9999).indicator, "a rounding error is not a lack of room")
        XCTAssertEqual(group([100, 100, 100], in: 323).widths.count, 2)
    }

    /// The first button without room ends the row, whatever would still fit after it.
    func testButtonsAreNotLeftOutOfTheMiddle() {
        XCTAssertEqual(group([100, 300, 58], in: 370).widths, [100])
    }

    func testAGroupWithRoomForNothingIsTheIndicator() {
        let metrics = group([100, 100], in: 60)
        XCTAssertEqual(metrics.widths, [])
        XCTAssertEqual(metrics.width, 48)
    }

    /// Whether a button fits is asked without the gap after it, so there may be room for the buttons and the
    /// indicator but not for what is between them. The indicator pays, and the row ends where it should.
    func testAGroupIsNeverWiderThanItsRoom() {
        for available in stride(from: CGFloat(0), through: 720, by: 1) {
            let metrics = group(Array(repeating: 60, count: 10), in: available)
            XCTAssertLessThanOrEqual(metrics.width, available, "in \(available)")
        }
        XCTAssertEqual(group(Array(repeating: 60, count: 10), in: 397).indicator, 397 - 5 * 72)
        XCTAssertEqual(group(Array(repeating: 60, count: 10), in: 408).indicator, 48)
        XCTAssertEqual(group([100, 100], spacing: 60, in: 170).indicator, 10)
    }

    func testNoButtonsAndOneButton() {
        XCTAssertEqual(group([], in: 370).width, 0)
        XCTAssertNil(group([], in: 0).indicator)
        XCTAssertEqual(group([80], in: 370).width, 80)
    }

    // MARK: Weights

    func testWeightsShareWhatIsLeft() {
        assertEqual(group([40, 40, 40], weights: [1, 1, 1], in: 324).widths, [100, 100, 100])
        assertEqual(group([60, 40, 40], weights: [nil, 1, 3], in: 324).widths, [60, 60, 180])
    }

    /// Three into 346 pixels leaves one over, and the first button has it.
    func testRoundingLeavesNoGapAtTheEnd() {
        let metrics = group([40, 40, 40], weights: [1, 1, 1], in: 370)
        assertEqual(metrics.widths, [116, 115, 115])
        XCTAssertEqual(metrics.width, 370)
        assertEqual(group([40, 40, 40], weights: [1, 1, 1], in: 370, pixel: 1 / 3).widths, [115.333, 115.333, 115.333])
    }

    /// A long label does not send a button with a weight to the menu: it takes the room there is.
    func testAWeightedButtonAlwaysFits() {
        let metrics = group([100, 900], weights: [nil, 1], in: 324)
        XCTAssertNil(metrics.indicator)
        assertEqual(metrics.widths, [100, 212])
    }

    func testWeightsWithoutAWidthToShareKeepTheirProportion() {
        assertEqual(group([60, 40, 90], weights: [1, 1, 2]).widths, [60, 60, 120])
        assertEqual(group([60, 40], weights: [0, .nan]).widths, [60, 40])
    }

    // MARK: Who pays

    func testAButtonAtRestLeavesTheOthersAlone() {
        assertEqual(pressing([100, 100, 100], [0, 0, 0]), [100, 100, 100])
    }

    /// Only the ones that touch the pressed button pay for it.
    func testTheNeighboursPay() {
        assertEqual(pressing([100, 100, 100], [1, 0, 0]), [115, 85, 100])
        assertEqual(pressing([100, 100, 100], [0, 1, 0]), [92.5, 115, 92.5])
        assertEqual(pressing([100, 100, 100], [0, 0, 1]), [100, 85, 115])
        assertEqual(pressing(Array(repeating: 100, count: 5), [0, 0, 1, 0, 0]), [100, 92.5, 115, 92.5, 100])
    }

    /// Past the padding after its label a neighbour would start to cut into the words, so the pressed
    /// button gets less than the ratio asked for.
    func testANeighbourGivesUpNoMoreThanItsPadding() {
        assertEqual(pressing([400, 400], [1, 0]), [424, 376])
        assertEqual(pressing([400, 400, 400], [0, 1, 0]), [376, 448, 376])
        assertEqual(pressing([400, 400, 400], [0, 1, 0], limits: [10, 24, 24]), [390, 420, 390])
    }

    func testAButtonThatKeepsItsWidthNeitherGrowsNorGives() {
        assertEqual(pressing([100, 100, 100], [1, 0, 0], limits: [24, nil, 24]), [100, 100, 100])
        assertEqual(pressing([100, 100, 100], [0, 1, 0], limits: [24, nil, 24]), [100, 100, 100])
    }

    func testARatioThatIsNoneMovesNothing() {
        for ratio in [0, -1, CGFloat.nan] {
            let metrics = group([100, 100], in: 370)
            let widths = metrics.squeezed(by: ExpressivePressProgress(values: [1, 0]), ratio: ratio, limits: [24, 24])
            assertEqual(widths, [100, 100])
        }
    }

    func testANeighbourIsNeverNarrowerThanNothing() {
        assertEqual(pressing([200, 10], [1, 0], limits: [24, 24]), [210, 0])
    }

    /// The last button in the row takes from the one before it, not from one that is in the menu.
    func testAHiddenButtonDoesNotPay() {
        let metrics = group(Array(repeating: 100, count: 6), in: 370)
        XCTAssertEqual(metrics.widths.count, 2)
        let widths = metrics.squeezed(
            by: ExpressivePressProgress(values: [0, 1, 0, 0, 0, 0]), ratio: 0.15,
            limits: Array(repeating: 24, count: 6)
        )
        assertEqual(widths, [85, 115])
    }

    func testAButtonWithNothingBesideItStaysAsItIs() {
        assertEqual(pressing([200], [1]), [200])
    }

    /// Two fingers. Each press is worked out in turn, on the widths the one before it left.
    func testTwoPressesAtOnce() {
        assertEqual(pressing([100, 100, 100], [1, 0, 1]), [115, 70, 115])
        let widths = pressing([100, 100], [1, 1])
        XCTAssertEqual(widths.reduce(0, +), 200, accuracy: 0.001)
    }

    // MARK: On the way

    /// The point of the whole thing: whatever the springs are doing, the buttons fill the same width with
    /// the same gaps. From one button to another, with the overshoot, on whole pixels.
    func testTheGroupKeepsItsWidthOnEveryFrame() {
        let rest: [CGFloat] = [73.67, 121, 96.33, 58]
        let from = ExpressivePressProgress(values: [0, 1, 0, 0])
        let to = ExpressivePressProgress(values: [0, 0, 1, 0])
        let metrics = group(rest, pixel: 1 / 3)
        for step in -20...140 {
            var change = to - from
            change.scale(by: Double(step) / 100)
            let widths = metrics.squeezed(
                by: from + change, ratio: 0.15, limits: rest.map { _ in 24 }, pixel: 1 / 3
            )
            XCTAssertEqual(widths.reduce(0, +), metrics.widths.reduce(0, +), accuracy: 0.001)
            XCTAssertTrue(widths.allSatisfy { abs(($0 * 3).rounded() - $0 * 3) < 0.001 }, "\(widths)")
            XCTAssertEqual(widths[0] >= metrics.widths[0], step >= 100 || widths[0] == metrics.widths[0])
        }
    }

    func testProgressIsPaddedWithZeros() {
        let short = ExpressivePressProgress(values: [1])
        let long = ExpressivePressProgress(values: [0.5, 0.25])
        XCTAssertEqual((short + long).values, [1.5, 0.25])
        XCTAssertEqual((short - long).values, [0.5, -0.25])
        XCTAssertEqual((ExpressivePressProgress.zero + short).values, [1])
        XCTAssertEqual(long[7], 0)
        XCTAssertEqual(long.magnitudeSquared, 0.3125)
    }

    // MARK: On more than one line

    func testSegmentsWrap() {
        let sizes = [97, 134, 107, 109, 103].map { CGSize(width: $0, height: 48) }
        let (frames, size) = ExpressiveWrappingRow.arrange(sizes, spacing: 2, in: 354)
        XCTAssertEqual(frames.map(\.minX), [0, 99, 235, 0, 111])
        XCTAssertEqual(frames.map(\.minY), [0, 0, 0, 50, 50])
        XCTAssertEqual(size, CGSize(width: 342, height: 98))
    }

    func testASegmentTooWideForTheLineHasOneToItself() {
        let sizes = [40, 200, 40].map { CGSize(width: $0, height: 10) }
        XCTAssertEqual(ExpressiveWrappingRow.arrange(sizes, spacing: 2, in: 100).frames.map(\.minY), [0, 12, 24])
        XCTAssertEqual(ExpressiveWrappingRow.arrange([], spacing: 2, in: 100).size, .zero)
    }
}
