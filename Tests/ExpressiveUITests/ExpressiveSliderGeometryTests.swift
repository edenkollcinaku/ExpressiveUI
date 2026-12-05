import XCTest
@testable import ExpressiveUI

final class ExpressiveSliderGeometryTests: XCTestCase {
    /// A 300pt slider: 4pt of handle comes off the width, so the track is 296.
    private func geometry(length: CGFloat = 296, ticks: [Double] = []) -> ExpressiveSliderGeometry {
        ExpressiveSliderGeometry(length: length, tickFractions: ticks)
    }

    // MARK: - Handle position

    func testAContinuousHandleRunsTheWholeTrack() {
        let g = geometry()
        XCTAssertEqual(g.x(at: 0), 0)
        XCTAssertEqual(g.x(at: 0.5), 148)
        XCTAssertEqual(g.x(at: 1), 296)
    }

    func testFractionsOutsideZeroToOneAreClamped() {
        let g = geometry()
        XCTAssertEqual(g.x(at: -1), 0)
        XCTAssertEqual(g.x(at: 2), 296)
    }

    /// Discrete, an interior handle is positioned over the inset span so it lands on its tick; the
    /// two ends stay at the track's real ends so the slider still reaches its bounds.
    func testADiscreteHandleIsInsetByACornerExceptAtTheEnds() {
        let g = geometry(ticks: [0, 0.25, 0.5, 0.75, 1])
        XCTAssertEqual(g.x(at: 0), 0)
        XCTAssertEqual(g.x(at: 1), 296)
        // The interior span is the track less a corner at each end: 296 - 16 = 280.
        XCTAssertEqual(g.x(at: 0.5), 148)
        XCTAssertEqual(g.x(at: 0.25), 78)
    }

    /// An interior handle sits exactly on the tick it stands for — the whole point of the inset.
    func testADiscreteHandleLandsOnItsOwnTick() {
        let ticks: [Double] = [0, 0.25, 0.5, 0.75, 1]
        let g = geometry(ticks: ticks)
        // Drawn with the handle at the far end, so no gap swallows the interior ticks.
        let drawn = g.ticks(lower: nil, upper: 1)
        for fraction in [0.25, 0.5, 0.75] {
            let handle = g.x(at: fraction)
            XCTAssertTrue(
                drawn.contains { abs($0.x - handle) < 0.0001 },
                "no tick under the handle at \(fraction)"
            )
        }
    }

    /// Two ticks is just the two ends: nowhere in between to park, so it draws continuous.
    func testTwoTicksIsNotDiscrete() {
        XCTAssertFalse(geometry(ticks: [0, 1]).hasTicks)
        XCTAssertTrue(geometry(ticks: [0, 0.5, 1]).hasTicks)
    }

    /// The touch maps linearly even when the drawing does not, which is what Compose does: the
    /// value is snapped afterwards, so the drag never pulls against the inset.
    func testTheTouchMapsLinearlyAndIsClamped() {
        let g = geometry(ticks: [0, 0.5, 1])
        XCTAssertEqual(g.fraction(atX: 148), 0.5, accuracy: 0.0001)
        XCTAssertEqual(g.fraction(atX: -40), 0)
        XCTAssertEqual(g.fraction(atX: 400), 1)
    }

    // MARK: - Track runs

    /// The handle's 4pt plus the 6pt gap on each side: 8pt of track is missing either side of the
    /// handle's centre, and nothing is drawn into it.
    func testTheGapIsCutOnBothSidesOfTheHandle() {
        let g = geometry()
        let active = g.activeSegment(lower: nil, upper: 0.5)
        let inactive = g.inactiveSegments(lower: nil, upper: 0.5)
        XCTAssertEqual(g.gapExtent, 8)
        XCTAssertEqual(active?.end, 140)
        XCTAssertEqual(inactive.count, 1)
        XCTAssertEqual(inactive.first?.start, 156)
        XCTAssertEqual(inactive.first?.end, 296)
    }

