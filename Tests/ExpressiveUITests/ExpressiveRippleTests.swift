import SwiftUI
import XCTest
@testable import ExpressiveUI

/// The ripple is Android's `RippleAnimationSession` and `RippleShader`, so what is pinned here is
/// their timing.
final class ExpressiveRippleTests: XCTestCase {
    private let start = Date(timeIntervalSinceReferenceDate: 1_000)

    private func ripple(released: TimeInterval? = nil) -> ExpressiveRipple {
        ExpressiveRipple(origin: .zero, pressed: start, released: released.map { start + $0 })
    }

    func testAHeldPressArrivesHalfwayAndStaysThere() {
        XCTAssertEqual(ripple().progress(at: start), 0)
        XCTAssertEqual(ripple().progress(at: start + 0.45), 0.5, accuracy: 0.0001)
        XCTAssertEqual(ripple().progress(at: start + 10), 0.5, accuracy: 0.0001)
        XCTAssertFalse(ripple().isFinished(at: start + 10))
    }

    /// The quickest tap still shows the whole entrance: the exit is delayed until it is over.
    func testAQuickTapWaitsForTheEntrance() {
        let tap = ripple(released: 0.05)
        XCTAssertEqual(tap.progress(at: start + 0.3), ripple().progress(at: start + 0.3), accuracy: 0.0001)
        XCTAssertFalse(tap.isFinished(at: start + 0.8))
        XCTAssertTrue(tap.isFinished(at: start + 0.45 + 0.375 + 0.001))
    }

    func testALongPressLeavesFromTheRelease() {
        let press = ripple(released: 2)
        XCTAssertEqual(press.progress(at: start + 1.99), 0.5, accuracy: 0.0001)
        XCTAssertEqual(press.progress(at: start + 2 + 0.375 / 2), 0.75, accuracy: 0.0001)
        XCTAssertTrue(press.isFinished(at: start + 2.376))
    }

    /// `fade` in the shader. Held, the wave has already begun its way out: 0.1 of 0.6.
    func testTheFadeIsTheShaders() {
        XCTAssertEqual(ExpressiveRipple.opacity(progress: 0), 0)
        XCTAssertEqual(ExpressiveRipple.opacity(progress: 0.13), 1, accuracy: 0.0001)
        XCTAssertEqual(ExpressiveRipple.opacity(progress: 0.5), 1 - 0.1 / 0.6, accuracy: 0.0001)
        XCTAssertEqual(ExpressiveRipple.opacity(progress: 1), 0, accuracy: 0.0001)
    }

    func testTheWaveTravelsFromTheFingerToTheMiddle() {
        let ripple = ExpressiveRipple(origin: CGPoint(x: 10, y: 20), pressed: start)
        let size = CGSize(width: 100, height: 40)
        XCTAssertEqual(ripple.centre(in: size, progress: 0), CGPoint(x: 10, y: 20))
        XCTAssertEqual(ripple.centre(in: size, progress: 0.25), CGPoint(x: 30, y: 20))
        XCTAssertEqual(ripple.centre(in: size, progress: 0.5), CGPoint(x: 50, y: 20))
        XCTAssertEqual(ripple.centre(in: size, progress: 1), CGPoint(x: 50, y: 20))
    }

    func testABoundedWaveReachesPastTheCorners() {
        XCTAssertEqual(ExpressiveRipple.targetRadius(in: CGSize(width: 60, height: 80), radius: nil), 60)
        XCTAssertEqual(ExpressiveRipple.targetRadius(in: CGSize(width: 60, height: 80), radius: 20), 20)
    }

    /// A press the finger did not make grows from the centre, not from the last touch.
    func testATouchPointIsSpentOnce() {
        let point = ExpressiveTouchPoint()
        point.record(CGPoint(x: 3, y: 4))
        XCTAssertEqual(point.takePoint(), CGPoint(x: 3, y: 4))
        XCTAssertNil(point.takePoint())
    }
}
