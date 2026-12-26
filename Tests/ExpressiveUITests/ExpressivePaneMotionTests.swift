import SwiftUI
import XCTest

@testable import ExpressiveUI

@MainActor
final class ExpressivePaneMotionTests: XCTestCase {
    private typealias Side = ExpressivePaneSide
    private let listDetail: [ExpressivePaneRole] = [.list, .detail, .extra]
    private var clock = ManualClock()
    private var motion = ExpressivePaneMotion(clock: ManualClock())

    override func setUp() {
        clock = ManualClock()
        motion = ExpressivePaneMotion(clock: clock)
    }

    private func context(
        _ history: [ExpressivePaneRole], columns: Int = 1, rows: Int = 1, spacing: CGFloat = 24,
        size: CGSize = CGSize(width: 1000, height: 700), reflow: [ExpressivePaneRole: ExpressivePaneRole] = [:],
        split: ExpressivePaneSplit? = nil, anchors: [ExpressivePaneSplit] = [], insets: EdgeInsets = EdgeInsets()
    ) -> ExpressivePaneMotion.Context {
        let rules = ExpressivePaneRules(
            order: listDetail, directive: ExpressivePaneDirective(columns: columns, rows: rows, columnSpacing: spacing),
            reflow: reflow
        )
        return ExpressivePaneMotion.Context(
            arrangement: ExpressivePaneArrangement(history, by: rules), rules: rules, split: split, anchors: anchors,
            size: size, insets: insets
        )
    }

    private func x(_ role: ExpressivePaneRole) -> CGFloat { motion.pane(role).frame.minX }

    // MARK: Which way

    func testWhichWayThePanesGo() {
        func transitions(
            _ old: [ExpressivePaneRole], _ new: [ExpressivePaneRole], columns: Int
        ) -> [ExpressivePaneRole: ExpressivePaneTransition] {
            let old = context(old, columns: columns).arrangement
            let new = context(new, columns: columns).arrangement
            var result: [ExpressivePaneRole: ExpressivePaneTransition] = [:]
            for (index, role) in listDetail.enumerated() where old.shows(role) != new.shows(role) {
                let before = Side(listDetail[..<index], from: old, to: new)
                let after = Side(listDetail[(index + 1)...], from: old, to: new)
                result[role] = new.shows(role)
                    ? .entering(before: before, after: after) : .leaving(before: before, after: after)
            }
            return result
        }
        XCTAssertEqual(
            transitions([.list], [.detail], columns: 1), [.list: .across(.leading), .detail: .across(.trailing)]
        )
        XCTAssertEqual(
            transitions([.detail], [.list], columns: 1), [.list: .across(.leading), .detail: .across(.trailing)]
        )
        // List and detail to detail and extra.
        XCTAssertEqual(
            transitions([.list], [.detail, .extra], columns: 2), [.list: .across(.leading), .extra: .across(.trailing)]
        )
        // List and detail to list and extra: the detail goes under the list.
        XCTAssertEqual(
            transitions([.list], [.list, .extra], columns: 2), [.detail: .across(.leading), .extra: .across(.trailing)]
        )
        // And back: the extra pane is in the way, so the detail waits for it to be off.
        XCTAssertEqual(
            transitions([.list, .extra], [.list, .detail], columns: 2),
            [.detail: .late(.trailing), .extra: .across(.trailing)]
        )
        // List and extra to detail and extra.
        XCTAssertEqual(
            transitions([.list, .extra], [.extra, .detail], columns: 2),
            [.list: .across(.leading), .detail: .late(.leading)]
        )
        // Detail and extra to list and extra: the detail goes under the extra pane.
        XCTAssertEqual(
            transitions([.detail, .extra], [.extra, .list], columns: 2),
            [.detail: .across(.trailing), .list: .across(.leading)]
        )
    }

