import XCTest
@testable import ExpressiveUI

final class ExpressiveToolbarGeometryTests: XCTestCase {
    /// Four 48pt buttons, which is what a bar of `ExpressiveToolbarButton`s measures.
    private let buttons: [CGFloat] = [48, 48, 48, 48]

    // MARK: - Space between

    /// The outer items land exactly on the padding, which is the whole point of the arrangement:
    /// the bar reads as the width of the screen rather than as a clump.
    func testSpaceBetweenReachesBothPaddings() {
        let offsets = ExpressiveToolbarRowGeometry.offsets(
            for: buttons,
            in: 400,
            arrangement: .spaceBetween
        )
        XCTAssertEqual(offsets.first, 16)
        XCTAssertEqual(offsets.last! + 48, 400 - 16, accuracy: 0.001)
    }

    func testSpaceBetweenSplitsWhatIsLeftEvenly() {
        let offsets = ExpressiveToolbarRowGeometry.offsets(
            for: buttons,
            in: 400,
            arrangement: .spaceBetween
        )
        // 400 less 32 of padding is 368; four buttons take 192, so three gaps share 176.
        let gaps = zip(offsets.dropFirst(), offsets).map { $0 - $1 - 48 }
        for gap in gaps {
            XCTAssertEqual(gap, 176 / 3, accuracy: 0.001)
        }
    }

    /// `Arrangement.SpaceBetween` leaves a lone item at the start rather than centring it.
    func testOneItemSitsAtTheLeadingPadding() {
        XCTAssertEqual(
            ExpressiveToolbarRowGeometry.offsets(for: [48], in: 400, arrangement: .spaceBetween),
            [16]
        )
    }

    func testNoItemsIsNoPositions() {
        XCTAssertTrue(
            ExpressiveToolbarRowGeometry.offsets(for: [], in: 400, arrangement: .spaceBetween).isEmpty
        )
    }

    /// More buttons than the bar can hold: the gap is held at zero so the items butt up rather than
    /// being drawn through each other, which is the one failure that looks like a bug.
    func testSpaceBetweenNeverOverlapsItems() {
        let crowded = Array(repeating: CGFloat(48), count: 8)
        let offsets = ExpressiveToolbarRowGeometry.offsets(
            for: crowded,
            in: 320,
            arrangement: .spaceBetween
        )
        for (previous, next) in zip(offsets, offsets.dropFirst()) {
            XCTAssertGreaterThanOrEqual(next - previous, 48)
        }
    }

    // MARK: - Fixed

    /// `spacedBy(32, CenterHorizontally)`: the gaps are the token, and the group is centred.
    func testFixedHoldsThirtyTwoAndCentresTheGroup() {
        let items: [CGFloat] = [48, 48, 48]
        let offsets = ExpressiveToolbarRowGeometry.offsets(for: items, in: 400, arrangement: .fixed)

        for (previous, next) in zip(offsets, offsets.dropFirst()) {
            XCTAssertEqual(next - previous - 48, 32, accuracy: 0.001)
        }
        // 144 of buttons and 64 of gaps is 208, centred in 400.
        XCTAssertEqual(offsets.first!, (400 - 208) / 2, accuracy: 0.001)
        XCTAssertEqual(offsets.last! + 48, 400 - (400 - 208) / 2, accuracy: 0.001)
    }

    /// Too wide to centre, it overflows the trailing edge rather than both of them — a bar that
    /// started before its own leading padding would look broken at the edge the eye reads first.
    func testFixedNeverStartsBeforeTheLeadingPadding() {
        let crowded = Array(repeating: CGFloat(48), count: 6)
        let offsets = ExpressiveToolbarRowGeometry.offsets(for: crowded, in: 320, arrangement: .fixed)
        XCTAssertEqual(offsets.first, 16)
    }

    // MARK: - The adjacent FAB

    /// The inversion that makes the collapsed toolbar work: the FAB is medium when it is alone and
    /// steps back to baseline once the toolbar is beside it.
    func testTheFABIsLargestWhileTheToolbarIsCollapsed() {
        XCTAssertEqual(ExpressiveToolbarFABGeometry.fabSize(progress: 0), 80)
        XCTAssertEqual(ExpressiveToolbarFABGeometry.fabSize(progress: 1), 56)
        XCTAssertEqual(ExpressiveToolbarFABGeometry.fabSize(progress: 0.5), 68)
    }

    func testFABSizeIsClampedToItsRange() {
        XCTAssertEqual(ExpressiveToolbarFABGeometry.fabSize(progress: -1), 80)
        XCTAssertEqual(ExpressiveToolbarFABGeometry.fabSize(progress: 2), 56)
    }

    /// The footprint is the toolbar at full stretch, the 8pt gap, and a *baseline* FAB — constant,
    /// whatever the progress.
    func testTheFootprintDoesNotMoveWithProgress() {
        XCTAssertEqual(ExpressiveToolbarFABGeometry.width(maxToolbarWidth: 200), 264)
    }

    /// A FAB grown to 80 reaches back into the toolbar's space rather than out of the layout.
    func testAGrownFABStaysInsideTheFootprint() {
        for progress in stride(from: 0.0, through: 1.0, by: 0.1) {
            let size = ExpressiveToolbarFABGeometry.fabSize(progress: progress)
            let x = ExpressiveToolbarFABGeometry.fabX(
                maxToolbarWidth: 200,
                fabSize: size,
                position: .trailing
            )
            XCTAssertGreaterThanOrEqual(x, 0)
            XCTAssertEqual(x + size, 264, accuracy: 0.001)
        }
    }

    /// Expanded, the two sit the gap apart — with the FAB on either side.
    func testTheGapIsHeldAtFullExpansion() {
        let size = ExpressiveToolbarFABGeometry.fabSize(progress: 1)

        let toolbarEnd = ExpressiveToolbarFABGeometry.toolbarX(
            maxToolbarWidth: 200,
            toolbarWidth: 200,
            position: .trailing
        ) + 200
        let trailingFAB = ExpressiveToolbarFABGeometry.fabX(
            maxToolbarWidth: 200,
            fabSize: size,
            position: .trailing
        )
        XCTAssertEqual(trailingFAB - toolbarEnd, 8, accuracy: 0.001)

        let leadingFAB = ExpressiveToolbarFABGeometry.fabX(
            maxToolbarWidth: 200,
            fabSize: size,
            position: .leading
        )
        let toolbarStart = ExpressiveToolbarFABGeometry.toolbarX(
            maxToolbarWidth: 200,
            toolbarWidth: 200,
            position: .leading
        )
        XCTAssertEqual(toolbarStart - (leadingFAB + size), 8, accuracy: 0.001)
    }

    /// The toolbar's edge away from the FAB is the one that is pinned, so it collapses towards the
    /// FAB and the two never pull apart.
    func testTheToolbarCollapsesTowardsItsFAB() {
        // FAB trailing: the toolbar's own trailing edge stays where it is.
        for width in [CGFloat(200), 120, 40, 0] {
            let x = ExpressiveToolbarFABGeometry.toolbarX(
                maxToolbarWidth: 200,
                toolbarWidth: width,
                position: .trailing
            )
            XCTAssertEqual(x + width, 200, accuracy: 0.001)
        }
        // FAB leading: its leading edge does, just past the FAB.
        for width in [CGFloat(200), 120, 40, 0] {
            XCTAssertEqual(
                ExpressiveToolbarFABGeometry.toolbarX(
                    maxToolbarWidth: 200,
                    toolbarWidth: width,
                    position: .leading
                ),
                64
            )
        }
    }
}
