import SwiftUI
import XCTest
@testable import ExpressiveUI

/// The dial's geometry and its hand, against `AnalogTimePickerState` and `CircularLayout`.
final class ExpressiveTimePickerDialTests: XCTestCase {
    private typealias Dial = TimePickerDial
    private let dial = Dial()

    private func degrees(_ value: Double) -> Double { value * .pi / 180 }

    // MARK: Where the numbers are

    func testTwelveIsAtTheTopAndThreeToTheRight() {
        let twelve = dial.point(at: Dial.angle(of: 12, .hour), on: .outer)
        XCTAssertEqual(twelve.x, 128, accuracy: 0.001)
        XCTAssertEqual(twelve.y, 128 - 101, accuracy: 0.001)

        let fifteen = dial.point(at: Dial.angle(of: 15, .hour), on: .inner)
        XCTAssertEqual(fifteen.x, 128 + 69, accuracy: 0.001)
        XCTAssertEqual(fifteen.y, 128, accuracy: 0.001)

        let half = dial.point(at: Dial.angle(of: 30, .minute), on: .outer)
        XCTAssertEqual(half.y, 128 + 101, accuracy: 0.001)
    }

    func testAShorterDialKeepsItsProportions() {
        let small = Dial(diameter: 200)
        XCTAssertEqual(small.point(at: 0, on: .outer).x, 100 + 200 * 101 / 256, accuracy: 0.001)
        // The line between the rings moves in with them: 74 of 128 from the middle.
        XCTAssertEqual(small.ring(at: CGPoint(x: 100 + 57, y: 100)), .inner)
        XCTAssertEqual(small.ring(at: CGPoint(x: 100 + 58, y: 100)), .outer)
        XCTAssertEqual(dial.ring(at: CGPoint(x: 128 + 73.9, y: 128)), .inner)
        XCTAssertEqual(dial.ring(at: CGPoint(x: 128 + 74, y: 128)), .outer)
    }

    func testTheNumbersOnEachFace() {
        XCTAssertEqual(Dial.numbers(.hour, is24Hour: false).map(\.value), [12, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11])
        XCTAssertEqual(Dial.numbers(.hour, is24Hour: true).map(\.value), Array(0...23))
        XCTAssertEqual(Dial.numbers(.minute, is24Hour: true).map(\.value), Array(stride(from: 0, to: 60, by: 5)))
        XCTAssertEqual(Set(Dial.numbers(.hour, is24Hour: true).map(\.id)).count, 24)
        // Each is where the hand goes for it.
        for number in Dial.numbers(.hour, is24Hour: true) {
            XCTAssertEqual(number.angle, Dial.angle(of: number.value, .hour), accuracy: 1e-9)
            XCTAssertEqual(number.ring, number.value < 12 ? .outer : .inner)
        }
    }

    // MARK: From an angle to a time and back

    func testEveryValueComesBackFromItsAngle() {
        for hour in 0..<12 { XCTAssertEqual(Dial.value(at: Dial.angle(of: hour, .hour), .hour), hour) }
        for minute in 0..<60 { XCTAssertEqual(Dial.value(at: Dial.angle(of: minute, .minute), .minute), minute) }
        // `atan2` says -180 to 180, and so has nine to twelve o'clock either side of the seam.
        XCTAssertEqual(Dial.value(at: degrees(180), .hour), 9)
        XCTAssertEqual(Dial.value(at: degrees(-180), .hour), 9)
        XCTAssertEqual(Dial.value(at: degrees(-179), .minute), 45)
    }