    func testAPaneWithNoWayOutClosesWhereItIs() {
        // The extra pane reflows under the list, so the detail has one arriving on either side.
        motion.update(context([.detail], rows: 2, reflow: [.extra: .list]))
        motion.update(context([.list], rows: 2, reflow: [.extra: .list]))
        clock.run(for: 0.05)
        let detail = motion.pane(.detail)
        XCTAssertEqual(detail.frame.minX, 0, accuracy: 0.001)
        XCTAssertLessThan(detail.frame.width, 1000)
        XCTAssertEqual(detail.content, CGSize(width: 1000, height: 700))
    }

    // MARK: Moving

    func testNothingMovesUntilTheFirstFrame() {
        motion.update(context([.list]))
        XCTAssertFalse(clock.isRunning)
        XCTAssertEqual(motion.built, [.list])

        motion.update(context([.list, .detail]))
        XCTAssertTrue(clock.isRunning)
        XCTAssertEqual(motion.pane(.list).frame.minX, 0)
        XCTAssertTrue(motion.pane(.list).isVisible)
        XCTAssertFalse(motion.pane(.detail).isVisible)

        clock.run(for: 0.001)
        XCTAssertTrue(motion.pane(.detail).isVisible)
        XCTAssertEqual(x(.detail), 1000, accuracy: 0.001)
    }

    func testOneColumnChangesPlaces() {
        let insets = EdgeInsets(top: 0, leading: 40, bottom: 0, trailing: 30)
        motion.update(context([.list], insets: insets))
        motion.update(context([.list, .detail], insets: insets))
        clock.run(for: 0.001)
        XCTAssertEqual(x(.detail), 1030, accuracy: 0.001)
        clock.run(for: 0.1)
        XCTAssertLessThan(x(.list), 0)
        XCTAssertGreaterThan(x(.detail), 0)
        // The two are on one spring, a scaffold and its margins apart.
        XCTAssertEqual(x(.detail) / 1030, 1 + x(.list) / 1040, accuracy: 0.001)

        clock.run()
        XCTAssertFalse(clock.isRunning)
        XCTAssertFalse(motion.isMoving)
        XCTAssertEqual(motion.pane(.detail).frame, CGRect(x: 0, y: 0, width: 1000, height: 700))
        XCTAssertFalse(motion.pane(.list).isVisible)
        // As large as it was, so that what is in it stays where it is.
        XCTAssertEqual(motion.pane(.list).content, CGSize(width: 1000, height: 700))
    }

    /// Damping 0.8 and stiffness 380, whatever the theme says: first there after 0.21 s, and then 1.5% too far.
    func testTheSpring() {
        motion.update(context([.list]))
        motion.update(context([.list, .detail]))
        var crossed: Double?
        var furthest: CGFloat = 0
        for frame in 0..<60 {
            clock.run(for: 0, frame: 1.0 / 120)
            if crossed == nil, x(.detail) < 0 { crossed = Double(frame) / 120 }
            furthest = min(furthest, x(.detail))
        }
        XCTAssertEqual(crossed ?? 0, 0.215, accuracy: 0.012)
        XCTAssertEqual(furthest, -15, accuracy: 1)
    }

    func testAPaneThatStaysGrowsIntoItsPlace() {
        motion.update(context([.list], columns: 2))
        motion.update(context([.list, .detail, .extra], columns: 2))
        clock.run(for: 0.05)
        let detail = motion.pane(.detail)
        XCTAssertGreaterThan(detail.frame.minX, 0)
        XCTAssertLessThan(detail.frame.minX, 384)
        XCTAssertEqual(detail.content, detail.frame.size)
        clock.run()
        XCTAssertEqual(motion.pane(.detail).frame, CGRect(x: 0, y: 0, width: 616, height: 700))
    }

