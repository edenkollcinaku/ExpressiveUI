import SwiftUI
import XCTest
@testable import ExpressiveUI

/// Where the handles stand and where they can be moved to.
final class ExpressiveSliderValuesTests: XCTestCase {
    func testABoundValueIsShownOnTheNearestTick() {
        let values = ExpressiveSliderValues(upper: 0.43, in: 0...1, step: 0.2)
        XCTAssertEqual(values.upper, 0.4, accuracy: 1e-12)
        XCTAssertNil(values.lower)
    }

    func testABoundValueOutsideTheBoundsIsShownAtTheEnd() {
        XCTAssertEqual(ExpressiveSliderValues(upper: 7, in: 0...1, step: nil).upper, 1)
        XCTAssertEqual(ExpressiveSliderValues(lower: -3, upper: 7, in: 0...1, step: nil).lower, 0)
    }

    func testAHandleStopsAtItsNeighbour() {
        let values = ExpressiveSliderValues(lower: 0.2, upper: 0.6, in: 0...1, step: nil)
        XCTAssertEqual(values.limits(of: .lower), 0...0.6)
        XCTAssertEqual(values.limits(of: .upper), 0.2...1)
        XCTAssertEqual(values.value(of: .lower, at: 0.9), 0.6)
        XCTAssertEqual(values.value(of: .upper, at: 0.1), 0.2)
    }

    /// A range narrower than a step is drawn closed on one tick, not crossed over.
    func testARangeInsideOneStepCollapses() {
        let values = ExpressiveSliderValues(lower: 0.41, upper: 0.44, in: 0...1, step: 0.2)
        XCTAssertEqual(values.lower, values.upper)
    }

    // MARK: - Keys

    func testAnArrowMovesAHundredthOrAStep() {
        let smooth = ExpressiveSliderValues(upper: 50, in: 0...200, step: nil)
        XCTAssertEqual(smooth.value(of: .upper, after: .step(forward: true)), 52)
        XCTAssertEqual(smooth.value(of: .upper, after: .step(forward: false)), 48)
        let stepped = ExpressiveSliderValues(upper: 50, in: 0...200, step: 25)
        XCTAssertEqual(stepped.value(of: .upper, after: .step(forward: true)), 75)
    }

    /// The last interval of 0...10 by threes is only 1 long, and is still one step.
    func testAStepIntoAShortIntervalReachesTheBound() {
        let values = ExpressiveSliderValues(upper: 9, in: 0...10, step: 3)
        XCTAssertEqual(values.value(of: .upper, after: .step(forward: true)), 10)
        let end = ExpressiveSliderValues(upper: 10, in: 0...10, step: 3)
        XCTAssertEqual(end.value(of: .upper, after: .step(forward: false)), 9)
        XCTAssertEqual(end.value(of: .upper, after: .step(forward: true)), 10)
    }

    /// `(actualSteps / 10).coerceIn(1, 10)`.
    func testAPageIsATenthOfTheStepsWithinReason() {
        func page(_ step: Double?) -> Double {
            ExpressiveSliderValues(upper: 0, in: 0...1000, step: step).value(of: .upper, after: .page(forward: true))
        }
        XCTAssertEqual(page(nil), 100)
        XCTAssertEqual(page(200), 200)
        XCTAssertEqual(page(20), 100)
        XCTAssertEqual(page(1), 10)
    }

    func testHomeAndEndGoToTheBoundsOrTheNeighbour() {
        let one = ExpressiveSliderValues(upper: 0.5, in: 0...1, step: nil)
        XCTAssertEqual(one.value(of: .upper, after: .toStart), 0)
        XCTAssertEqual(one.value(of: .upper, after: .toEnd), 1)
        let two = ExpressiveSliderValues(lower: 0.2, upper: 0.6, in: 0...1, step: nil)
        XCTAssertEqual(two.value(of: .lower, after: .toEnd), 0.6)
        XCTAssertEqual(two.value(of: .upper, after: .toStart), 0.2)
    }

