import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveLoadingIndicatorTests: XCTestCase {
    /// The oval reaches furthest out from its centre, and the rest are drawn small enough to match
    /// it. A circle and a burst need no room to turn in.
    func testShapesAreDrawnAtComposesScale() {
        let spinning = ExpressiveLoadingSequence(ExpressiveLoadingIndicator.indeterminateShapes, isCircular: true)
        XCTAssertEqual(spinning.scale * 48, 32.9, accuracy: 0.05)
        let filling = ExpressiveLoadingSequence(ExpressiveLoadingIndicator.determinateShapes, isCircular: false)
        XCTAssertEqual(filling.scale * 48, 38, accuracy: 0.05)
    }

    func testTheSequenceGoesRoundOnlyWhenItSpins() {
        let shapes = ExpressiveLoadingIndicator.indeterminateShapes
        XCTAssertEqual(ExpressiveLoadingSequence(shapes, isCircular: true).morphs.count, 7)
        XCTAssertEqual(ExpressiveLoadingSequence(shapes, isCircular: false).morphs.count, 6)
        XCTAssertEqual(ExpressiveLoadingSequence([shapes[0]], isCircular: false).morphs.count, 1)
        XCTAssertEqual(ExpressiveLoadingSequence([shapes[0]], isCircular: true).morphs.count, 1)
        XCTAssertEqual(ExpressiveLoadingSequence([], isCircular: true).morphs.count, 0)
    }

    /// It arrives, a little past where it was going, 298ms in, and then rests.
    func testTheSpringIsCutOffAndRests() {
        XCTAssertEqual(ExpressiveLoadingMoment.spring(at: 0), 0, accuracy: 0.0001)
        XCTAssertEqual(ExpressiveLoadingMoment.spring(at: 0.296), 1.09, accuracy: 0.01)
        XCTAssertEqual(ExpressiveLoadingMoment.spring(at: 0.299), 1)
        XCTAssertEqual(ExpressiveLoadingMoment.spring(at: 0.6), 1)
    }

    func testEachMorphBringsAQuarterTurn() {
        XCTAssertEqual(ExpressiveLoadingMoment.indeterminate(at: 0).rotation, 90, accuracy: 0.0001)
        let rested = ExpressiveLoadingMoment.indeterminate(at: 0.64)
        XCTAssertEqual(rested.rotation, 180 + 0.64 / 4.666 * 360, accuracy: 0.0001)
        XCTAssertEqual(rested.place(among: 7).index, 0)
        XCTAssertEqual(ExpressiveLoadingMoment.indeterminate(at: 0.66).place(among: 7).index, 1)
        XCTAssertEqual(ExpressiveLoadingMoment.indeterminate(at: 7.2 * 0.65).place(among: 7).index, 0)
        XCTAssertEqual(ExpressiveLoadingMoment.indeterminate(at: 0.3, isTurning: false).rotation, 0)
    }

    func testProgressIsAPlaceInTheSequence() {
        let start = ExpressiveLoadingMoment.determinate(0).place(among: 3)
        XCTAssertEqual(start.index, 0)
        XCTAssertEqual(start.progress, 0)
        let middle = ExpressiveLoadingMoment.determinate(0.5).place(among: 3)
        XCTAssertEqual(middle.index, 1)
        XCTAssertEqual(middle.progress, 0.5, accuracy: 0.0001)
        let end = ExpressiveLoadingMoment.determinate(1).place(among: 3)
        XCTAssertEqual(end.index, 2)
        XCTAssertEqual(end.progress, 1)
        XCTAssertEqual(ExpressiveLoadingMoment.determinate(1).rotation, -180)
        XCTAssertEqual(ExpressiveLoadingMoment.determinate(1, extraTurn: -90).rotation, -270, "a pull beyond the threshold")
    }

    /// A sequence written with the older shapes draws the same polygons.
    func testTheOlderShapesHaveTheirPolygonsBehindThem() {
        XCTAssertEqual(
            ExpressiveMaterialShape.indeterminateSequence.map(\.polygon),
            ExpressiveLoadingIndicator.indeterminateShapes
        )
        let turned = ExpressiveMaterialShape.pentagon.rotated(by: .pi / 2)
        XCTAssertEqual(turned.polygon, ExpressiveMaterialShapes.pentagon.rotated(byDegrees: 90))
    }
}
