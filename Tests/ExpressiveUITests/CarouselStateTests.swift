import XCTest
@testable import ExpressiveUI

@MainActor
final class CarouselStateTests: XCTestCase {
    /// A scroller on a clock the test turns by hand.
    private final class Rig {
        var time: TimeInterval = 100
        private(set) var scroller: CarouselScroller!

        @MainActor
        init(
            _ metrics: CarouselMetrics,
            item: Int = 0,
            fling: ExpressiveCarouselFling = .singleAdvance
        ) {
            scroller = CarouselScroller(position: CarouselPosition(item: item), now: { [unowned self] in time })
            scroller.fling = fling
            scroller.layOut(metrics)
        }

        @MainActor var offset: CGFloat { scroller.offset(in: scroller.metrics) }

        @MainActor
        func run(for seconds: TimeInterval, _ frame: () -> Void = {}) {
            let end = time + seconds
            while time < end {
                time += 1 / 120
                scroller.advance(to: time)
                frame()
            }
        }

        @MainActor
        func drag(_ distance: CGFloat, velocity: CGFloat) {
            scroller.beginDrag()
            scroller.drag(by: distance)
            scroller.endDrag(velocity: velocity)
        }
    }

    private let multiBrowse = CarouselMetrics.onPhone(.multiBrowse(preferredItemWidth: 186), itemCount: 20)

    // MARK: Dragging

    func testTheContentFollowsTheFinger() {
        let rig = Rig(multiBrowse, item: 5)
        let start = rig.offset
        rig.scroller.beginDrag()
        rig.scroller.drag(by: 30)
        XCTAssertEqual(rig.offset, start + 30, accuracy: 0.001)
        rig.scroller.drag(by: -50)
        XCTAssertEqual(rig.offset, start - 20, accuracy: 0.001)
    }

    /// Past the end the row stretches instead of moving, and the finger lets the stretch out again on
    /// its way back.
    func testADragPastTheEndPullsAtIt() {
        let rig = Rig(multiBrowse)
        rig.scroller.beginDrag()
        rig.scroller.drag(by: 30)
        rig.scroller.drag(by: -130)
        XCTAssertEqual(rig.offset, 0)
        XCTAssertEqual(rig.scroller.pull, -100, accuracy: 0.001)
        rig.scroller.drag(by: 60)
        XCTAssertEqual(rig.offset, 0)
        XCTAssertEqual(rig.scroller.pull, -40, accuracy: 0.001)
        rig.scroller.drag(by: 50)
        XCTAssertEqual(rig.offset, 10, accuracy: 0.001)
        XCTAssertEqual(rig.scroller.pull, 0)
    }

    func testAPullLetsGoWithoutOvershooting() {
        let rig = Rig(multiBrowse, item: 19)
        rig.drag(300, velocity: 900)
        XCTAssertFalse(rig.scroller.isMoving, "it is where it was, only stretched")
        var last = rig.scroller.pull
        XCTAssertEqual(last, 300, accuracy: 0.001)
        rig.run(for: 0.7) {
            XCTAssertTrue((0...last).contains(rig.scroller.pull))
            last = rig.scroller.pull
        }
        XCTAssertEqual(last, 0)
        XCTAssertEqual(rig.scroller.position, CarouselPosition(item: 19))
    }

    /// Flung away from the end while it is still letting go, and caught in the middle of that.
    func testAPullIsNotMistakenForScrolling() {
        let rig = Rig(.onPhone(.uncontained(itemWidth: 186)), fling: .noSnap)
        rig.drag(-200, velocity: 2000)
        rig.run(for: 0.05)
        let offset = rig.offset
        XCTAssertGreaterThan(offset, 0)
        XCTAssertLessThan(rig.scroller.pull, 0)
        rig.scroller.beginDrag()
        rig.scroller.drag(by: 1)
        XCTAssertEqual(rig.offset, offset, accuracy: 0.001)
        rig.scroller.drag(by: -1)
        XCTAssertEqual(rig.offset, offset - 1, accuracy: 0.001)
    }

    func testARowThatDoesNotScrollDoesNotStretch() {
        let rig = Rig(.onPhone(.multiBrowse(), itemCount: 1))
        rig.drag(-200, velocity: 0)
        XCTAssertEqual(rig.scroller.pull, 0)
    }

    func testAFlingMovesOneItemHoweverHardItIs() {
        let rig = Rig(multiBrowse, item: 5)
        rig.drag(60, velocity: 8000)
        XCTAssertTrue(rig.scroller.isMoving)
        rig.run(for: 1)
        XCTAssertFalse(rig.scroller.isMoving)
        XCTAssertEqual(rig.scroller.position, CarouselPosition(item: 6))
    }

