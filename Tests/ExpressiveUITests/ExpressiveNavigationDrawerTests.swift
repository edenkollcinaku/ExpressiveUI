import SwiftUI
import XCTest

@testable import ExpressiveUI

@MainActor
final class DrawerStateTests: XCTestCase {
    private var clock: ManualClock!

    private func drawer(
        _ initial: ExpressiveDrawerValue = .closed, width: CGFloat? = 360,
        confirm: @escaping (ExpressiveDrawerValue) -> Bool = { _ in true }
    ) -> ExpressiveDrawerState {
        clock = ManualClock()
        let state = ExpressiveDrawerState(initialValue: initial, confirmValueChange: confirm, clock: clock)
        if let width { state.update(width: width) }
        return state
    }

    private func throwing(_ state: ExpressiveDrawerState, by distance: CGFloat, velocity: CGFloat) -> ExpressiveDrawerValue {
        state.drag.hold()
        state.drag.drag(by: distance)
        state.release(velocity: velocity)
        clock.run()
        return state.currentValue
    }

    func testClosedIsItsOwnWidthAway() {
        XCTAssertEqual(drawer().offset, -360)
        XCTAssertEqual(drawer(.open).offset, 0)
        XCTAssertNil(drawer(width: nil).offset)
        XCTAssertNil(drawer(width: 0).offset, "nothing to lay out yet")
    }

    func testASlowDragHasToComeHalfWay() {
        XCTAssertEqual(throwing(drawer(), by: 179, velocity: 100), .closed)
        XCTAssertEqual(throwing(drawer(), by: 180, velocity: 100), .open)
        XCTAssertEqual(throwing(drawer(.open), by: -179, velocity: -100), .open)
        XCTAssertEqual(throwing(drawer(.open), by: -181, velocity: -100), .closed)
    }

    func testAThrowDoesNot() {
        XCTAssertEqual(throwing(drawer(), by: 20, velocity: 399), .closed)
        XCTAssertEqual(throwing(drawer(), by: 20, velocity: 400), .open)
        XCTAssertEqual(throwing(drawer(.open), by: -20, velocity: -400), .closed)
    }

    /// The other way from the way it was going: it turns round over 256ms, whatever its speed.
    func testAThrowBackTakesTheTween() {
        let state = drawer()
        state.drag.hold()
        state.drag.drag(by: 100)
        state.release(velocity: -100)
        clock.run(for: 0.25)
        XCTAssertGreaterThan(state.offset!, -360)
        clock.run(for: 0.02)
        XCTAssertEqual(state.offset, -360)
    }

    func testARefusedDragComesBack() {
        XCTAssertEqual(throwing(drawer(.open, confirm: { $0 != .closed }), by: -200, velocity: -2000), .open)
    }

    func testTheScrimAsksFirst() async {
        let state = drawer(.open, confirm: { $0 != .closed })
        state.requestClose()
        await Task.yield()
        XCTAssertFalse(clock.isRunning)
        XCTAssertTrue(state.isOpen)
    }

    func testSnapping() {
        let state = drawer()
        state.snap(to: .open)
        XCTAssertEqual(state.offset, 0)
        XCTAssertTrue(state.isOpen)
    }

    func testANewWidthMovesAClosedDrawerOutOfSightAgain() {
        let state = drawer()
        state.update(width: 300)
        XCTAssertEqual(state.offset, -300)
        XCTAssertTrue(state.isClosed)
    }

    func testOpeningBeforeThereIsALayoutIsOpenFromTheStart() async {
        let state = drawer(width: nil)
        let opened = await state.open()
        XCTAssertTrue(opened)
        state.update(width: 360)
        XCTAssertEqual(state.offset, 0)
    }

    func testOpenness() {
        let state = drawer()
        XCTAssertEqual(state.position.openness(width: 360), 0)
        state.drag.hold()
        state.drag.drag(by: 90)
        XCTAssertEqual(state.position.openness(width: 360), 0.25)
        XCTAssertEqual(state.position.openness(width: 0), 0)
        XCTAssertEqual(throwing(state, by: 200, velocity: 0), .open)
        XCTAssertEqual(state.position.openness(width: 360), 1)
    }

    /// Compose's `MutatePriority.UserInput`.
    func testAFingerHasItAndCodeDoesNot() async {
        let state = drawer(.open)
        state.drag.hold()
        state.drag.drag(by: -50)
        let closed = await state.close()
        XCTAssertFalse(closed)
        state.snap(to: .closed)
        XCTAssertEqual(state.offset, -50)
        XCTAssertFalse(clock.isRunning)
        state.release(velocity: 0)
        clock.run()
        XCTAssertEqual(state.offset, 0)
    }

    func testWhichWayIsIn() {
        XCTAssertEqual(HorizontalEdge.leading.direction(in: .leftToRight), 1)
        XCTAssertEqual(HorizontalEdge.leading.direction(in: .rightToLeft), -1)
        XCTAssertEqual(HorizontalEdge.trailing.direction(in: .leftToRight), -1)
        XCTAssertEqual(HorizontalEdge.trailing.direction(in: .rightToLeft), 1)
    }
}

