import SwiftUI
import XCTest

@testable import ExpressiveUI

/// A clock the test winds by hand.
@MainActor
final class ManualClock: ExpressiveFrameClock {
    private var onFrame: ((TimeInterval) -> Void)?
    private var time: TimeInterval = 0
    var isRunning: Bool { onFrame != nil }

    override func start(_ onFrame: @escaping (TimeInterval) -> Void) {
        self.onFrame = onFrame
        time = 0
    }

    override func stop() { onFrame = nil }

    /// One frame at a time, as a display would.
    func run(for duration: TimeInterval = 5, frame: TimeInterval = 1 / 120) {
        var elapsed = 0.0
        while onFrame != nil, elapsed <= duration {
            onFrame?(time)
            time += frame
            elapsed += frame
        }
    }
}

#if canImport(AppKit)
extension NSWindow {
    /// Presses the Escape key, and gives a sheet or a drawer the time to be gone.
    func pressEscape() throws {
        let press = try XCTUnwrap(
            NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: windowNumber, context: nil, characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}",
                isARepeat: false, keyCode: 53
            )
        )
        _ = performKeyEquivalent(with: press)
        settle(0.5)
    }
}
#endif

final class DraggableAnchorsTests: XCTestCase {
    private let anchors = ["low": 0, "middle": 400, "high": 800] as ExpressiveDraggableAnchors<String>

    private func target(from offset: CGFloat, velocity: CGFloat, threshold: CGFloat = 56) -> String? {
        anchors.target(from: offset, velocity: velocity, positionalThreshold: { _ in threshold }, velocityThreshold: 125)
    }

    func testClosest() {
        XCTAssertEqual(anchors.closest(to: 199), "low")
        XCTAssertEqual(anchors.closest(to: 201), "middle")
        XCTAssertEqual(anchors.closest(to: -50), "low")
        XCTAssertEqual(anchors.closest(to: 5000), "high")
        XCTAssertEqual(anchors.closest(to: 10, searchingUpwards: true), "middle")
        XCTAssertEqual(anchors.closest(to: 390, searchingUpwards: false), "low")
        XCTAssertNil(ExpressiveDraggableAnchors<String>().closest(to: 3))
    }

    /// A short sheet is partially expanded and expanded in the same place, and counts as expanded.
    func testTheLastOfTwoInTheSamePlaceWins() {
        let anchors = ["hidden": 800, "partial": 600, "expanded": 600] as ExpressiveDraggableAnchors<String>
        XCTAssertEqual(anchors.closest(to: 610), "expanded")
    }

    func testStillGoesToTheNearest() {
        XCTAssertEqual(target(from: 150, velocity: 0), "low")
        XCTAssertEqual(target(from: 250, velocity: 0), "middle")
    }

    func testAFlingGoesToTheNextOneItsWay() {
        XCTAssertEqual(target(from: 10, velocity: 125), "middle")
        XCTAssertEqual(target(from: 790, velocity: -125), "middle")
        XCTAssertEqual(target(from: 410, velocity: 3000), "high")
    }

    func testASlowDragHasToHaveComeFarEnough() {
        XCTAssertEqual(target(from: 55, velocity: 20), "low")
        XCTAssertEqual(target(from: 56, velocity: 20), "middle")
        XCTAssertEqual(target(from: 345, velocity: -20), "middle", "55 back from the middle")
        XCTAssertEqual(target(from: 344, velocity: -20), "low")
    }

    func testExtremes() {
        XCTAssertEqual((anchors.lowest), 0)
        XCTAssertEqual((anchors.highest), 800)
        XCTAssertNil(ExpressiveDraggableAnchors<String>().lowest)
        XCTAssertNil(
            ExpressiveDraggableAnchors<String>()
                .target(from: 0, velocity: 500, positionalThreshold: { _ in 56 }, velocityThreshold: 125)
        )
    }
}

final class SettleCurveTests: XCTestCase {
    private func spring(_ ratio: Double, _ stiffness: Double, from: CGFloat, to: CGFloat, velocity: CGFloat = 0) -> ExpressiveSettleCurve {
        ExpressiveSettleCurve(
            from: from, to: to, velocity: velocity,
            settle: .spring(ExpressiveSpring(dampingRatio: ratio, stiffness: stiffness))
        )
    }

    func testStartsWhereItIsAndEndsWhereItIsGoing() {
        for ratio in [0.6, 0.8, 0.9, 1] {
            let curve = spring(ratio, 380, from: 874, to: 437, velocity: -300)
            XCTAssertEqual(curve.state(at: 0).position, 874, accuracy: 1e-9)
            XCTAssertEqual(curve.state(at: 0).velocity, -300, accuracy: 1e-9)
            XCTAssertEqual(curve.state(at: curve.duration).position, 437, accuracy: 0.01)
        }
    }