    func testAMultiBrowseFlingMovesSeveralAndLandsOnOne() {
        let rig = Rig(multiBrowse, item: 5, fling: .multiBrowse)
        rig.drag(60, velocity: 3000)
        rig.run(for: 3)
        XCTAssertGreaterThan(rig.scroller.position.item, 8)
        XCTAssertEqual(rig.scroller.position.fraction, 0, accuracy: 0.001)
    }

    func testAnUncontainedFlingGlidesAndStopsBetweenItems() {
        let rig = Rig(.onPhone(.uncontained(itemWidth: 186), itemCount: 20), fling: .noSnap)
        rig.drag(40, velocity: 1000)
        rig.run(for: 2)
        XCTAssertEqual(rig.offset, 40 + CarouselDecay(velocity: 1000).distance, accuracy: 0.01)
        XCTAssertFalse(rig.scroller.isMoving)
    }

    func testAGlideStopsAtTheEnd() {
        let rig = Rig(.onPhone(.uncontained(itemWidth: 186)), fling: .noSnap)
        rig.drag(100, velocity: 8000)
        rig.run(for: 1)
        XCTAssertEqual(rig.offset, rig.scroller.metrics.maxScrollOffset, accuracy: 0.001)
        XCTAssertFalse(rig.scroller.isMoving, "and does not go on running down behind the edge")
    }

    /// The content never jumps: not when the finger lets go, and not when it lands again halfway.
    func testCatchingItHalfwayDoesNotJump() {
        let rig = Rig(multiBrowse, item: 5)
        rig.drag(60, velocity: 1500)
        var last = rig.offset
        rig.run(for: 0.08) {
            XCTAssertLessThan(abs(rig.offset - last), 20)
            last = rig.offset
        }
        rig.scroller.beginDrag()
        XCTAssertEqual(rig.offset, last)
        rig.run(for: 0.5)
        XCTAssertEqual(rig.offset, last, "held still, it stays still")
        rig.scroller.endDrag(velocity: 0)
        rig.run(for: 1)
        XCTAssertEqual(rig.scroller.position.fraction, 0, accuracy: 0.001)
    }

    func testAnInterruptedDragStillLandsOnAnItem() {
        let rig = Rig(multiBrowse, item: 5)
        rig.scroller.beginDrag()
        rig.scroller.drag(by: 70)
        rig.scroller.endDrag(velocity: 0)
        rig.run(for: 1)
        XCTAssertEqual(rig.scroller.position, CarouselPosition(item: 5))
    }

    /// 90 points and the 10 it took to be called a drag are more than half of a 188-point item.
    func testTheSlopCountsTowardsHowFarItWent() {
        let rig = Rig(multiBrowse, item: 5)
        rig.scroller.beginDrag(slop: 10)
        rig.scroller.drag(by: 90)
        rig.scroller.endDrag(velocity: 0)
        rig.run(for: 1)
        XCTAssertEqual(rig.scroller.position.item, 6)
    }

    func testVelocityThatIsNotANumberIsNone() {
        let rig = Rig(multiBrowse, item: 5)
        rig.drag(20, velocity: .nan)
        rig.scroller.drag(by: .nan)
        rig.run(for: 1)
        XCTAssertEqual(rig.scroller.position, CarouselPosition(item: 5))
    }

    // MARK: Wheels

    func testEachNotchOfAWheelIsAnItem() {
        let rig = Rig(multiBrowse, item: 5)
        rig.scroller.turnWheel(by: 1)
        rig.scroller.turnWheel(by: 1)
        rig.run(for: 1)
        XCTAssertEqual(rig.scroller.position.item, 7)
        rig.scroller.turnWheel(by: -1)
        rig.run(for: 1)
        XCTAssertEqual(rig.scroller.position.item, 6)
    }

    func testAWheelMovesAnUncontainedCarouselByTheNotch() {
        let rig = Rig(.onPhone(.uncontained(itemWidth: 186)), fling: .noSnap)
        rig.scroller.turnWheel(by: 1)
        rig.run(for: 0.05)
        rig.scroller.turnWheel(by: 1)
        rig.run(for: 1)
        XCTAssertEqual(rig.offset, 128, accuracy: 0.001)
    }

    // MARK: From code

    func testScrollingToAnItem() {
        let rig = Rig(multiBrowse)
        rig.scroller.animate(to: 2, spring: ExpressiveSpring(dampingRatio: 1, stiffness: 1500))
        rig.run(for: 0.05)
        XCTAssertTrue(rig.offset > 0 && rig.offset < multiBrowse.restingOffset(of: 2))
        rig.run(for: 1)
        XCTAssertEqual(rig.scroller.position, CarouselPosition(item: 2))
    }