final class DrawerItemColorsTests: XCTestCase {
    func testDefaults() {
        let colors = ExpressiveNavigationDrawerItemColors()
        let theme = ExpressiveColors.baselineLight
        XCTAssertEqual(colors.container(isSelected: true, theme: theme), theme.secondaryContainer)
        XCTAssertEqual(colors.container(isSelected: false, theme: theme), .clear)
        XCTAssertEqual(colors.icon(isSelected: true, theme: theme), theme.onSecondaryContainer)
        XCTAssertEqual(colors.text(isSelected: false, theme: theme), theme.onSurfaceVariant)
    }

    func testTheBadgeFollowsTheText() {
        let colors = ExpressiveNavigationDrawerItemColors(selectedText: .red, unselectedBadge: .blue)
        XCTAssertEqual(colors.badge(isSelected: true, theme: .baselineLight), .red)
        XCTAssertEqual(colors.badge(isSelected: false, theme: .baselineLight), .blue)
    }
}

final class PanelShapeTests: XCTestCase {
    private func bounds(_ edge: HorizontalEdge, extra: CGFloat) -> CGRect {
        ExpressivePanelShape(shape: ExpressiveCornerShape(.none), extra: extra, edge: edge)
            .path(in: CGRect(x: 0, y: 0, width: 360, height: 800)).boundingRect
    }

    /// A spring that goes too far leaves a gap at the edge of the screen, not at the page's side.
    func testItGrowsTowardsTheScreensEdge() {
        XCTAssertEqual(bounds(.leading, extra: 12), CGRect(x: -12, y: 0, width: 372, height: 800))
        XCTAssertEqual(bounds(.trailing, extra: 12), CGRect(x: 0, y: 0, width: 372, height: 800))
        XCTAssertEqual(bounds(.leading, extra: 0), CGRect(x: 0, y: 0, width: 360, height: 800))
    }
}

#if canImport(AppKit)
/// Where the drawer and the page are drawn, read off a window that is never shown.
@MainActor
final class DrawerPlacementTests: XCTestCase {
    private final class Frames {
        var drawer = CGRect.zero
        var page = CGRect.zero
    }

    private struct Reader: View {
        let read: (CGRect) -> Void
        var body: some View {
            GeometryReader { proxy -> Color in
                read(proxy.frame(in: .global))
                return .clear
            }
        }
    }

    private func frames(
        _ value: ExpressiveDrawerValue, _ direction: LayoutDirection,
        drawer make: (ExpressiveDrawerState, Reader, Reader) -> some View
    ) -> Frames {
        let frames = Frames()
        let root = make(
            ExpressiveDrawerState(initialValue: value), Reader { frames.page = $0 }, Reader { frames.drawer = $0 }
        )
        .environment(\.layoutDirection, direction)
        .frame(width: 400, height: 600)
        let host = NSHostingView(rootView: root)
        host.frame = CGRect(x: 0, y: 0, width: 400, height: 600)
        for _ in 0..<8 {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
        return frames
    }

    private func dismissible(_ value: ExpressiveDrawerValue, _ direction: LayoutDirection) -> Frames {
        frames(value, direction) { state, page, drawer in
            ExpressiveDismissibleNavigationDrawer(state: state) { page } drawer: { drawer.frame(width: 300) }
        }
    }

    func testTheDrawerPushesThePageAside() {
        let open = dismissible(.open, .leftToRight)
        XCTAssertEqual(open.drawer.minX, 0, accuracy: 0.5)
        XCTAssertEqual(open.page.minX, 300, accuracy: 0.5)
        XCTAssertEqual(open.page.width, 400, accuracy: 0.5)
        let closed = dismissible(.closed, .leftToRight)
        XCTAssertEqual(closed.drawer.minX, -300, accuracy: 0.5)
        XCTAssertEqual(closed.page.minX, 0, accuracy: 0.5)
    }

    func testAndTheOtherWayInRightToLeft() {
        let open = dismissible(.open, .rightToLeft)
        XCTAssertEqual(open.drawer.maxX, 400, accuracy: 0.5)
        XCTAssertEqual(open.page.maxX, 100, accuracy: 0.5)
        let closed = dismissible(.closed, .rightToLeft)
        XCTAssertEqual(closed.drawer.minX, 400, accuracy: 0.5)
        XCTAssertEqual(closed.page.maxX, 400, accuracy: 0.5)
    }

    func testEscapeClosesIt() throws {
        let state = ExpressiveDrawerState(initialValue: .open)
        let window = offscreenWindow(
            ExpressiveModalNavigationDrawer(state: state) { Color.clear } drawer: { Color.clear.frame(width: 300) },
            size: CGSize(width: 400, height: 600)
        )
        defer { window.close() }
        try window.pressEscape()
        XCTAssertTrue(state.isClosed)
    }
}
#endif