    func testAnAngleBetweenTwoValuesIsTheNearer() {
        XCTAssertEqual(Dial.value(at: Dial.angle(of: 3, .hour) + degrees(14.9), .hour), 3)
        XCTAssertEqual(Dial.value(at: Dial.angle(of: 3, .hour) + degrees(15.1), .hour), 4)
        XCTAssertEqual(Dial.value(at: Dial.angle(of: 0, .hour) - degrees(14.9), .hour), 0)
        XCTAssertEqual(Dial.value(at: Dial.angle(of: 0, .hour) - degrees(15.1), .hour), 11)
        XCTAssertEqual(Dial.value(at: Dial.angle(of: 59, .minute) + degrees(3.1), .minute), 0)
        XCTAssertEqual(Dial.value(at: .nan, .minute), 0)
        XCTAssertEqual(Dial.value(at: .infinity, .hour), 0)
    }

    func testATapGoesToANumberAndADragToAnyMinute() {
        let point = dial.point(at: Dial.angle(of: 17, .minute), on: .outer)
        let angle = dial.angle(of: point)
        XCTAssertEqual(Dial.value(at: angle, .minute), 17)
        XCTAssertEqual(Dial.value(at: Dial.tapAngle(angle, .minute), .minute), 15)
        let other = dial.angle(of: dial.point(at: Dial.angle(of: 18, .minute), on: .outer))
        XCTAssertEqual(Dial.value(at: Dial.tapAngle(other, .minute), .minute), 20)
    }

    func testTheRingDecidesOnlyWhereThereAreTwo() {
        XCTAssertEqual(Dial.hour(3, ring: .inner, is24Hour: true, isPM: false), 15)
        XCTAssertEqual(Dial.hour(3, ring: .outer, is24Hour: true, isPM: true), 3)
        XCTAssertEqual(Dial.hour(3, ring: .inner, is24Hour: false, isPM: false), 3)
        XCTAssertEqual(Dial.hour(3, ring: .outer, is24Hour: false, isPM: true), 15)
        XCTAssertEqual(Dial.hour(0, ring: .outer, is24Hour: false, isPM: true), 12)
    }

    func testTheNumberThatIsSelected() {
        func minute(_ minute: Int) -> Int { Dial.selected(.minute, hour: 0, minute: minute, is24Hour: false) }
        XCTAssertEqual([0, 2, 3, 32, 33, 57, 58, 59].map(minute), [0, 0, 5, 30, 35, 55, 0, 0])
        XCTAssertEqual(Dial.selected(.hour, hour: 0, minute: 0, is24Hour: false), 12)
        XCTAssertEqual(Dial.selected(.hour, hour: 12, minute: 0, is24Hour: false), 12)
        XCTAssertEqual(Dial.selected(.hour, hour: 23, minute: 0, is24Hour: false), 11)
        XCTAssertEqual(Dial.selected(.hour, hour: 0, minute: 0, is24Hour: true), 0)
    }

    // MARK: The hand

    private let spring = ExpressiveMotionScheme.expressive.defaultSpatialSpring
    private let start = Date(timeIntervalSinceReferenceDate: 1000)

    func testTheHandTakesTheShorterWayRound() {
        var hand = TimePickerHand(at: Dial.angle(of: 11, .hour))
        hand.turn(to: Dial.angle(of: 1, .hour), at: start, spring: spring)
        // On over the top and not back round the bottom.
        XCTAssertEqual(hand.target - Dial.angle(of: 11, .hour), degrees(60), accuracy: 1e-9)
        XCTAssertTrue(hand.isHeaded(for: Dial.angle(of: 1, .hour)))

        hand.move(to: Dial.angle(of: 1, .hour))
        hand.turn(to: Dial.angle(of: 11, .hour), at: start, spring: spring)
        XCTAssertEqual(hand.target - Dial.angle(of: 1, .hour), degrees(-60), accuracy: 1e-9)
    }

    func testHalfATurnGoesBackwards() {
        var hand = TimePickerHand(at: Dial.angle(of: 0, .hour))
        hand.turn(to: Dial.angle(of: 6, .hour), at: start, spring: spring)
        XCTAssertEqual(hand.target, Dial.angle(of: 0, .hour) - .pi, accuracy: 1e-9)
    }