    /// The speed is what the next movement carries on with, so it has to be the slope of the curve.
    func testTheVelocityIsTheSlope() {
        for ratio in [0.6, 0.8, 1] {
            let curve = spring(ratio, 700, from: 0, to: 300, velocity: 900)
            for time in stride(from: 0.02, through: 0.4, by: 0.02) {
                let slope = (curve.state(at: time + 1e-6).position - curve.state(at: time - 1e-6).position) / 2e-6
                XCTAssertEqual(curve.state(at: time).velocity, slope, accuracy: 0.05)
            }
        }
    }

    /// `e^(-πζ/√(1-ζ²))` past the end, half a damped period in.
    func testAnUnderdampedSpringOvershootsByWhatItShould() {
        let curve = spring(0.8, 380, from: 874, to: 437)
        let lowest = stride(from: 0, through: 1, by: 0.001).map { curve.state(at: $0).position }.min()!
        XCTAssertEqual(lowest, 437 - 437 * exp(-Double.pi * 0.8 / 0.6), accuracy: 0.05)
    }

    func testACriticalSpringDoesNot() {
        let curve = spring(1, 3800, from: 437, to: 874)
        for time in stride(from: 0, through: 1, by: 0.005) {
            XCTAssertLessThanOrEqual(curve.state(at: time).position, 874)
        }
    }

    func testNowhereToGoTakesNoTime() {
        XCTAssertEqual(spring(0.8, 380, from: 12, to: 12).duration, 0)
        XCTAssertEqual(spring(1, 380, from: 12, to: 12).duration, 0)
    }

    func testATweenIgnoresTheVelocity() {
        let curve = ExpressiveSettleCurve(from: 0, to: 100, velocity: 9999, settle: .timed(.legacy, duration: 0.256))
        XCTAssertEqual(curve.state(at: 0).position, 0, accuracy: 1e-6)
        XCTAssertEqual(curve.state(at: 0.256).position, 100)
        XCTAssertEqual(curve.duration, 0.256)
    }

    func testDecayStopsWhereItSaysItWill() {
        let decay = ExpressiveDecay(from: 10, velocity: -1200)
        XCTAssertEqual(decay.state(at: 20).position, decay.destination, accuracy: 0.05)
        XCTAssertEqual(ExpressiveDecay(from: 10, velocity: 0).destination, 10)
    }
}

@MainActor
final class AnchoredDraggableTests: XCTestCase {
    private enum Place { case low, middle, high }

    private var clock: ManualClock!
    private var draggable: ExpressiveAnchoredDraggable<Place>!
    private let spring = ExpressiveSettle.spring(ExpressiveMotionScheme.expressive.defaultSpatialSpring)
    private var behavior: ExpressiveFlingBehavior {
        ExpressiveFlingBehavior(positionalThreshold: { _ in 56 }, velocityThreshold: 125, settle: spring)
    }

    override func setUp() async throws {
        await MainActor.run {
            clock = ManualClock()
            draggable = ExpressiveAnchoredDraggable(initialValue: .low, clock: clock)
            draggable.update([.low: 0, .middle: 400, .high: 800], target: .low)
        }
    }

    func testTheFirstAnchorsPutItInItsPlace() {
        XCTAssertEqual(draggable.offset, 0)
        let empty = ExpressiveAnchoredDraggable(initialValue: Place.low, clock: ManualClock())
        XCTAssertNil(empty.offset)
        XCTAssertEqual(empty.drag(by: 30), 0, "nowhere to go yet")
        XCTAssertNil(empty.offset)
    }

    func testADragStopsAtTheLastAnchor() {
        draggable.hold()
        XCTAssertEqual(draggable.drag(by: -20), 0)
        XCTAssertEqual(draggable.drag(by: 700), 700)
        XCTAssertEqual(draggable.drag(by: 700), 100)
        XCTAssertEqual(draggable.offset, 800)
    }

    func testTheValueChangesHalfWay() {
        draggable.hold()
        draggable.drag(by: 199)
        XCTAssertEqual(draggable.currentValue, .low)
        XCTAssertEqual(draggable.targetValue, .low)
        draggable.drag(by: 1)
        XCTAssertEqual(draggable.currentValue, .middle)
        XCTAssertEqual(draggable.settledValue, .low, "still in the hand")
        draggable.drag(by: 400)
        XCTAssertEqual(draggable.currentValue, .high)
    }

    func testAFlingSettlesWithoutOvershooting() {
        draggable.hold()
        draggable.drag(by: 60)
        var highest: CGFloat = 0
        draggable.onMove = { [draggable] in highest = max(highest, draggable!.offset!) }
        var arrived: Bool?
        draggable.fling(velocity: 2500, behavior: behavior) { arrived = $0 }
        XCTAssertFalse(draggable.isAnimationRunning, "a fling is caught by moving, not by touching")
        clock.run()
        XCTAssertEqual(draggable.offset, 400)
        XCTAssertEqual(highest, 400)
        XCTAssertEqual(draggable.settledValue, .middle)
        XCTAssertEqual(arrived, true)
        XCTAssertFalse(clock.isRunning)
    }

