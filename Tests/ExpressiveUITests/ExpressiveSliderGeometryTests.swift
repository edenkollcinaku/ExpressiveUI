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

    /// A run no longer than its own corner is not drawn, and takes its dot with it. The filled run's
    /// far end is a small corner, so it goes at the same length.
    func testARunShorterThanItsCornerIsDropped() {
        let g = geometry()
        XCTAssertTrue(g.inactiveSegments(lower: nil, upper: 280.0 / 296).isEmpty)
        XCTAssertEqual(g.inactiveSegments(lower: nil, upper: 279.0 / 296).first?.stopIndicator, 288)
        XCTAssertNil(g.activeSegment(lower: nil, upper: 16.0 / 296))
        XCTAssertNotNil(g.activeSegment(lower: nil, upper: 17.0 / 296))
    }

    /// From right to left the filled run comes in sooner. Compose compares it with its left corner,
    /// which there is the one at the handle.
    func testAMirroredFilledRunIsDrawnFromItsSmallCorner() {
        let g = ExpressiveSliderGeometry(length: 296, isMirrored: true)
        XCTAssertNil(g.activeSegment(lower: nil, upper: 10.0 / 296))
        XCTAssertEqual(g.activeSegment(lower: nil, upper: 11.0 / 296)?.leadingCorner, 8)
        XCTAssertTrue(g.inactiveSegments(lower: nil, upper: 280.0 / 296).isEmpty)
    }

    /// Between two handles there is only the small corner to make room for.
    func testTheRunBetweenTwoHandlesOnlyNeedsItsSmallCorners() {
        let g = geometry()
        XCTAssertNil(g.activeSegment(lower: 100.0 / 296, upper: 118.0 / 296))
        XCTAssertNotNil(g.activeSegment(lower: 100.0 / 296, upper: 118.5 / 296))
    }

    /// `enableCornerShrinking`: every run is drawn, however short, until there is nothing of it left.
    func testARunThatShrinksItsCornersIsDrawnToTheEnd() {
        let g = ExpressiveSliderGeometry(length: 296, shrinksCorners: true)
        XCTAssertEqual(g.inactiveSegments(lower: nil, upper: 287.0 / 296).first?.width ?? 0, 1, accuracy: 0.001)
        XCTAssertTrue(g.inactiveSegments(lower: nil, upper: 288.5 / 296).isEmpty)
        XCTAssertEqual(g.activeSegment(lower: nil, upper: 9.0 / 296)?.width ?? 0, 1, accuracy: 0.001)
    }

    /// With steps the dots are a corner in, so the run has to reach them.
    func testASteppedTrackNeverShrinksItsCorners() {
        let g = ExpressiveSliderGeometry(length: 296, tickFractions: [0, 0.01, 0.99, 1], shrinksCorners: true)
        XCTAssertTrue(g.inactiveSegments(lower: nil, upper: 0.99).isEmpty)
    }

    func testWithoutAGapTheRunsMeetUnderTheHandle() {
        let g = ExpressiveSliderGeometry(length: 296, gap: 0)
        XCTAssertEqual(g.activeSegment(lower: nil, upper: 0.5)?.end, 148)
        XCTAssertEqual(g.inactiveSegments(lower: nil, upper: 0.5).first?.start, 148)
    }

    /// A focused handle's ring needs room, and only around that handle.
    func testAFocusRingWidensTheGapAroundItsOwnHandle() {
        var g = geometry()
        g.lowerRing = 4
        let inactive = g.inactiveSegments(lower: 0.25, upper: 0.75)
        XCTAssertEqual(inactive[0].end, 62)
        XCTAssertEqual(g.activeSegment(lower: 0.25, upper: 0.75)?.start, 86)
        XCTAssertEqual(inactive[1].start, 230)
    }

    // MARK: - Centred

    private func centred(ticks: [Double] = []) -> ExpressiveSliderGeometry {
        ExpressiveSliderGeometry(length: 296, tickFractions: ticks, isCentred: true, shrinksCorners: true)
    }

    /// Filled from the middle out to the handle, squared at both ends. The gap in the middle has no
    /// handle in it, so it is only the 6pt.
    func testACentredSliderFillsFromTheMiddle() {
        let right = centred().activeSegment(lower: nil, upper: 0.75)
        XCTAssertEqual(right?.start, 148)
        XCTAssertEqual(right?.end, 214)
        XCTAssertEqual(right?.leadingCorner, 2)
        let runs = centred().inactiveSegments(lower: nil, upper: 0.75)
        XCTAssertEqual(runs.map(\.end), [142, 296])
        XCTAssertEqual(runs.map(\.start), [0, 230])
        XCTAssertEqual(runs.map(\.stopIndicator), [8, 288])
    }

    func testACentredSliderIsTheSameOnEitherSide() {
        let g = centred()
        for step in 0...50 {
            let left = Double(step) / 100
            let a = g.activeSegment(lower: nil, upper: left)
            let b = g.activeSegment(lower: nil, upper: 1 - left)
            XCTAssertEqual(a?.start ?? -1, b.map { 296 - $0.end } ?? -1, accuracy: 0.001, "at \(left)")
            XCTAssertEqual(a?.end ?? -1, b.map { 296 - $0.start } ?? -1, accuracy: 0.001, "at \(left)")
        }
    }

    /// At rest in the middle there is nothing filled, and the handle has its gap on both sides.
    func testACentredSliderAtItsMiddleIsUnfilled() {
        XCTAssertNil(centred().activeSegment(lower: nil, upper: 0.5))
        XCTAssertEqual(centred().inactiveSegments(lower: nil, upper: 0.5).map(\.end), [140, 296])
        XCTAssertEqual(centred().inactiveSegments(lower: nil, upper: 0.5).map(\.start), [0, 156])
    }

    func testACentredSlidersTicksAreColouredByTheRunTheyAreOn() {
        let g = centred(ticks: [0, 0.25, 0.5, 0.75, 1])
        XCTAssertEqual(g.ticks(lower: nil, upper: 1), [
            ExpressiveSliderTick(x: 78, isOverActiveTrack: false),
            ExpressiveSliderTick(x: 218, isOverActiveTrack: true),
        ])
        XCTAssertEqual(g.ticks(lower: nil, upper: 0), [
            ExpressiveSliderTick(x: 78, isOverActiveTrack: true),
            ExpressiveSliderTick(x: 218, isOverActiveTrack: false),
        ])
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

    /// Without stop indicators the end ticks have nothing to collide with.
    func testTheEndTicksComeBackWithoutStopIndicators() {
        let g = ExpressiveSliderGeometry(length: 296, tickFractions: [0, 0.5, 1], hasStopIndicators: false)
        XCTAssertEqual(g.ticks(lower: 0, upper: 0.5).map(\.x), [288])
        XCTAssertEqual(g.ticks(lower: nil, upper: 0).map(\.x), [148, 288])
        XCTAssertNil(g.inactiveSegments(lower: nil, upper: 0.5).first?.stopIndicator)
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
                XCTAssertGreaterThan(abs(tick.x - handle), 8, "at \(fraction)")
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

    /// Both radii shrink by the same amount, so a short run keeps its shape. Clamping each to half
    /// the width would have rounded the inner end instead.
    func testAShortRunsCornersShrinkTogether() {
        let segment = ExpressiveSliderTrackSegment(start: 0, end: 5, leadingCorner: 2, trailingCorner: 8)
        let path = ExpressiveSliderGeometry.path(for: segment, height: 16, centreY: 8)
        // Scaled by a half, to 1 and 4: 1pt in from the inner end the edge is already level.
        XCTAssertTrue(path.contains(CGPoint(x: 1.05, y: 0.05)))
        XCTAssertFalse(path.contains(CGPoint(x: 4.5, y: 0.5)))
    }

    // MARK: - Direction

    func testARightToLeftSliderMeasuresFromTheRight() {
        let axis = ExpressiveSliderAxis(axis: .horizontal, isReversed: true, size: CGSize(width: 300, height: 48))
        XCTAssertEqual(axis.distance(to: CGPoint(x: 290, y: 3)), 10)
        XCTAssertEqual(axis.point(at: 10), CGPoint(x: 290, y: 24))
        XCTAssertEqual(CGPoint(x: 10, y: 4).applying(axis.transform), CGPoint(x: 290, y: 28))
    }

    func testAVerticalSliderRunsDownItsHeight() {
        let down = ExpressiveSliderAxis(axis: .vertical, size: CGSize(width: 48, height: 300))
        XCTAssertEqual(down.length, 300)
        XCTAssertEqual(down.distance(to: CGPoint(x: 3, y: 10)), 10)
        XCTAssertEqual(CGPoint(x: 10, y: 4).applying(down.transform), CGPoint(x: 28, y: 10))
        XCTAssertEqual(down.box(at: 100, along: 4, across: 44), CGRect(x: 2, y: 98, width: 44, height: 4))
    }

    func testAVerticalSliderCanFillUpwards() {
        let up = ExpressiveSliderAxis(axis: .vertical, isReversed: true, size: CGSize(width: 48, height: 300))
        XCTAssertEqual(up.distance(to: CGPoint(x: 3, y: 10)), 290)
        XCTAssertEqual(CGPoint(x: 10, y: 0).applying(up.transform), CGPoint(x: 24, y: 290))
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

    /// A step that divides the range must not make an extra one out of a rounding error, nor leave
    /// the last tick a hair short of the bound.
    func testTheUpperBoundIsAlwaysReachable() {
        let ranges: [(ClosedRange<Double>, Double, Int)] = [
            (0...1, 0.1, 10), (0...0.9, 0.3, 3), (0...1.8, 0.3, 6), (0.1...0.4, 0.1, 3), (0...10, 3, 4), (-50...50, 10, 10),
            (0...1, 5, 1), (0...1, 1e12, 1), (0...1, .infinity, 1),
        ]
        for (bounds, step, count) in ranges {
            XCTAssertEqual(ExpressiveSliderScale.intervals(in: bounds, step: step), Double(count), "\(bounds) by \(step)")
            XCTAssertEqual(ExpressiveSliderScale.value(atFraction: 1, in: bounds, step: step), bounds.upperBound)
            XCTAssertEqual(ExpressiveSliderScale.snapped(bounds.upperBound, in: bounds, step: step), bounds.upperBound)
            XCTAssertEqual(ExpressiveSliderScale.tickFractions(in: bounds, step: step).last, 1)
        }
    }

    /// 9 and 10 are both reachable in 0...10 by threes, and the middle of that short interval is 9.5.
    func testAShortLastIntervalSnapsToWhicheverEndIsNearer() {
        XCTAssertEqual(ExpressiveSliderScale.snapped(9.4, in: 0...10, step: 3), 9)
        XCTAssertEqual(ExpressiveSliderScale.snapped(9.6, in: 0...10, step: 3), 10)
        XCTAssertEqual(ExpressiveSliderScale.snapped(7.4, in: 0...10, step: 3), 6)
    }

    func testAValueThatIsNotANumberIsTheLowerBound() {
        XCTAssertEqual(ExpressiveSliderScale.snapped(.nan, in: 2...4, step: nil), 2)
        XCTAssertEqual(ExpressiveSliderScale.snapped(.nan, in: 2...4, step: 1), 2)
        XCTAssertEqual(ExpressiveSliderScale.fraction(of: .nan, in: 2...4), 0)
        XCTAssertEqual(ExpressiveSliderScale.value(atFraction: .nan, in: 2...4, step: nil), 2)
        XCTAssertEqual(ExpressiveSliderScale.snapped(.infinity, in: 2...4, step: 1), 4)
    }

    func testNoStepMeansNoTicks() {
        XCTAssertTrue(ExpressiveSliderScale.tickFractions(in: 0.0...1.0, step: nil).isEmpty)
        XCTAssertTrue(ExpressiveSliderScale.tickFractions(in: 0.0...1.0, step: 0).isEmpty)
    }
}