    func testItSwingsPastAndStopsThere() {
        var hand = TimePickerHand(at: 0)
        hand.turn(to: .pi / 2, at: start, spring: spring)
        XCTAssertEqual(hand.angle(at: start), 0, accuracy: 1e-9)
        XCTAssertEqual(hand.angle(at: start.addingTimeInterval(-1)), 0, accuracy: 1e-9)

        let path = stride(from: 0, through: hand.duration, by: 0.005).map { hand.angle(at: start.addingTimeInterval($0)) }
        XCTAssertGreaterThan(path.max() ?? 0, .pi / 2 + 0.01)
        XCTAssertLessThan(path.max() ?? 0, .pi / 2 * 1.03)
        XCTAssertEqual(hand.angle(at: start.addingTimeInterval(hand.duration + 0.001)), .pi / 2)
        XCTAssertTrue(hand.isTurning(at: start.addingTimeInterval(hand.duration - 0.001)))
        XCTAssertFalse(hand.isTurning(at: start.addingTimeInterval(hand.duration + 0.001)))
    }

    /// The numbers are what `estimateAnimationDurationMillis` comes to for a displacement in hundredths
    /// of a radian. The minutes appear a tenth of a second after.
    func testHowLongAQuarterTurnTakes() {
        XCTAssertEqual(TimePickerHand.duration(of: spring, over: .pi / 2), 0.357, accuracy: 0.001)
        XCTAssertEqual(TimePickerHand.duration(of: spring, over: -.pi / 2), 0.357, accuracy: 0.001)
        XCTAssertEqual(TimePickerHand.duration(of: spring, over: 0), 0)
        XCTAssertEqual(TimePickerHand.duration(of: spring, over: .nan), 0)
        XCTAssertEqual(TimePickerHand.duration(of: ExpressiveSpring(dampingRatio: 1, stiffness: 0), over: 1), 0)
        XCTAssertLessThan(
            TimePickerHand.duration(of: ExpressiveMotionScheme.standard.defaultSpatialSpring, over: .pi / 2), 0.3
        )
        // One that does not swing is done when it is that near.
        let critical = ExpressiveSpring(dampingRatio: 1, stiffness: 400)
        let time = TimePickerHand.duration(of: critical, over: 1)
        XCTAssertEqual(critical.displacement(from: 1, velocity: 0, at: time).value, 0.01, accuracy: 0.001)
    }

    func testANewTurnSetsOffFromWhereTheHandIs() {
        var hand = TimePickerHand(at: 0)
        hand.turn(to: .pi / 2, at: start, spring: spring, isProtected: true)
        let halfway = start.addingTimeInterval(0.05)
        let angle = hand.angle(at: halfway)
        XCTAssertTrue(hand.isBusy(at: halfway))

        hand.turn(to: 0, at: halfway, spring: spring)
        XCTAssertEqual(hand.angle(at: halfway), angle, accuracy: 1e-9)
        // Without the speed it had, which would have carried it on a little.
        XCTAssertLessThan(hand.angle(at: halfway.addingTimeInterval(0.005)), angle)
        XCTAssertFalse(hand.isBusy(at: halfway))
    }

    func testAnyNumberOfTurnsIsTheSamePlace() {
        XCTAssertEqual(TimePickerHand.shortest(7 * .pi), .pi, accuracy: 1e-9)
        XCTAssertEqual(TimePickerHand.shortest(-.pi), .pi, accuracy: 1e-9)
        XCTAssertEqual(TimePickerHand.shortest(degrees(190)), degrees(-170), accuracy: 1e-9)
        XCTAssertEqual(TimePickerHand.shortest(.nan), 0)
    }

    // MARK: A finger

