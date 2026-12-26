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

    // MARK: The state layer

    /// `StateLayer.handleInteraction`: the last of the ones still going on, whichever that is. Focus used to
    /// win over hover.
    func testTheLatestInteractionDecidesTheTint() {
        let ripple = ExpressiveRippleConfiguration()
        var interactions = ExpressiveInteractions()
        func tint(_ focus: ExpressiveFocusIndication = .opacity) -> Double {
            ripple.tint(for: interactions.latest, focus: focus)
        }
        XCTAssertEqual(tint(), 0)
        interactions.set(.focus, true)
        XCTAssertEqual(tint(), 0.1)
        interactions.set(.hover, true)
        XCTAssertEqual(tint(), 0.08)
        interactions.set(.drag, true)
        XCTAssertEqual(tint(), 0.16)
        interactions.set(.hover, false)
        interactions.set(.hover, true)
        XCTAssertEqual(tint(), 0.08)
        interactions.set(.hover, false)
        interactions.set(.drag, false)
        XCTAssertEqual(tint(), 0.1)
        XCTAssertEqual(tint(.insetRing), 0, "the ring says it already")
    }

    /// `incomingStateLayerAnimationSpecFor` and `outgoingStateLayerAnimationSpecFor`.
    func testOnlyADragFadesOutSlowly() {
        for (interaction, enter, exit) in [
            (ExpressiveInteraction.hover, 0.015, 0.015), (.focus, 0.045, 0.015), (.drag, 0.045, 0.15),
        ] {
            var interactions = ExpressiveInteractions()
            interactions.set(interaction, true)
            XCTAssertEqual(interactions.stateLayerDuration, enter)
            interactions.set(interaction, false)
            XCTAssertEqual(interactions.stateLayerDuration, exit)
        }
    }

    /// The end of a drag over something focused is the way back into the focus.
    func testGoingBackToAnEarlierInteractionIsAWayIn() {
        var interactions = ExpressiveInteractions()
        interactions.set(.focus, true)
        interactions.set(.drag, true)
        interactions.set(.drag, false)
        XCTAssertEqual(interactions.stateLayerDuration, 0.045)
    }

    // MARK: The configuration

    @MainActor
    private func dragged(_ ripple: ExpressiveRippleConfiguration?) throws -> UInt32 {
        try Shot(
            Color.white.frame(width: 40, height: 40)
                .expressiveStateLayer(.black, in: Rectangle(), isPressed: false, isDragged: true)
                .expressiveRipple(ripple)
        ).colour(x: 20, y: 20)
    }

    @MainActor
    func testAStateLayerTakesTheColourAndTheOpacityItIsGiven() throws {
        XCTAssertEqual(try dragged(ExpressiveRippleConfiguration()), 0xD6D6D6)
        XCTAssertEqual(try dragged(ExpressiveRippleConfiguration(color: Color(.sRGB, red: 1, green: 0, blue: 0))), 0xFFD6D6)
        XCTAssertEqual(try dragged(ExpressiveRippleConfiguration(dragged: 1)), 0x000000)
        XCTAssertEqual(try dragged(nil), 0xFFFFFF)
    }

    @MainActor
    func testTheFocusRingTakesItsColours() throws {
        func ring(_ ripple: ExpressiveRippleConfiguration?) throws -> Shot {
            try Shot(
                ExpressiveFocusRing(shape: Rectangle(), isVisible: true)
                    .frame(width: 40, height: 40).background(Color.white).expressiveRipple(ripple)
            )
        }
        let colors = ExpressiveColors.baseline(for: .light)
        let own = try ring(ExpressiveRippleConfiguration())
        XCTAssertEqual(own.colour(x: 1, y: 20), colors.secondary.sRGB)
        XCTAssertEqual(own.colour(x: 3, y: 20), colors.onSecondary.sRGB)

        let red = Color(.sRGB, red: 1, green: 0, blue: 0), blue = Color(.sRGB, red: 0, green: 0, blue: 1)
        let given = try ring(ExpressiveRippleConfiguration(outerRing: red, innerRing: blue))
        XCTAssertEqual(given.colour(x: 1, y: 20), 0xFF0000)
        XCTAssertEqual(given.colour(x: 3, y: 20), 0x0000FF)
        XCTAssertEqual(given.colour(x: 5, y: 20), 0xFFFFFF)
        XCTAssertEqual(try ring(nil).colour(x: 1, y: 20), 0xFFFFFF)
    }
}

#if os(macOS)
/// The ripple itself, held down in a window.
@MainActor
final class ExpressiveRippleLiveTests: XCTestCase {
    private final class Finger: ObservableObject {
        @Published var isDown = false
        @Published var ripple: ExpressiveRippleConfiguration? = ExpressiveRippleConfiguration(
            color: Color(.sRGB, red: 1, green: 0, blue: 0), pressed: 1
        )
    }