    /// Outer ends fully round, the ends facing the handle 2pt.
    func testTheRunsOuterEndsAreRoundAndTheirInnerEndsAreNot() {
        let g = geometry()
        let active = g.activeSegment(lower: nil, upper: 0.5)
        let inactive = g.inactiveSegments(lower: nil, upper: 0.5).first
        XCTAssertEqual(active?.leadingCorner, 8)
        XCTAssertEqual(active?.trailingCorner, 2)
        XCTAssertEqual(inactive?.leadingCorner, 2)
        XCTAssertEqual(inactive?.trailingCorner, 8)
    }

    func testTheActiveRunIsGoneAtTheMinimum() {
        let g = geometry()
        XCTAssertNil(g.activeSegment(lower: nil, upper: 0))
        XCTAssertEqual(g.inactiveSegments(lower: nil, upper: 0).count, 1)
    }

    func testTheInactiveRunIsGoneAtTheMaximum() {
        let g = geometry()
        XCTAssertTrue(g.inactiveSegments(lower: nil, upper: 1).isEmpty)
        XCTAssertEqual(g.activeSegment(lower: nil, upper: 1)?.end, 288)
    }

    /// No run ever leaves the track, at any value.
    func testNoRunEverLeavesTheTrack() {
        let g = geometry()
        for step in 0...100 {
            let fraction = Double(step) / 100
            var runs = g.inactiveSegments(lower: nil, upper: fraction)
            if let active = g.activeSegment(lower: nil, upper: fraction) { runs.append(active) }
            for run in runs {
                XCTAssertGreaterThanOrEqual(run.start, 0, "at \(fraction)")
                XCTAssertLessThanOrEqual(run.end, g.length, "at \(fraction)")
                XCTAssertGreaterThan(run.width, 0, "at \(fraction)")
            }
        }
    }

    /// Two handles means three runs, with a gap around each handle.
    func testARangeSliderHasThreeRuns() {
        let g = geometry()
        let inactive = g.inactiveSegments(lower: 0.25, upper: 0.75)
        let active = g.activeSegment(lower: 0.25, upper: 0.75)
        XCTAssertEqual(inactive.count, 2)
        XCTAssertEqual(inactive[0].start, 0)
        XCTAssertEqual(inactive[0].end, 66)
        XCTAssertEqual(active?.start, 82)
        XCTAssertEqual(active?.end, 214)
        XCTAssertEqual(inactive[1].start, 230)
        XCTAssertEqual(inactive[1].end, 296)
    }

    /// Both ends of a range slider's track face a handle, so both get the 2pt corner and the active
    /// run between them is round at neither end.
    func testARangeSlidersActiveRunIsSquaredAtBothEnds() {
        let g = geometry()
        let active = g.activeSegment(lower: 0.25, upper: 0.75)
        XCTAssertEqual(active?.leadingCorner, 2)
        XCTAssertEqual(active?.trailingCorner, 2)
    }

    /// Handles close enough together leave no room for the filled run at all, and it is dropped
    /// rather than drawn inside out.
    func testACollapsedSelectionDrawsNoActiveRun() {
        let g = geometry()
        XCTAssertNil(g.activeSegment(lower: 0.5, upper: 0.5))
        XCTAssertNil(g.activeSegment(lower: 0.5, upper: 0.51))
    }

    // MARK: - Stop indicators

    /// The dot sits a corner in from the track's end, and belongs to the unfilled run — so dragging
    /// the handle onto it takes it away with the run it was on.
    func testTheStopIndicatorSitsACornerInFromTheEnd() {
        let g = geometry()
        XCTAssertEqual(g.inactiveSegments(lower: nil, upper: 0.5).first?.stopIndicator, 288)
        XCTAssertTrue(g.inactiveSegments(lower: nil, upper: 1).isEmpty)
    }

    func testARangeSliderCarriesADotAtEachEnd() {
        let g = geometry()
        let inactive = g.inactiveSegments(lower: 0.25, upper: 0.75)
        XCTAssertEqual(inactive[0].stopIndicator, 8)
        XCTAssertEqual(inactive[1].stopIndicator, 288)
    }

    /// A one-handled slider's filled run reaches the track's own start, so there is no unfilled run
    /// there and no dot — the dot marks the end the handle has not reached.
    func testAOneHandledSliderHasNoDotAtItsStart() {
        let g = geometry()
        let inactive = g.inactiveSegments(lower: nil, upper: 0.5)
        XCTAssertEqual(inactive.count, 1)
        XCTAssertEqual(inactive[0].start, 156)
    }