    func testADragBeginsAfterEightPointsAndTrailsByThem() throws {
        let start = CGPoint(x: 100, y: 100)
        XCTAssertNil(TimePickerDialDrag(from: start, to: start, slop: 8))
        XCTAssertNil(TimePickerDialDrag(from: start, to: start, slop: 0))
        XCTAssertNil(TimePickerDialDrag(from: start, to: CGPoint(x: 105, y: 105), slop: 8))
        let drag = try XCTUnwrap(TimePickerDialDrag(from: start, to: CGPoint(x: 106, y: 108), slop: 8))
        let point = drag.point(for: CGPoint(x: 106, y: 108))
        XCTAssertEqual(point.x, 106 - 4.8, accuracy: 0.001)
        XCTAssertEqual(point.y, 108 - 6.4, accuracy: 0.001)
    }
}

/// The time following a finger and the hand following the time.
@MainActor
final class ExpressiveTimePickerClockTests: XCTestCase {
    private let dial = TimePickerDial()
    private let start = Date(timeIntervalSinceReferenceDate: 1000)

    private func clock(
        _ hour: Int, _ minute: Int, is24Hour: Bool = false, selection: ExpressiveTimePickerSelection = .hour
    ) -> TimePickerClockModel {
        TimePickerClockModel(
            state: ExpressiveTimePickerState(hour: hour, minute: minute, is24Hour: is24Hour, selection: selection)
        )
    }

    private func point(_ value: Int, _ field: ExpressiveTimePickerSelection, _ ring: TimePickerDial.Ring = .outer) -> CGPoint {
        dial.point(at: TimePickerDial.angle(of: value, field), on: ring)
    }

    private func wait(_ seconds: TimeInterval) async { try? await Task.sleep(nanoseconds: UInt64(seconds * 1e9)) }

    private func wait(for condition: () -> Bool) async {
        for _ in 0..<500 where !condition() { await wait(0.01) }
    }

    func testATapSetsTheHourAtOnceAndGoesOnToTheMinute() async {
        let clock = clock(10, 30)
        clock.tap(at: point(2, .hour), on: dial)
        XCTAssertEqual(clock.state.hour, 2)
        XCTAssertEqual(clock.state.minute, 30)
        XCTAssertTrue(clock.isTurning)
        XCTAssertEqual(clock.state.selection, .hour)
        await wait { clock.state.selection == .minute }
        XCTAssertEqual(clock.state.selection, .minute)
        XCTAssertFalse(clock.isTurning)
    }

    func testAfternoonStaysAfternoon() {
        let clock = clock(22, 30)
        clock.tap(at: point(12, .hour), on: dial)
        XCTAssertEqual(clock.state.hour, 12)
        clock.tap(at: point(2, .hour, .inner), on: dial)
        XCTAssertEqual(clock.state.hour, 14)
    }

    func testTheRingsOfTheTwentyFourHours() {
        let clock = clock(10, 30, is24Hour: true)
        XCTAssertEqual(clock.ring, .outer)
        clock.tap(at: point(3, .hour, .inner), on: dial)
        XCTAssertEqual(clock.state.hour, 15)
        XCTAssertEqual(clock.ring, .inner)
        clock.tap(at: point(0, .hour), on: dial)
        XCTAssertEqual(clock.state.hour, 0)
        clock.tap(at: point(0, .hour, .inner), on: dial)
        XCTAssertEqual(clock.state.hour, 12)
        // The minutes only have the one.
        clock.state.selection = .minute
        XCTAssertEqual(clock.ring, .outer)
    }

    func testTheHandIsUnderTheFingerAndTheHourIsTheNearest() {
        let clock = clock(10, 30)
        let between = TimePickerDial.angle(of: 4, .hour) + 0.2
        clock.drag(to: dial.point(at: between, on: .outer), on: dial, date: start)
        XCTAssertEqual(clock.state.hour, 4)
        XCTAssertEqual(clock.hand.angle(at: start), between, accuracy: 1e-9)

        clock.endDrag(date: start)
        XCTAssertEqual(clock.state.selection, .minute)
        clock.selectionChanged(date: start)
        XCTAssertTrue(clock.hand.isHeaded(for: TimePickerDial.angle(of: 30, .minute)))
        // Not to be caught on its way there.
        clock.drag(to: point(5, .minute), on: dial, date: start.addingTimeInterval(0.01))
        clock.tap(at: point(5, .minute), on: dial, date: start.addingTimeInterval(0.01))
        XCTAssertEqual(clock.state.minute, 30)
        clock.tap(at: point(5, .minute), on: dial, date: start.addingTimeInterval(2))
        XCTAssertEqual(clock.state.minute, 5)
    }