    /// From far away it starts one viewport short, so what goes by is only ever a viewport's worth.
    func testScrollingFarSkipsWhatIsInBetween() {
        for (start, target) in [(0, 15), (19, 3)] {
            let rig = Rig(multiBrowse, item: start)
            rig.scroller.animate(to: target, spring: ExpressiveSpring(dampingRatio: 1, stiffness: 1500))
            XCTAssertLessThanOrEqual(abs(rig.offset - multiBrowse.restingOffset(of: target)), 4 * multiBrowse.stride)
            rig.run(for: 1)
            XCTAssertEqual(rig.scroller.position, CarouselPosition(item: target))
        }
    }

    /// A hero shows the item before the one in focus, and starting from there would be a step back.
    func testScrollingFarNeverStartsByGoingBack() {
        let hero = CarouselMetrics.onPhone(.centeredHero(), itemCount: 20)
        for (start, target) in [(6, 8), (6, 9), (6, 15), (12, 10), (12, 9), (12, 2)] {
            let rig = Rig(hero, item: start)
            var last = rig.offset
            rig.scroller.animate(to: target, spring: ExpressiveSpring(dampingRatio: 1, stiffness: 1500))
            rig.run(for: 1) {
                XCTAssertTrue(target > start ? rig.offset >= last : rig.offset <= last, "\(start) to \(target)")
                last = rig.offset
            }
            XCTAssertEqual(rig.scroller.position, CarouselPosition(item: target))
        }
    }

    func testItemsPastTheEndsAreTheEnds() {
        let rig = Rig(multiBrowse)
        rig.scroller.jump(to: 400)
        XCTAssertEqual(rig.scroller.position, CarouselPosition(item: 19))
        rig.scroller.animate(to: -4, spring: ExpressiveSpring(dampingRatio: 1, stiffness: 1500))
        rig.run(for: 1)
        XCTAssertEqual(rig.scroller.position, CarouselPosition(item: 0))
    }

    func testAFingerComesBeforeCode() {
        let rig = Rig(multiBrowse, item: 5)
        rig.scroller.beginDrag()
        rig.scroller.animate(to: 9, spring: ExpressiveSpring(dampingRatio: 1, stiffness: 1500))
        rig.scroller.jump(to: 9)
        XCTAssertEqual(rig.scroller.position.item, 5)
        XCTAssertFalse(rig.scroller.isMoving)
    }

    // MARK: Layout

    func testANewWidthKeepsTheItemInFocus() {
        let rig = Rig(multiBrowse, item: 8)
        rig.scroller.layOut(.onPhone(.multiBrowse(preferredItemWidth: 186), itemCount: 20, width: 750))
        XCTAssertEqual(rig.scroller.position, CarouselPosition(item: 8))
    }

    func testANewWidthOnTheWayStillEndsAtTheItemAskedFor() {
        let rig = Rig(multiBrowse, item: 8)
        rig.scroller.animate(to: 9, spring: ExpressiveSpring(dampingRatio: 1, stiffness: 1500))
        rig.run(for: 0.05)
        rig.scroller.layOut(.onPhone(.multiBrowse(preferredItemWidth: 186), itemCount: 20, width: 750))
        rig.run(for: 1)
        XCTAssertEqual(rig.scroller.position, CarouselPosition(item: 9))
    }

    func testFewerItemsLeaveItAtTheLastOne() {
        let rig = Rig(multiBrowse, item: 15)
        rig.scroller.layOut(.onPhone(.multiBrowse(preferredItemWidth: 186), itemCount: 3))
        XCTAssertEqual(rig.scroller.position.item, 2)
        XCTAssertEqual(rig.offset, rig.scroller.metrics.maxScrollOffset, accuracy: 0.01)
    }

    /// A list that loads more of itself as its end comes near does so in the middle of a fling.
    func testMoreItemsDoNotStopAFling() {
        let layout = ExpressiveCarouselLayout.uncontained(itemWidth: 186)
        for (fling, layout) in [(ExpressiveCarouselFling.noSnap, layout), (.multiBrowse, .multiBrowse())] {
            let left = Rig(.onPhone(layout, itemCount: 20), fling: fling)
            left.drag(50, velocity: 2500)
            left.run(for: 3)

            let rig = Rig(.onPhone(layout, itemCount: 20), fling: fling)
            rig.drag(50, velocity: 2500)
            for count in [25, 30, 35] {
                rig.run(for: 0.1)
                rig.scroller.layOut(.onPhone(layout, itemCount: count))
                XCTAssertTrue(rig.scroller.isMoving)
            }
            rig.run(for: 3)
            XCTAssertEqual(rig.offset, left.offset, accuracy: 0.001)
        }
    }