    func testAnArrowGoesTheWayItPoints() {
        typealias Move = ExpressiveSliderMove
        XCTAssertEqual(Move(.rightArrow, axis: .horizontal, isReversed: false), .step(forward: true))
        XCTAssertEqual(Move(.rightArrow, axis: .horizontal, isReversed: true), .step(forward: false))
        XCTAssertEqual(Move(.leftArrow, axis: .horizontal, isReversed: true), .step(forward: true))
        XCTAssertEqual(Move(.upArrow, axis: .vertical, isReversed: false), .step(forward: false))
        XCTAssertEqual(Move(.upArrow, axis: .vertical, isReversed: true), .step(forward: true))
        XCTAssertNil(Move(.upArrow, axis: .horizontal, isReversed: false))
        XCTAssertNil(Move(.rightArrow, axis: .vertical, isReversed: false))
        XCTAssertNil(Move(.space, axis: .horizontal, isReversed: false))
    }

    /// Page Up is more on a slider lying down whichever way it reads, and up on one standing up.
    func testPageKeys() {
        typealias Move = ExpressiveSliderMove
        XCTAssertEqual(Move(.pageUp, axis: .horizontal, isReversed: true), .page(forward: true))
        XCTAssertEqual(Move(.pageDown, axis: .horizontal, isReversed: false), .page(forward: false))
        XCTAssertEqual(Move(.pageUp, axis: .vertical, isReversed: false), .page(forward: false))
        XCTAssertEqual(Move(.pageUp, axis: .vertical, isReversed: true), .page(forward: true))
    }

    // MARK: - VoiceOver

    func testAnAdjustmentIsATwentiethOrAStep() {
        let smooth = ExpressiveSliderValues(upper: 0.5, in: 0...1, step: nil)
        XCTAssertEqual(smooth.value(of: .upper, adjustedForward: true), 0.55, accuracy: 1e-9)
        let stepped = ExpressiveSliderValues(upper: 0.4, in: 0...1, step: 0.2)
        XCTAssertEqual(stepped.value(of: .upper, adjustedForward: false), 0.2, accuracy: 1e-9)
    }

    /// On a range slider it is a twentieth of where that handle can go, and it stops at the other.
    func testAnAdjustmentKeepsToTheHandlesOwnLimits() {
        let values = ExpressiveSliderValues(lower: 0.5, upper: 0.5, in: 0...1, step: nil)
        XCTAssertEqual(values.value(of: .lower, adjustedForward: true), 0.5)
        XCTAssertEqual(values.value(of: .lower, adjustedForward: false), 0.475, accuracy: 1e-9)
        XCTAssertEqual(values.value(of: .upper, adjustedForward: false), 0.5)
    }

    /// `SliderRange(startValue, userEnd)`: whichever end moved, both go out from where they are shown.
    func testMovingOneEndOfARangePutsTheOtherOnItsStep() {
        var range = 0.3...0.6
        range[.upper, in: 0...1, step: 0.25] = 0.75
        XCTAssertEqual(range, 0.25...0.75)
        range[.lower, in: 0...1, step: 0.25] = 0.5
        XCTAssertEqual(range, 0.5...0.75)
        // Nothing to line up with, so the other end is as it was.
        range = 0.3...0.6
        range[.lower, in: 0...1, step: nil] = 0.1
        XCTAssertEqual(range, 0.1...0.6)
    }

    func testTheEndsOfARangeCannotBeSetPastOneAnother() {
        var range = 0.2...0.6
        range[.lower, in: 0...1, step: nil] = 0.9
        XCTAssertEqual(range, 0.6...0.6)
        range[.upper, in: 0...1, step: nil] = 0.1
        XCTAssertEqual(range, 0.6...0.6)
    }

    func testARangeOfNothingStaysPut() {
        let values = ExpressiveSliderValues(upper: 3, in: 3...3, step: 1)
        for move in [ExpressiveSliderMove.step(forward: true), .page(forward: false), .toStart, .toEnd] {
            XCTAssertEqual(values.value(of: .upper, after: move), 3)
        }
        XCTAssertEqual(values.value(of: .upper, adjustedForward: true), 3)
    }
}

/// What a touch is taken for.
final class ExpressiveSliderTouchTests: XCTestCase {
    /// A finger that landed in the middle of a slider 400pt long and as thick as given, and went this far.
    private func verdict(
        _ x: CGFloat, _ y: CGFloat, isRange: Bool = false, axis: Axis = .horizontal, thickness: CGFloat = 1000
    ) -> ExpressiveSliderSlop.Verdict {
        let size = axis == .horizontal ? CGSize(width: 400, height: thickness) : CGSize(width: thickness, height: 400)
        let start = CGPoint(x: size.width / 2, y: size.height / 2)
        return ExpressiveSliderSlop(axis: axis, isRange: isRange).verdict(
            from: start, to: CGPoint(x: start.x + x, y: start.y + y), in: size, slop: ExpressiveSliderSlop.finger
        )
    }