    func testALatePaneWaitsATenthOfTheTime() {
        motion.update(context([.extra, .list], columns: 2))
        motion.update(context([.extra, .list, .detail], columns: 2))
        clock.run(for: 0.03)
        XCTAssertEqual(x(.detail), 1000, accuracy: 0.001)
        XCTAssertGreaterThan(x(.extra), 384)
        clock.run(for: 0.05)
        XCTAssertLessThan(x(.detail), 1000)
    }

    func testTheNextMovementSetsOffAtOnce() {
        motion.update(context([.list]))
        motion.update(context([.list, .detail]))
        clock.run()
        motion.update(context([.list]))
        clock.run(for: 0.05)
        XCTAssertGreaterThan(x(.list), -999)
        XCTAssertGreaterThan(x(.detail), 1)
    }

    func testTurningBackHalfwayGoesOnFromThere() {
        motion.update(context([.list]))
        motion.update(context([.list, .detail]))
        clock.run(for: 0.08)
        let halfway = x(.detail)
        motion.update(context([.list]))
        XCTAssertEqual(x(.detail), halfway, accuracy: 0.001)
        XCTAssertTrue(motion.pane(.detail).isVisible)
        clock.run()
        XCTAssertFalse(motion.pane(.detail).isVisible)
        XCTAssertEqual(motion.pane(.list).frame.minX, 0)
    }

    func testAPaneOnItsWayOutKeepsGoing() {
        motion.update(context([.detail]))
        motion.update(context([.detail, .extra]))
        clock.run(for: 0.03)
        let before = x(.detail)
        XCTAssertLessThan(before, 0)
        // The list comes from that side, and that is nothing to a pane that is leaving already.
        motion.update(context([.list]))
        XCTAssertEqual(x(.detail), before, accuracy: 0.001)
        clock.run(for: 0.05)
        XCTAssertLessThan(x(.detail), before)
    }

    func testNothingMovesForNobody() {
        motion.update(context([.list]))
        motion.isAway = true
        motion.update(context([.detail]))
        XCTAssertFalse(motion.isMoving)
        XCTAssertTrue(motion.pane(.detail).isVisible)
        motion.isAway = false
        motion.update(context([.list]))
        XCTAssertTrue(motion.isMoving)
    }

    func testSentAwayBeforeItWasSeen() {
        motion.update(context([.list]))
        motion.update(context([.list, .detail]))
        motion.update(context([.list, .detail, .extra]))
        XCTAssertFalse(motion.pane(.detail).isVisible)
        clock.run()
        XCTAssertEqual(motion.pane(.extra).frame.minX, 0)
        XCTAssertFalse(motion.pane(.detail).isVisible)
        XCTAssertFalse(motion.pane(.list).isVisible)
    }

    func testAKeyboardOnTheWayChangesNothingButTheHeight() {
        motion.update(context([.list]))
        motion.update(context([.list, .detail]))
        clock.run(for: 0.08)
        let before = x(.detail)
        motion.update(context([.list, .detail], size: CGSize(width: 1000, height: 400)))
        XCTAssertEqual(x(.detail), before, accuracy: 0.001)
        XCTAssertEqual(motion.pane(.detail).frame.height, 400)
        XCTAssertTrue(motion.isMoving)
    }

    func testAnotherWindowClassIsThereAtOnce() {
        motion.update(context([.list, .detail]))
        motion.update(context([.list, .detail], columns: 2))
        XCTAssertFalse(motion.isMoving)
        XCTAssertEqual(motion.pane(.list).frame.width, 360)
        XCTAssertEqual(x(.detail), 384)

        // Also in the middle of a movement.
        motion.update(context([.list, .detail, .extra], columns: 2))
        clock.run(for: 0.05)
        motion.update(context([.list, .detail, .extra]))
        XCTAssertFalse(motion.isMoving)
        XCTAssertEqual(motion.pane(.extra).frame, CGRect(x: 0, y: 0, width: 1000, height: 700))
    }