    /// A fling that was going to stop at the end has somewhere to go once more items arrive.
    func testItemsArrivingBeyondTheEndLetAGlideRunOn() {
        let rig = Rig(.onPhone(.uncontained(itemWidth: 186), itemCount: 5), fling: .noSnap)
        let end = rig.scroller.metrics.maxScrollOffset
        rig.drag(100, velocity: 4000)
        rig.run(for: 0.05)
        XCTAssertLessThan(rig.offset, end)
        rig.scroller.layOut(.onPhone(.uncontained(itemWidth: 186), itemCount: 30))
        rig.run(for: 3)
        XCTAssertGreaterThan(rig.offset, end + 100)
    }

    /// Where the end was there is now an item like any other, that rests somewhere else.
    func testItemsArrivingDuringTheLastFlingStillLeaveItOnAnItem() {
        let rig = Rig(multiBrowse, item: 18)
        rig.drag(10, velocity: 500)
        rig.run(for: 0.02)
        XCTAssertTrue(rig.scroller.isMoving)
        rig.scroller.layOut(.onPhone(.multiBrowse(preferredItemWidth: 186), itemCount: 30))
        rig.run(for: 1)
        XCTAssertEqual(rig.scroller.position.fraction, 0, accuracy: 0.0001)
    }

    /// Photos that are still loading must not cost the carousel the item it was asked to start at.
    func testTheFirstItemWaitsForTheData() {
        let rig = Rig(.onPhone(.multiBrowse(), itemCount: 0), item: 4)
        XCTAssertEqual(rig.scroller.position.item, 4)
        rig.scroller.layOut(multiBrowse)
        XCTAssertEqual(rig.offset, multiBrowse.restingOffset(of: 4), accuracy: 0.001)
    }

    // MARK: The state

    func testTheStateFollowsTheCarousel() {
        let state = ExpressiveCarouselState(currentItem: 3)
        XCTAssertEqual(state.currentItem, 3)
        state.scroller.layOut(multiBrowse)
        XCTAssertFalse(state.isScrollInProgress)

        state.scroller.beginDrag()
        XCTAssertTrue(state.isScrollInProgress)
        state.scroller.drag(by: 50)
        XCTAssertEqual(state.currentItemOffsetFraction, 50 / multiBrowse.stride, accuracy: 0.001)
        state.scroller.drag(by: 80)
        XCTAssertEqual(state.currentItem, 4)
        XCTAssertLessThan(state.currentItemOffsetFraction, 0)
    }

    func testTheStateOnlySpeaksUpForAnotherItem() {
        let state = ExpressiveCarouselState()
        state.scroller.layOut(multiBrowse)
        state.scroller.beginDrag()
        var changes = 0
        let subscription = state.objectWillChange.sink { changes += 1 }
        for _ in 0..<10 { state.scroller.drag(by: 5) }
        XCTAssertEqual(changes, 0)
        state.scroller.drag(by: 100)
        XCTAssertEqual(changes, 1)
        subscription.cancel()
    }

    func testAStateWithoutACarouselCanBeMoved() {
        let state = ExpressiveCarouselState(currentItem: -3, currentItemOffsetFraction: .nan)
        XCTAssertEqual(state.currentItem, 0)
        state.animateScrollToItem(6)
        XCTAssertEqual(state.currentItem, 6)
        state.currentItem = 2
        XCTAssertEqual(state.currentItem, 2)
        XCTAssertEqual(ExpressiveCarouselState(currentItemOffsetFraction: 4).currentItemOffsetFraction, 0.5)
    }

    // MARK: Items

    func testAnItemKnowsWhichPartOfItShows() {
        let info = ExpressiveCarouselItemInfo(size: 60, minSize: 10, maxSize: 188, itemSize: CGSize(width: 188, height: 205))
        XCTAssertEqual(info.maskRect, CGRect(x: 64, y: 0, width: 60, height: 205))
        let bounds = CGRect(x: 0, y: 0, width: 188, height: 205)
        XCTAssertEqual(info.maskShape(ExpressiveCornerShape(.points(28))).path(in: bounds).boundingRect, info.maskRect)
    }

    func testAMaskStaysInsideTheViewItIsOn() {
        let shape = ExpressiveMaskShape(shape: ExpressiveCornerShape(0), maskRect: CGRect(x: 64, y: 0, width: 60, height: 205))
        XCTAssertEqual(shape.path(in: CGRect(x: 0, y: 0, width: 100, height: 40)).boundingRect, CGRect(x: 64, y: 0, width: 36, height: 40))
        XCTAssertTrue(shape.path(in: CGRect(x: 0, y: 0, width: 50, height: 40)).isEmpty)
    }

    func testAMaskOutsideACarouselIsTheWholeView() {
        let shape = ExpressiveMaskShape(shape: ExpressiveCornerShape(0), maskRect: .infinite)
        let bounds = CGRect(x: 10, y: 20, width: 100, height: 40)
        XCTAssertEqual(shape.path(in: bounds).boundingRect, bounds)
    }
}