    func testAFingerHasToMoveAlongTheSliderToDragIt() {
        XCTAssertEqual(verdict(0, 0), .undecided)
        XCTAssertEqual(verdict(7.9, 0), .undecided)
        XCTAssertEqual(verdict(-8, 0), .drags)
        XCTAssertEqual(verdict(0, 8, axis: .vertical), .drags)
    }

    /// Going across is left for the page to take. Until it does, the slider can still have the drag.
    func testAFingerGoingAcrossASliderIsNotItsOwn() {
        XCTAssertEqual(verdict(2, 300), .undecided)
        XCTAssertEqual(verdict(300, 2, axis: .vertical), .undecided)
    }

    /// It has stopped being a tap once it is off the slider. Going on along it still makes it a drag.
    func testAFingerThatSlidesOffCanStillDrag() {
        XCTAssertEqual(verdict(3, 30, thickness: 48), .slidOff)
        XCTAssertEqual(verdict(9, 30, thickness: 48), .drags)
        XCTAssertEqual(verdict(30, 3, axis: .vertical, thickness: 48), .slidOff)
    }

    /// A range slider only watches how far the finger goes, so its edge does not matter.
    func testSlidingOffARangeSliderIsStillATap() {
        XCTAssertEqual(verdict(0, 6, isRange: true, thickness: 10), .undecided)
    }

    /// A range slider asks once, and does not take back a no.
    func testARangeSliderDecidesByWhicheverWayTheFingerWent() {
        XCTAssertEqual(verdict(5, 5, isRange: true), .undecided)
        XCTAssertEqual(verdict(7, 5, isRange: true), .drags)
        XCTAssertEqual(verdict(5, 7, isRange: true), .givesUp)
        XCTAssertEqual(verdict(6, 6, isRange: true), .givesUp)
    }

    func testAMouseHardlyHasToMove() {
        let verdict = ExpressiveSliderSlop(axis: .horizontal, isRange: false).verdict(
            from: CGPoint(x: 10, y: 10), to: CGPoint(x: 10.5, y: 10),
            in: CGSize(width: 100, height: 48), slop: ExpressiveSliderSlop.mouse
        )
        XCTAssertEqual(verdict, .drags)
    }

    // MARK: - Which handle

    func testTheNearerHandleIsTaken() {
        XCTAssertEqual(ExpressiveSliderTouch.handle(at: 60, lowerX: 50, upperX: 200), .lower)
        XCTAssertEqual(ExpressiveSliderTouch.handle(at: 190, lowerX: 50, upperX: 200), .upper)
    }

    /// On top of one another, the side of the press decides: whichever handle can move that way.
    func testAClosedRangeOpensTowardsThePress() {
        XCTAssertEqual(ExpressiveSliderTouch.handle(at: 40, lowerX: 100, upperX: 100), .lower)
        XCTAssertEqual(ExpressiveSliderTouch.handle(at: 160, lowerX: 100, upperX: 100), .upper)
    }

    /// And with a finger square on them both, the way it drags.
    func testAClosedRangeOpensTheWayItIsDragged() {
        func dragged(to end: CGFloat, lower: CGFloat = 100, upper: CGFloat = 100) -> ExpressiveSliderHandle {
            ExpressiveSliderTouch.handle(.upper, draggedFrom: 101, to: end, lowerX: lower, upperX: upper, slop: 8)
        }
        XCTAssertEqual(dragged(to: 90), .lower)
        XCTAssertEqual(dragged(to: 112), .upper)
        // Only when both are within the slop. Otherwise the handle pressed keeps the drag.
        XCTAssertEqual(dragged(to: 90, lower: 80), .upper)
    }
}

/// The value label's place.
final class ExpressiveSliderValueLabelTests: XCTestCase {
    private let window = CGSize(width: 400, height: 800)
    private let label = CGSize(width: 40, height: 25)

    private func origin(over handle: CGRect, top: CGFloat = 0) -> CGPoint {
        ExpressiveSliderValueLabel.origin(for: label, over: handle, in: window, top: top)
    }

    func testItStands4ptAboveTheMiddleOfTheHandle() {
        XCTAssertEqual(origin(over: CGRect(x: 198, y: 300, width: 4, height: 44)), CGPoint(x: 180, y: 271))
    }