    /// An unfilled run too short to hold its own dot does not get one floating in the gap.
    func testADotIsDroppedWhenItsRunIsTooShortToHoldIt() {
        let g = geometry()
        // The handle at 0.99 leaves a run from ~301 to 296 — gone entirely — so step back to the
        // first value whose run exists but is shorter than a corner.
        let fraction = Double(296 - 8 - 4) / 296
        let run = g.inactiveSegments(lower: nil, upper: fraction).first
        XCTAssertNotNil(run)
        XCTAssertNil(run?.stopIndicator)
    }

    // MARK: - Ticks

    /// Five values means five ticks, less the one the stop indicator already draws and the one
    /// under the handle.
    func testTicksSkipTheStopIndicatorAndTheHandle() {
        let g = geometry(ticks: [0, 0.25, 0.5, 0.75, 1])
        let ticks: [CGFloat] = g.ticks(lower: nil, upper: 0.5).map(\.x)
        XCTAssertEqual(ticks, [8, 78, 218])
    }

    /// At the minimum the first tick falls inside the handle's gap, so it goes too.
    func testATickInsideTheHandlesGapIsDropped() {
        let g = geometry(ticks: [0, 0.25, 0.5, 0.75, 1])
        XCTAssertFalse(g.ticks(lower: nil, upper: 0).contains { $0.x == 8 })
        XCTAssertTrue(g.ticks(lower: nil, upper: 1).contains { $0.x == 8 })
    }

    /// Which track a tick has landed on is what decides its colour, so that has to be right.
    func testATickKnowsWhichTrackItIsOn() {
        let g = geometry(ticks: [0, 0.25, 0.5, 0.75, 1])
        let ticks = g.ticks(lower: nil, upper: 0.5)
        for tick in ticks {
            XCTAssertEqual(tick.isOverActiveTrack, tick.x <= g.x(at: 0.5))
        }
        XCTAssertTrue(ticks.contains { $0.isOverActiveTrack })
        XCTAssertTrue(ticks.contains { !$0.isOverActiveTrack })
    }

    /// A range slider draws a dot at both ends, so both end ticks go.
    func testARangeSliderDropsBothEndTicks() {
        let g = geometry(ticks: [0, 0.25, 0.5, 0.75, 1])
        let ticks = g.ticks(lower: 0.25, upper: 0.75)
        XCTAssertFalse(ticks.contains { $0.x == 8 })
        XCTAssertFalse(ticks.contains { $0.x == 288 })
    }

    func testAContinuousSliderHasNoTicks() {
        XCTAssertTrue(geometry().ticks(lower: nil, upper: 0.5).isEmpty)
    }

    /// No tick is ever drawn inside a gap, at any value — that is the collision the skipping exists
    /// to prevent.
    func testNoTickEverLandsInsideAGap() {
        let g = geometry(ticks: (0...20).map { Double($0) / 20 })
        for step in 0...100 {
            let fraction = Double(step) / 100
            let handle = g.x(at: fraction)
            for tick in g.ticks(lower: nil, upper: fraction) {
                XCTAssertGreaterThan(abs(tick.x - handle), g.gapExtent, "at \(fraction)")
            }
        }
    }

    // MARK: - Degenerate tracks

    /// A slider laid out with no width must not produce a negative run.
    func testAZeroLengthTrackDrawsNothing() {
        let g = geometry(length: 0)
        XCTAssertNil(g.activeSegment(lower: nil, upper: 0.5))
        XCTAssertTrue(g.inactiveSegments(lower: nil, upper: 0.5).isEmpty)
        XCTAssertEqual(g.fraction(atX: 10), 0)
    }

    func testANegativeWidthIsTreatedAsZero() {
        XCTAssertEqual(ExpressiveSliderGeometry(length: -50).length, 0)
    }