    func testLessMotionIsNone() {
        var still = context([.list])
        still.isAnimated = false
        motion.update(still)
        still.arrangement = context([.list, .detail]).arrangement
        motion.update(still)
        XCTAssertFalse(motion.isMoving)
        XCTAssertTrue(motion.pane(.detail).isVisible)
        XCTAssertEqual(x(.detail), 0)
    }

    func testAReflowedPaneThatIsGoneToTakesTheWholeWindow() {
        let under: [ExpressivePaneRole: ExpressivePaneRole] = [.list: .detail]
        let size = CGSize(width: 440, height: 956)
        motion.update(context([.detail], rows: 2, size: size, reflow: under))
        XCTAssertEqual(motion.pane(.list).frame.height, 420)
        motion.update(context([.detail, .list], rows: 2, size: size, reflow: under))
        clock.run(for: 0.05)
        XCTAssertGreaterThan(motion.pane(.list).frame.height, 420)
        clock.run()
        XCTAssertEqual(motion.pane(.list).frame, CGRect(origin: .zero, size: size))
    }

    // MARK: The line

    private func drag(_ distance: CGFloat, velocity: CGFloat = 0) {
        motion.hold()
        _ = motion.drag(by: distance)
        motion.release(velocity: velocity)
    }

    func testTheLineFollowsTheFinger() {
        var rested: ExpressivePaneSplit?
        motion.onSplit = { rested = $1 }
        motion.update(context([.list], columns: 2))
        XCTAssertEqual(motion.handle, 372)
        motion.hold()
        XCTAssertEqual(motion.drag(by: 100), 100)
        XCTAssertEqual(motion.pane(.list).frame.width, 460)
        XCTAssertEqual(x(.detail), 484)
        // No further than the edge, where the detail is gone and the handle still is not.
        XCTAssertEqual(motion.drag(by: 4000), 528)
        XCTAssertFalse(motion.pane(.detail).isVisible)
        XCTAssertEqual(motion.pane(.list).frame.width, 1000)
        XCTAssertEqual(motion.handle, 988)
        motion.release(velocity: 0)
        XCTAssertEqual(rested, .fraction(1))
        XCTAssertFalse(clock.isRunning)
    }

    func testAPaneThatIsSqueezedOutKeepsItsSize() {
        motion.update(context([.list], columns: 2))
        motion.hold()
        _ = motion.drag(by: -200)
        _ = motion.drag(by: -170)
        let list = motion.pane(.list)
        XCTAssertFalse(list.isVisible)
        XCTAssertEqual(list.content.width, 160)
    }

    func testWhichAnchorItGoesTo() {
        let anchors: [ExpressivePaneSplit] = [.fraction(0.2), .fraction(0.5), .fromEnd(200)]
        for (distance, velocity, expected) in [
            (CGFloat(28), CGFloat(0), anchors[1]),  // 400, and nearest to 500
            (-100, 0, anchors[0]),
            (28, -199, anchors[1]),
            (28, -200, anchors[0]),
            (150, 200, anchors[2]),  // 522
            (150, -200, anchors[1]),
            (450, 900, anchors[2]),  // beyond the last there is only the nearest
        ] {
            var rested: ExpressivePaneSplit?
            motion.onSplit = { rested = $1 }
            motion.update(context([.list], columns: 2, anchors: anchors))
            drag(distance, velocity: velocity)
            clock.run()
            XCTAssertEqual(rested, expected, "\(distance) at \(velocity)")
            XCTAssertFalse(clock.isRunning)
            setUp()
        }
    }

    func testAFingerCatchesTheLine() {
        motion.update(context([.list], columns: 2, anchors: [.fraction(0.9)]))
        drag(0)
        clock.run(for: 0.05)
        XCTAssertTrue(motion.isSettling)
        let there = motion.handle ?? 0
        XCTAssertGreaterThan(there, 372)
        motion.hold()
        clock.run(for: 0.05)
        XCTAssertEqual(motion.handle ?? 0, there, accuracy: 0.001)
    }

