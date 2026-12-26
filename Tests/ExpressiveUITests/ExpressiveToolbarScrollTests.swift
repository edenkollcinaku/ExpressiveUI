import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveToolbarScrollTests: XCTestCase {
    // MARK: - Leaving the screen

    private func behavior(distance: CGFloat = 100) -> ExpressiveToolbarScrollBehavior {
        let behavior = ExpressiveToolbarScrollBehavior()
        behavior.measure(distance)
        return behavior
    }

    func testTheToolbarGoesPointForPointWithTheContent() {
        let behavior = behavior()
        XCTAssertEqual(behavior.postScroll(consumed: -30, available: 0), 0, "it takes nothing from the content")
        XCTAssertEqual(behavior.state.offset, -30)
        _ = behavior.postScroll(consumed: 10, available: 0)
        XCTAssertEqual(behavior.state.offset, -20)
    }

    func testItGoesNoFurtherThanOutOfSight() {
        let behavior = behavior()
        _ = behavior.postScroll(consumed: -500, available: 0)
        XCTAssertEqual(behavior.state.offset, -100)
        XCTAssertTrue(behavior.isHidden)
        _ = behavior.postScroll(consumed: 1, available: 0)
        XCTAssertFalse(behavior.isHidden, "back with the first point the content turns round")
        _ = behavior.postScroll(consumed: 500, available: 0)
        XCTAssertEqual(behavior.state.offset, 0)
    }

    func testAViewCanGoAlongWithTheToolbar() {
        let state = ExpressiveToolbarScrollBehavior().state
        XCTAssertEqual(state.collapsedFraction, 0, "nobody has said yet how far it is")

        let behavior = behavior()
        var changes = (screen: 0, state: 0)
        let watching = [
            behavior.objectWillChange.sink { changes.screen += 1 },
            behavior.state.objectWillChange.sink { changes.state += 1 },
        ]
        defer { watching.forEach { $0.cancel() } }
        _ = behavior.postScroll(consumed: -30, available: 0)
        XCTAssertEqual(behavior.state.collapsedFraction, 0.3, accuracy: 0.001)
        XCTAssertEqual(changes.state, 1)
        XCTAssertEqual(changes.screen, 0, "the screen is not drawn again for every frame")
        _ = behavior.postScroll(consumed: -300, available: 0)
        XCTAssertEqual(behavior.state.collapsedFraction, 1)
        XCTAssertEqual(changes.screen, 1)
    }

    /// The content moves before the toolbar has been laid out, or without one.
    func testNothingMovesBeforeTheDistanceIsKnown() {
        let behavior = ExpressiveToolbarScrollBehavior()
        _ = behavior.postScroll(consumed: -40, available: 0)
        XCTAssertEqual(behavior.state.offset, 0)
        XCTAssertFalse(behavior.isHidden)
    }

    func testAHiddenToolbarStaysHiddenWhenThePhoneIsTurned() {
        let behavior = behavior()
        _ = behavior.postScroll(consumed: -100, available: 0)
        behavior.measure(140)
        XCTAssertEqual(behavior.state.offset, -140)
        XCTAssertTrue(behavior.isHidden)

        _ = behavior.postScroll(consumed: 60, available: 0)
        behavior.measure(50)
        XCTAssertEqual(behavior.state.offset, -50, "never further than there is to go")
    }

    func testSwitchedOffItOnlyMovesByHand() {
        let behavior = behavior()
        behavior.isEnabled = false
        _ = behavior.postScroll(consumed: -40, available: 0)
        XCTAssertEqual(behavior.state.offset, 0)
        behavior.dragBegan()
        behavior.drag(-40)
        XCTAssertEqual(behavior.state.offset, -40)
    }

    func testCodeCanTakeItAwayAndBringItBack() {
        let behavior = behavior()
        behavior.hide()
        XCTAssertTrue(behavior.isHidden)
        behavior.show()
        XCTAssertFalse(behavior.isHidden)
        XCTAssertEqual(behavior.state.offset, 0)
    }

    func testLetGoHalfWayItGoesToTheNearerEnd() {
        for (start, end) in [(CGFloat(-30), CGFloat(0)), (-70, -100)] {
            let behavior = behavior()
            _ = behavior.postScroll(consumed: start, available: 0)
            behavior.postFling(0)
            let deadline = Date(timeIntervalSinceNow: 3)
            while behavior.state.offset != end, Date() < deadline {
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
            }
            XCTAssertEqual(behavior.state.offset, end, accuracy: 0.01)
        }
    }

    /// `snapAnimationSpec` and `flingAnimationSpec` can be null.
    func testWithoutASnapItStaysWhereItIsLeft() {
        let behavior = ExpressiveToolbarScrollBehavior(snaps: false, flings: false)
        behavior.measure(100)
        _ = behavior.postScroll(consumed: -30, available: 0)
        behavior.postFling(-900)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.2))
        XCTAssertEqual(behavior.state.offset, -30)
    }

    // MARK: - Collapsing

    private func expansion(_ isExpanded: Bool, expand: CGFloat = 40, collapse: CGFloat = 40)
        -> (ExpressiveToolbarExpansionConnection, () -> [Bool]) {
        let connection = ExpressiveToolbarExpansionConnection()
        connection.update(isExpanded: isExpanded, expand: expand, collapse: collapse)
        var said: [Bool] = []
        connection.set = { said.append($0) }
        return (connection, { said })
    }

    private func scroll(_ connection: ExpressiveToolbarExpansionConnection, _ distances: CGFloat...) {
        for distance in distances { _ = connection.postScroll(consumed: distance, available: 0) }
    }

    func testItCollapsesOnceTheContentHasGoneFarEnough() {
        let (connection, said) = expansion(true)
        scroll(connection, -20, -19)
        XCTAssertEqual(said(), [])
        scroll(connection, -1)
        XCTAssertEqual(said(), [false])
    }

    /// The way back is counted from the furthest the content went.
    func testItExpandsOnceTheContentHasComeBackAsFar() {
        let (connection, said) = expansion(true)
        scroll(connection, -40, -200, 39)
        XCTAssertEqual(said().last, false)
        scroll(connection, 1)
        XCTAssertEqual(said().last, true)
        scroll(connection, 300, -39)
        XCTAssertEqual(said().last, true)
        scroll(connection, -1)
        XCTAssertEqual(said().last, false)
    }

    func testEachWayHasItsOwnThreshold() {
        let (connection, said) = expansion(false, expand: 10, collapse: 100)
        scroll(connection, 10)
        XCTAssertEqual(said(), [true])
        scroll(connection, -99)
        XCTAssertEqual(said(), [true])
        scroll(connection, -1)
        XCTAssertEqual(said(), [true, false])
    }

    func testInAChatTheOtherWayIsAway() {
        let (connection, said) = expansion(true, collapse: 30)
        connection.startsAtEnd = true
        scroll(connection, -200, 29)
        XCTAssertFalse(said().contains(false))
        scroll(connection, 1)
        XCTAssertEqual(said().last, false)
        scroll(connection, -40)
        XCTAssertEqual(said().last, true)
    }

    /// Its user opens it while the content is somewhere in the middle.
    func testAChangeFromElsewhereStartsTheCountAgain() {
        let (connection, said) = expansion(true)
        scroll(connection, -300)
        connection.update(isExpanded: true, expand: 40, collapse: 40)
        let before = said().count
        scroll(connection, -39)
        XCTAssertEqual(said().count, before)
        scroll(connection, -1)
        XCTAssertEqual(said().last, false)
    }

    // MARK: - Where the toolbar is

    #if os(macOS)
    /// Lays out `content` for a behaviour, and says where its toolbar is after `distance` of scrolling.
    private func frame<Content: View>(
        of behavior: ExpressiveToolbarScrollBehavior, after distance: CGFloat, @ViewBuilder in content: (FrameLog) -> Content
    ) -> CGRect {
        let log = FrameLog()
        let window = offscreenWindow(content(log), size: CGSize(width: 400, height: 800))
        defer { window.close() }
        settle(0.1)
        _ = behavior.postScroll(consumed: -distance, available: 0)
        settle(0.1)
        return log["toolbar"]
    }

    func testAFloatingToolbarLeavesByItsEdge() {
        // 100 by 64, 16 from the edge it leaves by.
        let edges: [(Edge, Alignment, LayoutDirection, start: CGPoint, gone: CGPoint)] = [
            (.bottom, .bottom, .leftToRight, CGPoint(x: 150, y: 720), CGPoint(x: 150, y: 800)),
            (.top, .top, .leftToRight, CGPoint(x: 150, y: 16), CGPoint(x: 150, y: -64)),
            (.leading, .leading, .leftToRight, CGPoint(x: 16, y: 368), CGPoint(x: -100, y: 368)),
            (.trailing, .trailing, .leftToRight, CGPoint(x: 284, y: 368), CGPoint(x: 400, y: 368)),
            (.leading, .leading, .rightToLeft, CGPoint(x: 284, y: 368), CGPoint(x: 400, y: 368)),
            (.trailing, .trailing, .rightToLeft, CGPoint(x: 16, y: 368), CGPoint(x: -100, y: 368)),
        ]
        for (edge, alignment, direction, start, gone) in edges {
            for (distance, origin) in [(CGFloat(0), start), (1000, gone)] {
                let behavior = ExpressiveToolbarScrollBehavior(exitEdge: edge)
                let frame = frame(of: behavior, after: distance) { log in
                    Color.clear
                        .expressiveFloatingToolbar(alignment: alignment, scrollBehavior: behavior) {
                            Color.clear.frame(width: 100, height: 64).logFrame("toolbar", to: log)
                        }
                        .environment(\.layoutDirection, direction)
                }
                XCTAssertEqual(frame.minX, origin.x, accuracy: 0.5, "\(edge) \(direction) \(distance)")
                XCTAssertEqual(frame.minY, origin.y, accuracy: 0.5, "\(edge) \(direction) \(distance)")
            }
        }
    }

    /// The page gets the room as the bar goes.
    func testADockedToolbarShrinks() {
        for (distance, height) in [(CGFloat(0), CGFloat(64)), (24, 40), (1000, 0)] {
            let behavior = ExpressiveToolbarScrollBehavior()
            let frame = frame(of: behavior, after: distance) { log in
                Color.clear.safeAreaInset(edge: .bottom, spacing: 0) {
                    ExpressiveDockedToolbar(scrollBehavior: behavior) {
                        ExpressiveToolbarButton(systemImage: "bold", label: "Bold") {}
                    }
                    .logFrame("toolbar", to: log)
                }
            }
            XCTAssertEqual(frame.height, height, accuracy: 0.5)
            XCTAssertEqual(frame.maxY, 800, accuracy: 0.5)
        }
    }

    /// Compose's bar includes the inset, so it leaves over it.
    func testADockedToolbarLeavesOverTheSafeArea() {
        let behavior = ExpressiveToolbarScrollBehavior()
        let log = FrameLog()
        let window = offscreenWindow(
            Color.clear
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    ExpressiveDockedToolbar(scrollBehavior: behavior) {
                        Color.clear.frame(width: 48, height: 48).logFrame("button", to: log)
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) { Color.clear.frame(height: 34) },
            size: CGSize(width: 400, height: 800)
        )
        defer { window.close() }
        settle(0.1)
        XCTAssertEqual(behavior.state.offsetLimit, -98)
        XCTAssertEqual(log["button"].minY, 710, accuracy: 0.5)
        for _ in 0..<5 {
            _ = behavior.postScroll(consumed: -1000, available: 0)
            settle(0.05)
        }
        XCTAssertEqual(behavior.state.offset, -98)
        XCTAssertEqual(log["button"].minY, 808, accuracy: 0.5)
    }
    #endif
}