    /// A track shorter than its own corners would draw a bow tie if the radii were taken as given.
    func testCornersAreClampedToWhatTheRunCanTake() {
        let segment = ExpressiveSliderTrackSegment(
            start: 0,
            end: 3,
            leadingCorner: 8,
            trailingCorner: 8,
            stopIndicator: nil
        )
        let path = ExpressiveSliderGeometry.path(for: segment, height: 16, centreY: 8)
        XCTAssertTrue(path.boundingBox.width <= 3.0001)
        XCTAssertFalse(path.isEmpty)
    }
}

final class ExpressiveSliderScaleTests: XCTestCase {
    func testFractionAndValueAreInverses() {
        let bounds = 20.0...80.0
        for step in 0...10 {
            let fraction = Double(step) / 10
            let value = ExpressiveSliderScale.value(atFraction: fraction, in: bounds, step: nil)
            XCTAssertEqual(ExpressiveSliderScale.fraction(of: value, in: bounds), fraction, accuracy: 0.0001)
        }
    }

    func testValuesAreClampedToTheBounds() {
        let bounds = 0.0...10.0
        XCTAssertEqual(ExpressiveSliderScale.fraction(of: -5, in: bounds), 0)
        XCTAssertEqual(ExpressiveSliderScale.fraction(of: 50, in: bounds), 1)
        XCTAssertEqual(ExpressiveSliderScale.value(atFraction: 2, in: bounds, step: nil), 10)
    }

    func testAnEmptyRangeDoesNotDivideByZero() {
        XCTAssertEqual(ExpressiveSliderScale.fraction(of: 5, in: 5.0...5.0), 0)
        XCTAssertTrue(ExpressiveSliderScale.tickFractions(in: 5.0...5.0, step: 1).isEmpty)
    }

    func testAStepSnapsToTheNearestReachableValue() {
        let bounds = 0.0...5.0
        XCTAssertEqual(ExpressiveSliderScale.value(atFraction: 0.41, in: bounds, step: 1), 2)
        XCTAssertEqual(ExpressiveSliderScale.value(atFraction: 0.49, in: bounds, step: 1), 2)
        XCTAssertEqual(ExpressiveSliderScale.value(atFraction: 0.51, in: bounds, step: 1), 3)
    }

    /// Every reachable value gets a tick, and the two ends are in the list — the drawing needs them
    /// to know which ones to leave out.
    func testTicksLandOnEveryReachableValue() {
        let fractions = ExpressiveSliderScale.tickFractions(in: 0.0...4.0, step: 1)
        XCTAssertEqual(fractions, [0, 0.25, 0.5, 0.75, 1])
    }

    /// A step that does not divide the range leaves the last interval short rather than running
    /// past the end, so the final tick is the upper bound itself.
    func testAnUnevenStepPutsItsLastTickOnTheUpperBound() {
        let fractions = ExpressiveSliderScale.tickFractions(in: 0.0...1.0, step: 0.3)
        XCTAssertEqual(fractions.count, 5)
        XCTAssertEqual(fractions[3], 0.9, accuracy: 0.0001)
        XCTAssertEqual(fractions.last, 1)
    }

    /// Counted from the index rather than accumulated, so a long run of ticks does not drift off
    /// the values it stands for.
    func testManyTicksDoNotDrift() {
        let fractions = ExpressiveSliderScale.tickFractions(in: 0.0...100.0, step: 0.1)
        XCTAssertEqual(fractions.count, 1001)
        XCTAssertEqual(fractions[500], 0.5, accuracy: 1e-12)
        XCTAssertEqual(fractions.last, 1)
    }

    /// A step small enough to ask for a million marks gets none; the value still snaps.
    func testAnAbsurdStepDrawsNoTicksAtAll() {
        XCTAssertTrue(ExpressiveSliderScale.tickFractions(in: 0.0...1.0, step: 1e-9).isEmpty)
        XCTAssertEqual(
            ExpressiveSliderScale.value(atFraction: 0.5, in: 0.0...1.0, step: 0.5),
            0.5
        )
    }

    func testNoStepMeansNoTicks() {
        XCTAssertTrue(ExpressiveSliderScale.tickFractions(in: 0.0...1.0, step: nil).isEmpty)
        XCTAssertTrue(ExpressiveSliderScale.tickFractions(in: 0.0...1.0, step: 0).isEmpty)
    }
}