    func testAWindowThatIsResizedTakesTheLineWithIt() {
        motion.update(context([.list], columns: 2, split: .fraction(0.5)))
        XCTAssertEqual(motion.handle, 500)
        motion.update(context([.list], columns: 2, size: CGSize(width: 1100, height: 700), split: .fraction(0.5)))
        XCTAssertEqual(motion.handle, 550)
        motion.hold()
        _ = motion.drag(by: 10)
        motion.update(context([.list], columns: 2, size: CGSize(width: 1000, height: 700), split: .fraction(0.5)))
        XCTAssertFalse(motion.isHeld)
        XCTAssertEqual(motion.handle, 500)
        XCTAssertEqual(motion.drag(by: 10), 0)
    }

    func testStepsForVoiceOver() {
        var rested: ExpressivePaneSplit?
        motion.onSplit = { rested = $1 }
        motion.update(context([.list], columns: 2, split: .fraction(0.5), anchors: [.fraction(0.2), .fraction(0.5), .fraction(0.8)]))
        motion.step(forwards: true)
        // What is read out is where it is going.
        XCTAssertEqual(motion.share, 0.8, accuracy: 0.001)
        motion.step(forwards: true)
        clock.run()
        XCTAssertEqual(rested, .fraction(0.8))

        setUp()
        motion.onSplit = { rested = $1 }
        motion.update(context([.list], columns: 2, split: .fraction(0.95)))
        motion.step(forwards: true)
        clock.run()
        XCTAssertEqual(rested, .fraction(1))
    }

    func testThereIsNoLineInOneColumnOrBetweenThree() {
        for columns in [1, 3] {
            motion.update(context([.list], columns: columns))
            XCTAssertNil(motion.handle)
            XCTAssertFalse(motion.settle(to: .fraction(0.5)))
            motion.hold()
            XCTAssertFalse(motion.isHeld)
        }
    }

    func testItsOwnWidthsAgain() {
        let navigator = ExpressivePaneNavigator<Int>(history: [.init(.list)], backBehavior: .latest, clock: clock)
        navigator.rules = context([.list], columns: 2).rules
        navigator.motion.update(context([.list], columns: 2, split: .fraction(0.8)))
        navigator.setSplit(.fraction(0.8))
        navigator.setSplit(nil, animated: true)
        XCTAssertNil(navigator.split)
        XCTAssertEqual(navigator.motion.handle ?? 0, 800, accuracy: 0.001)
        clock.run()
        XCTAssertEqual(navigator.motion.handle ?? 0, 372, accuracy: 0.001)
    }

    func testALineThatIsInterruptedIsWhereItWasSent() {
        motion.update(context([.list], columns: 2, split: .fraction(0.5)))
        XCTAssertTrue(motion.settle(to: .fraction(0.8)))
        // The scaffold hears of it, and that is no reason to jump there.
        motion.update(context([.list], columns: 2, split: .fraction(0.8)))
        clock.run(for: 0.05)
        XCTAssertTrue(motion.isSettling)
        XCTAssertLessThan(motion.handle ?? 0, 750)
        motion.update(context([.list], columns: 2, size: CGSize(width: 1100, height: 700), split: .fraction(0.8)))
        XCTAssertFalse(motion.isSettling)
        XCTAssertEqual(motion.handle ?? 0, 880, accuracy: 0.001)
    }

    func testMovingTheLineOfPanesThatAreStillToCome() {
        let navigator = ExpressivePaneNavigator<Int>(history: [.init(.list)], backBehavior: .latest, clock: clock)
        navigator.rules = context([.list], columns: 2).rules
        navigator.motion.update(context([.list], columns: 2))
        navigator.navigate(to: .detail)
        navigator.navigate(to: .extra)
        navigator.setSplit(.fraction(0.3), animated: true)
        XCTAssertEqual(navigator.split, .fraction(0.3))
        navigator.goBack()
        XCTAssertNil(navigator.split)
    }
}