    func testItStaysInsideTheWindow() {
        XCTAssertEqual(origin(over: CGRect(x: 2, y: 300, width: 4, height: 44)).x, 0)
        XCTAssertEqual(origin(over: CGRect(x: 394, y: 300, width: 4, height: 44)).x, 360)
    }

    /// A label that stays measures the window from the slider, which may be a margin in from its edge.
    func testALabelThatStaysOnlyMovesForTheWindowsEdge() {
        func x(over middle: CGFloat, in room: ClosedRange<CGFloat>?) -> CGFloat {
            ExpressiveSliderValueLabel.x(of: 60, over: CGRect(x: middle - 2, y: 0, width: 4, height: 44), in: room)
        }
        XCTAssertEqual(x(over: 2, in: -16...386), -16)
        XCTAssertEqual(x(over: 368, in: -16...386), 326)
        XCTAssertEqual(x(over: 20, in: -16...386), -10)
        XCTAssertEqual(x(over: 2, in: nil), -28)
        // On the next page, where its label is too.
        XCTAssertEqual(x(over: 2, in: -418 ... -16), -28)
        // Wider than the window itself: the beginning of it is what can be read.
        XCTAssertEqual(x(over: 2, in: -16...30), -16)
    }

    func testItGoesUnderAHandleWithNoRoomAbove() {
        XCTAssertEqual(origin(over: CGRect(x: 198, y: 20, width: 4, height: 44)).y, 68)
        XCTAssertEqual(origin(over: CGRect(x: 198, y: 80, width: 4, height: 44), top: 62).y, 128)
    }

    #if os(macOS)
    /// A label that stays is hung in a box of no size over its handle. Two lines stand in for a large
    /// text size, which a Mac does not have.
    @MainActor func testTheBubbleIsAsBigAsItsText() {
        let label = NSHostingController(rootView: ExpressiveSliderValueLabel(text: Text(verbatim: "25\n%")))
        let natural = label.sizeThatFits(in: CGSize(width: 1000, height: 1000))
        XCTAssertGreaterThan(natural.height, 25)
        XCTAssertEqual(label.sizeThatFits(in: .zero), natural)
    }

    /// `PlainTooltipMaxWidth`.
    @MainActor func testALongLabelWrapsAt200pt() {
        let text = Text(verbatim: "Twenty-three and a half degrees Celsius, in the shade of a tree")
        let size = NSHostingController(rootView: ExpressiveSliderValueLabel(text: text))
            .sizeThatFits(in: CGSize(width: 1000, height: 1000))
        XCTAssertLessThanOrEqual(size.width, 200)
        XCTAssertGreaterThan(size.width, 150)
        // Two lines of `bodySmall` and the 4pt above and below them.
        XCTAssertEqual(size.height, 40)
    }
    #endif
}

final class ExpressiveSliderPaletteTests: XCTestCase {
    private let theme = ExpressiveColors.baselineLight

    func testATickIsTheColourOfTheOtherTrack() {
        let palette = ExpressiveSliderPalette(theme: theme, isEnabled: true)
        XCTAssertEqual(palette.activeTick, palette.inactiveTrack)
        XCTAssertEqual(palette.inactiveTick, palette.activeTrack)
    }

    /// The disabled handle is opaque, so it has the surface under it.
    func testOnlyTheThemesDisabledHandleIsBacked() {
        XCTAssertNil(ExpressiveSliderPalette(theme: theme, isEnabled: true).handleBacking)
        XCTAssertEqual(ExpressiveSliderPalette(theme: theme, isEnabled: false).handleBacking, theme.surface)
        let overridden = ExpressiveSliderPalette(theme: theme, overrides: .init(disabledHandle: .gray), isEnabled: false)
        XCTAssertNil(overridden.handleBacking)
        XCTAssertEqual(overridden.handle, .gray)
    }

    /// An override for one state says nothing about the other.
    func testOverridesKeepToTheirState() {
        let colours = ExpressiveSliderColors(activeTrack: .red, disabledInactiveTrack: .blue)
        let enabled = ExpressiveSliderPalette(theme: theme, overrides: colours, isEnabled: true)
        let disabled = ExpressiveSliderPalette(theme: theme, overrides: colours, isEnabled: false)
        XCTAssertEqual(enabled.activeTrack, .red)
        XCTAssertEqual(enabled.inactiveTrack, theme.secondaryContainer)
        XCTAssertEqual(disabled.activeTrack, theme.onSurface.opacity(0.38))
        XCTAssertEqual(disabled.inactiveTrack, .blue)
    }
}