    func testAnAnimationDoesOvershoot() {
        var highest: CGFloat = 0
        draggable.onMove = { [draggable] in highest = max(highest, draggable!.offset!) }
        draggable.animate(to: .middle, with: spring)
        XCTAssertTrue(draggable.isAnimationRunning)
        XCTAssertEqual(draggable.targetValue, .middle)
        clock.run()
        XCTAssertGreaterThan(highest, 404)
        XCTAssertEqual(draggable.offset, 400)
        XCTAssertFalse(draggable.isAnimationRunning)
    }

    func testAFingerCatchesItWhereItIs() {
        var arrived: Bool?
        draggable.animate(to: .high, with: spring) { arrived = $0 }
        clock.run(for: 0.1)
        let caught = draggable.offset!
        XCTAssertGreaterThan(caught, 50)
        draggable.hold()
        XCTAssertEqual(arrived, false)
        XCTAssertEqual(draggable.offset, caught)
        XCTAssertFalse(clock.isRunning)
        draggable.fling(velocity: 0, behavior: behavior)
        clock.run()
        XCTAssertTrue([0, 400, 800].contains(draggable.offset!))
    }

    func testANewAnimationCarriesOnWithTheSpeedOfTheOld() {
        draggable.animate(to: .high, with: spring)
        clock.run(for: 0.1)
        let speed = draggable.lastVelocity
        XCTAssertGreaterThan(speed, 500)
        let turned = draggable.offset!
        draggable.animate(to: .low, with: spring)
        clock.run(for: 0.02)
        XCTAssertGreaterThan(draggable.offset!, turned, "it does not turn on the spot")
        clock.run()
        XCTAssertEqual(draggable.offset, 0)
    }

    func testARefusedValueGoesBack() {
        draggable.confirmValueChange = { $0 != .middle }
        draggable.hold()
        draggable.drag(by: 250)
        XCTAssertEqual(draggable.currentValue, .low)
        draggable.fling(velocity: 500, behavior: behavior)
        clock.run()
        XCTAssertEqual(draggable.offset, 0)
        XCTAssertEqual(draggable.settledValue, .low)
    }

    func testCodeWaitsForTheFinger() {
        draggable.hold()
        draggable.drag(by: 100)
        var arrived: Bool?
        draggable.animate(to: .high, with: spring) { arrived = $0 }
        XCTAssertEqual(arrived, false)
        XCTAssertFalse(clock.isRunning)
        XCTAssertEqual(draggable.drag(by: 50), 50, "still in the hand")
    }

    /// The page has taken it away, and the finger that is still there has nothing to say about it.
    func testUnlessItInsists() {
        draggable.hold()
        draggable.drag(by: 100)
        draggable.animate(to: .high, with: spring, insisting: true)
        clock.run(for: 0.05)
        XCTAssertEqual(draggable.drag(by: -90), 0)
        draggable.fling(velocity: -3000, behavior: behavior)
        clock.run()
        XCTAssertEqual(draggable.settledValue, .high)
    }

    func testNewAnchorsMoveWhatIsAtRestAtOnce() {
        draggable.update([.low: 30, .middle: 500], target: .middle)
        XCTAssertEqual(draggable.offset, 500)
        XCTAssertEqual(draggable.settledValue, .middle)
        XCTAssertFalse(clock.isRunning)
    }

    func testNewAnchorsRedirectWhatIsMoving() {
        draggable.animate(to: .middle, with: spring)
        clock.run(for: 0.1)
        let place = draggable.offset!
        draggable.update([.low: 0, .middle: 300, .high: 800], target: .middle)
        XCTAssertEqual(draggable.offset, place, "no jump")
        clock.run()
        XCTAssertEqual(draggable.offset, 300)
    }

    func testAThrowHardEnoughDecaysToItsAnchor() {
        var behavior = behavior
        behavior.stopsAtTarget = false
        behavior.decays = true
        behavior.settle = .timed(.legacy, duration: 0.256)
        draggable.hold()
        draggable.drag(by: 10)
        draggable.fling(velocity: 4000, behavior: behavior)
        XCTAssertTrue(draggable.isAnimationRunning, "this one is caught by touching")
        clock.run(for: 0.05)
        XCTAssertEqual(draggable.offset!, ExpressiveDecay(from: 10, velocity: 4000).state(at: 0.05).position, accuracy: 1)
        clock.run()
        XCTAssertEqual(draggable.offset, 400)
    }

    func testChangesAreToldOnlyWhenThereAreAny() {
        var changes = 0
        draggable.onChange = { changes += 1 }
        draggable.animate(to: .middle, with: spring)
        clock.run()
        XCTAssertEqual(changes, 3, "on its way, nearer to the new one, and there")
    }
}

final class StillnessTests: XCTestCase {
    func testAFingerThatHasStoppedHasNoSpeed() {
        var stillness = ExpressiveStillness()
        stillness.moved(at: 10)
        XCTAssertEqual(stillness.velocity(900, at: 10), 900)
        XCTAssertEqual(stillness.velocity(900, at: 10.03), 900)
        XCTAssertEqual(stillness.velocity(900, at: 10.05), 0)
        stillness.moved(at: 10.05)
        XCTAssertEqual(stillness.velocity(-900, at: 10.06), -900)
    }
}
