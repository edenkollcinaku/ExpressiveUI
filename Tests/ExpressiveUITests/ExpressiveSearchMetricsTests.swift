import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveSearchMetricsTests: XCTestCase {
    /// `SearchBarTokens`. The numbers are the whole reason the component looks like Material's and
    /// not like a rounded `TextField`, so they are pinned rather than trusted to review.
    func testTheTokensTheSearchBarIsBuiltFrom() {
        XCTAssertEqual(ExpressiveSearchMetrics.inputFieldHeight, 56)
        // Corner full: at 56pt tall, half the height is what makes the container a capsule.
        XCTAssertEqual(ExpressiveSearchMetrics.cornerRadius, ExpressiveSearchMetrics.inputFieldHeight / 2)
        XCTAssertEqual(ExpressiveSearchMetrics.horizontalPadding, 16)
        XCTAssertEqual(ExpressiveSearchMetrics.iconSize, 24)
        XCTAssertEqual(ExpressiveSearchMetrics.iconToText, 16)
        XCTAssertEqual(ExpressiveSearchMetrics.dividerHeight, 1)
        XCTAssertEqual(ExpressiveSearchMetrics.dockedTableHeight, 240)
        XCTAssertEqual(ExpressiveSearchMetrics.textSize, 16)
    }

    /// The expanded docked surface keeps its input field: the table is added below the rule, and
    /// the 56pt row is not given up for it.
    func testTheDockedSurfaceKeepsItsInputFieldAboveTheTable() {
        XCTAssertEqual(ExpressiveSearchMetrics.dockedSurfaceHeight(tableHeight: 240), 56 + 1 + 240)
        XCTAssertEqual(ExpressiveSearchMetrics.dockedSurfaceHeight(tableHeight: 0), 57)
    }

    /// A negative table is a call site's arithmetic gone wrong — `height - something` — and it must
    /// not pull the input field shorter than it is.
    func testANegativeTableHeightCannotShrinkTheInputField() {
        XCTAssertEqual(
            ExpressiveSearchMetrics.dockedSurfaceHeight(tableHeight: -100),
            ExpressiveSearchMetrics.dockedSurfaceHeight(tableHeight: 0)
        )
    }

    /// The bar paints on `surfaceContainerHigh`, which is new with it. It has to be a real step
    /// between the two containers that were already there, and it has to invert with the scheme —
    /// a light-scheme container in the dark is a white bar on a black page.
    func testTheSearchBarsContainerIsItsOwnRoleInBothSchemes() {
        for scheme in [ExpressiveColors.baselineLight, .baselineDark] {
            XCTAssertNotEqual(scheme.surfaceContainerHigh, scheme.surfaceContainer)
            XCTAssertNotEqual(scheme.surfaceContainerHigh, scheme.surfaceContainerHighest)
        }
        XCTAssertNotEqual(
            ExpressiveColors.baselineLight.surfaceContainerHigh,
            ExpressiveColors.baselineDark.surfaceContainerHigh
        )
    }

    /// Roles added after the first release carry defaults so a consumer's existing call keeps
    /// compiling, and the default is the baseline light value.
    func testTheNewRoleDefaultsToItsBaselineLightValue() {
        let colors = ExpressiveColors(
            primary: .black,
            onPrimary: .white,
            onPrimaryContainer: .black,
            surfaceContainerHighest: .gray,
            outline: .gray
        )
        XCTAssertEqual(colors.surfaceContainerHigh, ExpressiveColors.baselineLight.surfaceContainerHigh)
    }
}