    /// Two squares, the second in a colour of its own, as a tab's is.
    private struct Squares: View {
        @ObservedObject var finger: Finger
        var body: some View {
            HStack(spacing: 0) {
                Color.white.frame(width: 40, height: 40)
                    .expressiveStateLayer(.black, in: Rectangle(), isPressed: finger.isDown)
                Color.white.frame(width: 40, height: 40)
                    .expressiveStateLayer(always: .black, in: Rectangle(), isPressed: finger.isDown, isEnabled: true)
            }
            .expressiveRipple(finger.ripple)
        }
    }

    private func colours(at places: [Int] = [20, 60], in window: NSWindow) throws -> [NSColor] {
        let view = try XCTUnwrap(window.contentView)
        let picture = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: picture)
        return try places.map { x in
            let point = (x * picture.pixelsWide / 80, picture.pixelsHigh / 2)
            return try XCTUnwrap(picture.colorAt(x: point.0, y: point.1)?.usingColorSpace(.sRGB))
        }
    }

    func testTheRippleIsRecolouredExceptWhereItsColourIsNamed() throws {
        let finger = Finger()
        let window = offscreenWindow(Squares(finger: finger), size: CGSize(width: 80, height: 40))
        defer { window.close() }
        finger.isDown = true
        settle(0.6)
        // The window is in the colours of whatever screen there is, so no more than the hue is certain.
        let held = try colours(in: window)
        XCTAssertGreaterThan(held[0].redComponent, 0.9)
        XCTAssertLessThan(held[0].greenComponent, 0.6)
        XCTAssertLessThan(held[1].redComponent, 0.4)
        XCTAssertEqual(held[1].redComponent, held[1].greenComponent, accuracy: 0.02)
    }

    /// An outlined container that has the keyboard focus.
    private struct Focused: View {
        let indication: ExpressiveFocusIndication
        let isStill: Bool
        @FocusState private var hasFocus: Bool

        var body: some View {
            Color.clear.frame(width: 80, height: 40)
                .expressiveSurface(
                    ExpressiveCornerShape(0),
                    paint: ExpressiveSurfacePaint(
                        container: [.white], content: .black, outline: [Color(.sRGB, red: 1, green: 0, blue: 0)]
                    ),
                    elevation: ExpressiveStateElevation(), isPressed: isStill ? nil : false
                )
                .focusable()
                .focused($hasFocus)
                .onAppear { hasFocus = true }
                .expressiveFocusIndication(indication)
                .expressiveRipple(
                    ExpressiveRippleConfiguration(
                        outerRing: Color(.sRGB, red: 0, green: 0, blue: 1), innerRing: Color(.sRGB, red: 0, green: 1, blue: 0)
                    )
                )
        }
    }

    /// `Surface` draws the ring around its border and not under it. The tint is under it.
    func testTheFocusRingIsOverTheOutline() throws {
        func edge(_ indication: ExpressiveFocusIndication, isStill: Bool = false) throws -> [NSColor] {
            let window = offscreenWindow(
                Focused(indication: indication, isStill: isStill), size: CGSize(width: 80, height: 40)
            )
            defer { window.close() }
            settle(0.6)
            return try colours(at: [0, 3, 40], in: window)
        }
        let ring = try edge(.insetRing)
        XCTAssertGreaterThan(ring[0].blueComponent, 0.8)
        XCTAssertLessThan(ring[0].redComponent, 0.4)
        XCTAssertGreaterThan(ring[1].greenComponent, 0.8)
        XCTAssertLessThan(ring[1].blueComponent, 0.6)
        XCTAssertGreaterThan(ring[2].redComponent, 0.98)

        let tint = try edge(.opacity)
        XCTAssertGreaterThan(tint[0].redComponent, 0.8)
        XCTAssertLessThan(tint[0].blueComponent, 0.5)
        XCTAssertLessThan(tint[2].redComponent, 0.95)

        // One that cannot be pressed has none, though what it is in has the focus.
        let still = try edge(.insetRing, isStill: true)
        XCTAssertGreaterThan(still[0].redComponent, 0.8)
        XCTAssertGreaterThan(still[1].redComponent, 0.98)
    }

    func testThereIsNoRippleWhereItIsTurnedOff() throws {
        let finger = Finger()
        finger.ripple = nil
        let window = offscreenWindow(Squares(finger: finger), size: CGSize(width: 80, height: 40))
        defer { window.close() }
        finger.isDown = true
        settle(0.6)
        for colour in try colours(in: window) { XCTAssertEqual(colour.greenComponent, 1, accuracy: 0.01) }
    }
}
#endif
