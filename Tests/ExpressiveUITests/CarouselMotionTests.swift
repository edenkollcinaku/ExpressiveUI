import XCTest
@testable import ExpressiveUI

final class CarouselMotionTests: XCTestCase {
    // MARK: Decay

    /// `FlingCalculator` for a phone at 1000dp per second.
    func testAFlingGoesAsFarAndAsLongAsAndroidsScroller() {
        let decay = CarouselDecay(velocity: 1000)
        XCTAssertEqual(decay.distance, 194.31, accuracy: 0.01)
        XCTAssertEqual(decay.duration, 0.5552, accuracy: 0.0001)
        XCTAssertEqual(CarouselDecay(velocity: -1000).distance, -decay.distance)
    }

    /// The positions of a flick on an uncontained carousel, read off a recording of the phone.
    func testAFlingFollowsThePhone() {
        let recording: [(time: TimeInterval, offset: CGFloat)] = [
            (0.677, 75), (0.692, 83), (0.708, 90), (0.725, 96.5), (0.742, 101.5), (0.758, 106.5),
            (0.776, 110.5), (0.794, 114), (0.812, 117), (0.831, 120), (0.849, 122), (0.860, 124),
            (0.877, 125.5), (0.892, 127), (0.909, 128), (0.929, 129), (0.943, 130), (0.958, 130.5),
            (0.975, 131), (1.010, 131.5),
        ]
        let motion = CarouselMotion(
            curve: .decay(CarouselDecay(velocity: 675), distance: CarouselDecay(velocity: 675).distance),
            start: 0.608,
            origin: 33.5,
            velocity: 675
        )
        for (time, offset) in recording {
            XCTAssertEqual(motion.sample(at: time).offset, offset, accuracy: 1, "at \(time)")
        }
    }

    func testAFlingSlowsDownAllTheWay() {
        let decay = CarouselDecay(velocity: 2000)
        XCTAssertEqual(decay.velocity(at: 0), 2000, accuracy: 60)
        var velocity = CGFloat.infinity
        for step in 0...50 {
            let next = decay.velocity(at: decay.duration * Double(step) / 50)
            XCTAssertLessThanOrEqual(next, velocity + 0.01)
            velocity = next
        }
        XCTAssertEqual(velocity, 0)
        XCTAssertEqual(decay.travelled(at: 10), decay.distance)
    }

    func testAFlingAtNoSpeedGoesNowhere() {
        for velocity in [CGFloat.zero, .nan, .infinity] {
            XCTAssertEqual(CarouselDecay(velocity: velocity).distance, 0)
            XCTAssertEqual(CarouselDecay(velocity: velocity).travelled(at: 1), 0)
        }
    }

    func testAFlingStopsAtTheDistanceItIsGiven() {
        let motion = CarouselMotion(
            curve: .decay(CarouselDecay(velocity: 4000), distance: 100),
            start: 0,
            origin: 50,
            velocity: 4000
        )
        XCTAssertFalse(motion.sample(at: 0.01).isFinished)
        let end = motion.sample(at: 0.1)
        XCTAssertTrue(end.isFinished)
        XCTAssertEqual(end.offset, 150)
        XCTAssertGreaterThan(end.velocity, 1000, "there is speed left to hand over to the spring")
    }

    // MARK: Spring

    /// Each of the three solutions has to satisfy the equation it solves:
    /// `x'' = -stiffness * x - 2 * damping * √stiffness * x'`.
    func testTheSpringObeysItsOwnEquation() {
        for damping in [0.6, 1, 1.5] {
            let spring = ExpressiveSpring(dampingRatio: damping, stiffness: 400)
            let start = spring.displacement(from: -80, velocity: 900, at: 0)
            XCTAssertEqual(start.value, -80, accuracy: 1e-9)
            XCTAssertEqual(start.velocity, 900, accuracy: 1e-9)

            let step = 1e-5
            for time in [0.02, 0.1, 0.25] {
                let before = spring.displacement(from: -80, velocity: 900, at: time - step)
                let now = spring.displacement(from: -80, velocity: 900, at: time)
                let after = spring.displacement(from: -80, velocity: 900, at: time + step)
                XCTAssertEqual((after.value - before.value) / (2 * step), now.velocity, accuracy: 0.01)
                let acceleration = (after.velocity - before.velocity) / (2 * step)
                XCTAssertEqual(acceleration, -400 * now.value - 2 * damping * 20 * now.velocity, accuracy: 1)
            }
        }
    }

    /// However hard it is thrown at the item, it stops on it.
    func testLandingDoesNotOvershoot() {
        let motion = CarouselMotion(
            curve: .spring(ExpressiveCarouselFling.singleAdvance.snapSpring, target: 196, stopsAtTarget: true),
            start: 0,
            origin: 100,
            velocity: 8000
        )
        var last: CGFloat = 100
        for frame in 1...60 {
            let sample = motion.sample(at: Double(frame) / 120)
            XCTAssertLessThanOrEqual(sample.offset, 196)
            XCTAssertGreaterThanOrEqual(sample.offset, last)
            last = sample.offset
        }
        XCTAssertEqual(last, 196)
    }

    func testABouncySpringFromCodeMayOvershoot() {
        let motion = CarouselMotion(
            curve: .spring(ExpressiveSpring(dampingRatio: 0.5, stiffness: 400), target: 100, stopsAtTarget: false),
            start: 0,
            origin: 0,
            velocity: 0
        )
        XCTAssertTrue((1...60).contains { motion.sample(at: Double($0) / 60).offset > 105 })
        XCTAssertEqual(motion.sample(at: 5).offset, 100)
        XCTAssertTrue(motion.sample(at: 5).isFinished)
    }

    // MARK: Stretch

    /// The phone, pulled 272dp past the start of a 402dp row: an edge at 205 went to 212, one at 397 to
    /// about 408.
    func testAPullStretchesTheRowAsMuchAsAndroidDoes() {
        XCTAssertEqual(CarouselStretch.scale(pull: 272, width: 402), 1.0268, accuracy: 0.0001)
        XCTAssertEqual(CarouselStretch.scale(pull: -272, width: 402), 1.0268, accuracy: 0.0001)
        XCTAssertEqual(CarouselStretch.scale(pull: 402, width: 402), 1.032, accuracy: 0.0001)
        XCTAssertEqual(CarouselStretch.scale(pull: 0, width: 402), 1)
        XCTAssertEqual(CarouselStretch.scale(pull: 10, width: 0), 1)
    }

    // MARK: Velocity

    func testVelocityComesFromTheLastTenthOfASecond() {
        var tracker = CarouselVelocityTracker()
        for frame in 0..<30 { tracker.add(frame < 20 ? 100 : 10, at: Double(frame) / 100) }
        XCTAssertEqual(tracker.velocity(at: 0.29), 1000, accuracy: 1)
    }

    func testFingersThatRestedAreNotFlinging() {
        var tracker = CarouselVelocityTracker()
        XCTAssertEqual(tracker.velocity(at: 0), 0)
        tracker.add(10, at: 0)
        XCTAssertEqual(tracker.velocity(at: 0), 0, "one sample has no speed")
        tracker.add(10, at: 0.01)
        XCTAssertGreaterThan(tracker.velocity(at: 0.02), 0)
        XCTAssertEqual(tracker.velocity(at: 0.06), 0)
    }
}