    func testAMinuteThatIsDraggedToSettlesOnItself() {
        let clock = clock(10, 30, selection: .minute)
        clock.drag(to: dial.point(at: TimePickerDial.angle(of: 47, .minute) + 0.04, on: .outer), on: dial, date: start)
        XCTAssertEqual(clock.state.minute, 47)
        clock.endDrag(date: start)
        XCTAssertEqual(clock.state.selection, .minute)
        XCTAssertTrue(clock.hand.isHeaded(for: TimePickerDial.angle(of: 47, .minute)))
        XCTAssertTrue(clock.isTurning)
    }

    func testADragThatIsTakenAwayKeepsItsHour() {
        let clock = clock(10, 30)
        clock.drag(to: point(7, .hour), on: dial, date: start)
        clock.endDrag(switches: false, date: start)
        XCTAssertEqual(clock.state.hour, 7)
        XCTAssertEqual(clock.state.selection, .hour)
        // An end with no beginning is nothing.
        clock.endDrag(date: start)
        XCTAssertEqual(clock.state.selection, .hour)
    }

    func testVoiceOverIsNotTakenOnToTheMinute() async {
        let clock = clock(10, 30)
        clock.switchesToMinute = false
        clock.choose(TimePickerDial.numbers(.hour, is24Hour: false)[5], switches: true)
        XCTAssertEqual(clock.state.hour, 5)
        XCTAssertFalse(clock.isTurning)
        XCTAssertEqual(clock.hand.target, TimePickerDial.angle(of: 5, .hour), accuracy: 1e-9)
        await wait(0.25)
        XCTAssertEqual(clock.state.selection, .hour)
    }

    func testAnotherTapCallsOffTheFirst() async {
        let clock = clock(10, 30)
        clock.tap(at: point(1, .hour), on: dial)
        clock.tap(at: point(6, .hour), on: dial)
        XCTAssertEqual(clock.state.hour, 6)
        clock.drag(to: point(8, .hour), on: dial)
        await wait(0.7)
        XCTAssertEqual(clock.state.selection, .hour, "a finger that is still down has not chosen an hour")
    }

    func testWithoutMotionTheHandIsThereAtOnce() {
        let clock = clock(10, 30)
        clock.spring = nil
        clock.tap(at: point(4, .hour), on: dial)
        XCTAssertEqual(clock.hand.angle(at: Date()), TimePickerDial.angle(of: 4, .hour), accuracy: 1e-9)
        XCTAssertFalse(clock.isTurning)
    }

    /// Compose leaves its hand where it was.
    func testTheHandFollowsATimeThatWasChangedElsewhere() {
        let clock = clock(10, 30)
        clock.state.hour = 4
        clock.timeChanged()
        XCTAssertEqual(clock.hand.target, TimePickerDial.angle(of: 4, .hour), accuracy: 1e-9)
        clock.state.minute = 10
        clock.timeChanged()
        XCTAssertEqual(clock.hand.target, TimePickerDial.angle(of: 4, .hour), accuracy: 1e-9)
        clock.state.setPM(true)
        clock.timeChanged()
        XCTAssertEqual(clock.hand.target, TimePickerDial.angle(of: 4, .hour), accuracy: 1e-9)
    }

    func testSixOClockIsHalfPast() {
        let clock = clock(6, 30)
        clock.state.selection = .minute
        clock.selectionChanged()
        XCTAssertFalse(clock.isTurning, "the hand is there already")
    }
}
