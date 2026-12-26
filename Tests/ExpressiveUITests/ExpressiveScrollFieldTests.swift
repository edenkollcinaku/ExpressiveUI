import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveScrollFieldTests: XCTestCase {
    private typealias Wheel = ExpressiveScrollFieldWheel
    private let start = Date(timeIntervalSinceReferenceDate: 0)
    private func after(_ seconds: Double) -> Date { start.addingTimeInterval(seconds) }

    // MARK: - Round and round

    func testTheFirstValueFollowsTheLast() {
        let wheel = Wheel(option: 0, of: 24)
        XCTAssertEqual(wheel.option(of: 24), 0)
        XCTAssertEqual(wheel.option(of: -1), 23)
        XCTAssertEqual(wheel.option(of: -49), 23)
    }

    func testAValueIsLookedForOnThisTurnOfTheWheel() {
        let wheel = Wheel(option: 0, of: 60)
        XCTAssertEqual(wheel.page(of: 5, near: 130), 125)
        XCTAssertEqual(wheel.page(of: 5, near: -10), -55)
        XCTAssertEqual(wheel.option(of: wheel.page(of: 5, near: -10)), 5)
    }

    func testValuesOutsideTheRangeAreBroughtIntoIt() {
        XCTAssertEqual(Wheel(option: 99, of: 24).targetPage, 23)
        XCTAssertEqual(Wheel(option: -3, of: 24).targetPage, 0)
        XCTAssertEqual(Wheel(option: 0, of: 24).page(of: 99, near: 0), 23)
    }

    func testAWheelOfOneValueShowsItEverywhere() {
        let wheel = Wheel(option: 0, of: 1)
        XCTAssertEqual([-2, 0, 7].map(wheel.option), [0, 0, 0])
        XCTAssertEqual(Wheel(option: 0, of: 0).option(of: 3), 0)
    }

    // MARK: - Letting go

    func testASlowReleaseGoesToTheNearestValue() {
        XCTAssertEqual(Wheel.snapPage(from: 12.3, travel: 0.4, velocity: 0), 12)
        XCTAssertEqual(Wheel.snapPage(from: 11.7, travel: -0.4, velocity: 0), 12)
    }

    func testASlowReleasePastHalfWayGoesOn() {
        XCTAssertEqual(Wheel.snapPage(from: 12.55, travel: 0.67, velocity: 0), 13)
        XCTAssertEqual(Wheel.snapPage(from: 11.45, travel: -0.67, velocity: 0), 11)
    }

    /// The finger's travel is what counts, and it has the slop in it that the wheel has not.
    func testHalfWayIsCountedFromWhereTheFingerLanded() {
        XCTAssertEqual(Wheel.snapPage(from: 12.4, travel: 0.52, velocity: 0), 13)
    }

    /// Between one and one and a half values the wheel goes back to the one it has passed.
    func testALongSlowDragShortOfHalfWayGoesBack() {
        XCTAssertEqual(Wheel.snapPage(from: 13.2, travel: 1.32, velocity: 0), 13)
        XCTAssertEqual(Wheel.snapPage(from: 10.8, travel: -1.32, velocity: 0), 11)
    }

    func testAFlickGoesOnToTheNextValueAndNoFurther() {
        XCTAssertEqual(Wheel.snapPage(from: 12.1, travel: 0.2, velocity: 401), 13)
        XCTAssertEqual(Wheel.snapPage(from: 12.1, travel: 0.2, velocity: 9000), 13)
        XCTAssertEqual(Wheel.snapPage(from: 11.9, travel: -0.2, velocity: -401), 11)
    }

    func testAFlickBackGoesBack() {
        XCTAssertEqual(Wheel.snapPage(from: 12.6, travel: 0.8, velocity: -900), 12)
    }

    func testAWheelLetGoOnAValueStaysThere() {
        XCTAssertEqual(Wheel.snapPage(from: 12, travel: 0, velocity: 0), 12)
        XCTAssertEqual(Wheel.snapPage(from: 12.0000001, travel: 0, velocity: 500), 12)
        XCTAssertEqual(Wheel.snapPage(from: 12, travel: 0, velocity: .nan), 12)
    }

    func testTheWheelStaysAsFarBehindAFingerThatTurnsRound() {
        let down = ExpressiveTouchSlop(crossedAt: 11)
        XCTAssertEqual([11, 30, -20].map(down.distance), [3, 22, -28])
        XCTAssertEqual(ExpressiveTouchSlop(crossedAt: -11).distance(after: -30), -22)
    }

    func testATrackpadHasNoSlop() {
        XCTAssertEqual(ExpressiveTouchSlop().distance(after: 3), 3)
    }

    // MARK: - Gliding

    func testAGlideStartsWhereTheWheelIsAndStopsOnTheValue() {
        var wheel = Wheel(option: 12, of: 24)
        wheel.glide(to: 13, spring: Wheel.scrollStiffness, at: start)
        XCTAssertEqual(wheel.position(at: start), 12)
        XCTAssertFalse(wheel.hasArrived(at: after(0.05)))
        XCTAssertTrue(wheel.hasArrived(at: after(0.5)))
        XCTAssertEqual(wheel.targetPage, 13)
    }

    func testAGlideNeverGoesPastItsValueHoweverHardItIsThrown() {
        var wheel = Wheel(option: 12, of: 24)
        wheel.rest(at: 12.2)
        wheel.glide(to: 13, spring: Wheel.snapStiffness, velocity: 200, at: start)
        for frame in 0..<120 {
            XCTAssertLessThanOrEqual(wheel.position(at: after(Double(frame) / 120)), 13)
        }
    }

    func testAGlideTurnedRoundCarriesOnFirst() {
        var wheel = Wheel(option: 12, of: 24)
        wheel.rest(at: 12.5)
        wheel.glide(to: 12, spring: Wheel.snapStiffness, velocity: 5, at: start)
        XCTAssertGreaterThan(wheel.position(at: after(0.02)), 12.5)
        XCTAssertTrue(wheel.hasArrived(at: after(1)))
    }

    func testAFarValueIsJumpedToMostOfTheWay() {
        var wheel = Wheel(option: 0, of: 1000)
        wheel.glide(to: 500, spring: Wheel.scrollStiffness, at: start)
        XCTAssertEqual(wheel.position(at: start), 497)
        wheel.rest(at: 500)
        wheel.glide(to: 0, spring: Wheel.scrollStiffness, at: start)
        XCTAssertEqual(wheel.position(at: start), 3)
    }

    func testAGlideToHereIsNoGlide() {
        var wheel = Wheel(option: 12, of: 24)
        wheel.glide(to: 12, spring: Wheel.scrollStiffness, at: start)
        XCTAssertFalse(wheel.isGliding)
    }

    func testAFingerStopsAGlideWhereItIs() {
        var wheel = Wheel(option: 12, of: 24)
        wheel.glide(to: 13, spring: Wheel.snapStiffness, at: start)
        let caught = wheel.position(at: after(0.05))
        wheel.rest(at: caught)
        XCTAssertFalse(wheel.isGliding)
        XCTAssertEqual(wheel.position(at: after(1)), caught)
    }

    // MARK: - Colours

    func testDisabledColoursComeFromTheThemeUntilTheyAreGiven() {
        let theme = ExpressiveColors.baselineLight
        var colors = ExpressiveScrollFieldColors(container: .red, content: .green, selectedContent: .blue)
        XCTAssertEqual(colors.container(in: theme, isEnabled: true), .red)
        XCTAssertEqual(colors.content(in: theme, isSelected: false, isEnabled: true), .green)
        XCTAssertEqual(colors.content(in: theme, isSelected: true, isEnabled: true), .blue)
        XCTAssertEqual(
            colors.content(in: theme, isSelected: true, isEnabled: false), theme.onSurface.opacity(0.38)
        )
        colors.disabledSelectedContent = .orange
        XCTAssertEqual(colors.content(in: theme, isSelected: true, isEnabled: false), .orange)
    }

    #if os(macOS)
    // MARK: - In a window

    /// A scroll event over the middle of a window, which no public initialiser makes.
    private final class TrackpadEvent: NSEvent {
        private weak var over: NSWindow?
        private let step: (phase: NSEvent.Phase, delta: CGFloat)
        private let time = ProcessInfo.processInfo.systemUptime

        init(in window: NSWindow?, phase: NSEvent.Phase, delta: CGFloat) {
            over = window
            step = (phase, delta)
            super.init()
        }

        required init?(coder: NSCoder) { nil }

        override var type: NSEvent.EventType { .scrollWheel }
        override var window: NSWindow? { over }
        override var windowNumber: Int { over?.windowNumber ?? 0 }
        override var locationInWindow: NSPoint { NSPoint(x: 50, y: 100) }
        override var timestamp: TimeInterval { time }
        override var phase: NSEvent.Phase { step.phase }
        override var momentumPhase: NSEvent.Phase { [] }
        override var hasPreciseScrollingDeltas: Bool { true }
        override var scrollingDeltaY: CGFloat { step.delta }
        override var scrollingDeltaX: CGFloat { 0 }
        override var deltaY: CGFloat { step.delta }
        override var modifierFlags: NSEvent.ModifierFlags { [] }
    }

    /// Hosts a field in a window that is never shown.
    @MainActor private final class Bench: ObservableObject {
        @Published var hour = 12 {
            didSet { seen.append(hour) }
        }
        var seen: [Int] = []
        var editing: [Bool] = []
        /// Turns down any value above this.
        var greatest = 23
        @Published var isDisabled = false
        private var window: NSWindow?

        struct Field: View {
            @ObservedObject var bench: Bench
            var body: some View {
                ExpressiveScrollField(
                    "Hour",
                    selection: Binding(get: { bench.hour }, set: { if $0 <= bench.greatest { bench.hour = $0 } }),
                    in: 0...23,
                    onEditingChanged: { bench.editing.append($0) }
                )
                .frame(width: 100, height: 200)
                .disabled(bench.isDisabled)
            }
        }

        func open() {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 100, height: 200), styleMask: .borderless, backing: .buffered,
                defer: false
            )
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: Field(bench: self))
            window.contentView?.layoutSubtreeIfNeeded()
            self.window = window
            wait(0.2)
        }

        func wait(_ seconds: Double) { RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds)) }

        /// Two fingers on a trackpad, `travel` points in ten steps, and then still for `rest`.
        func scroll(_ travel: CGFloat, over seconds: Double, rest: Double = 0, each: (Int) -> Void = { _ in }) {
            func send(_ phase: NSEvent.Phase, _ delta: CGFloat) {
                NSApplication.shared.sendEvent(TrackpadEvent(in: window, phase: phase, delta: delta))
            }
            send(.began, 0)
            for step in 0..<10 {
                each(step)
                wait(seconds / 10)
                send(.changed, travel / 10)
            }
            if rest > 0 { wait(rest) }
            send(.ended, 0)
        }

        func close() { window?.close() }
    }

    @MainActor func testASelectionMadeWithoutAnAnimationIsThereAtOnce() {
        let bench = Bench()
        bench.open()
        bench.hour = 20
        bench.wait(0.3)
        XCTAssertEqual(bench.seen, [20])
        XCTAssertEqual(bench.editing, [])
        bench.close()
    }

    @MainActor func testATrackpadTurnsTheWheelAndLetsGoOfItOnAValue() {
        let bench = Bench()
        bench.open()
        // A value and a third, and slowly: back to the one it has passed.
        bench.scroll(-88, over: 1)
        bench.wait(1)
        XCTAssertEqual(bench.seen, [13])
        XCTAssertEqual(bench.editing, [true, false])
        bench.close()
    }

    /// Quick enough for a flick, but the fingers have stopped by the time they are lifted.
    @MainActor func testFingersThatRestBeforeTheyLiftDoNotFlick() {
        for (rest, seen) in [(0, [13]), (0.2, [])] {
            let bench = Bench()
            bench.open()
            bench.scroll(-20, over: 0.02, rest: rest)
            bench.wait(1)
            XCTAssertEqual(bench.seen, seen)
            bench.close()
        }
    }

    @MainActor func testAFieldDisabledDuringAScrollLetsGoOfTheWheel() {
        let bench = Bench()
        bench.open()
        bench.scroll(-20, over: 0.5) { if $0 == 5 { bench.isDisabled = true } }
        bench.wait(1)
        XCTAssertEqual(bench.seen, [])
        XCTAssertEqual(bench.editing, [true, false])
        bench.close()
    }

    @MainActor func testTheWheelGoesBackToWhatTheBindingKept() {
        let bench = Bench()
        bench.greatest = 12
        bench.open()
        bench.scroll(-66, over: 0.5)
        bench.wait(1.5)
        XCTAssertEqual(bench.seen, [])
        XCTAssertEqual(bench.editing, [true, false])
        bench.close()
    }

    /// The wheel passes thirteen on the way, and the caller, who asked for fourteen, never hears.
    @MainActor func testASelectionMadeInAnAnimationIsScrolledTo() {
        let bench = Bench()
        bench.open()
        withAnimation { bench.hour = 14 }
        bench.wait(1)
        XCTAssertEqual(bench.seen, [14])
        XCTAssertEqual(bench.editing, [true, false])
        bench.close()
    }
    #endif
}
