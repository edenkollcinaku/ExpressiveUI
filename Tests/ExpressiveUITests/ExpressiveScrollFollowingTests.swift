import SwiftUI
import XCTest
@testable import ExpressiveUI

/// A bar with the arithmetic of one of Compose's behaviours and nothing else.
@MainActor
private final class Bar: ExpressiveScrollConnection {
    enum Behavior {
        /// Takes all it can before the content moves: `EnterAlwaysScrollBehavior`.
        case enterAlways
        /// Comes back only once the content is at its start: `ExitUntilCollapsedScrollBehavior`.
        case exitUntilCollapsed
        /// Takes nothing: the bottom app bar and the floating toolbar.
        case overlay
    }

    weak var scroll: ExpressiveScrollFollower?
    let behavior: Behavior
    let height: CGFloat
    var offset: CGFloat = 0
    private(set) var consumed: [CGFloat] = []
    private(set) var available: [CGFloat] = []
    private(set) var velocities: [CGFloat] = []
    private(set) var drags = 0

    init(_ behavior: Behavior, height: CGFloat = 64) {
        self.behavior = behavior
        self.height = height
    }

    var taken: CGFloat { behavior == .overlay ? 0 : -offset }
    var takesAtMost: CGFloat { behavior == .overlay ? 0 : height }

    private func add(_ distance: CGFloat) -> CGFloat {
        let before = offset
        offset = min(max(offset + distance, -height), 0)
        return offset - before
    }

    func scrollBegan() { drags += 1 }

    func preScroll(_ available: CGFloat) -> CGFloat {
        switch behavior {
        case .enterAlways: return add(available)
        case .exitUntilCollapsed: return available < 0 ? add(available) : 0
        case .overlay: return 0
        }
    }

    func postScroll(consumed: CGFloat, available: CGFloat) -> CGFloat {
        self.consumed.append(consumed)
        self.available.append(available)
        switch behavior {
        case .enterAlways: return 0
        case .exitUntilCollapsed: return available > 0 ? add(available) : 0
        case .overlay: _ = add(consumed); return 0
        }
    }

    func postFling(_ available: CGFloat) { velocities.append(available) }
}

@MainActor
final class ExpressiveScrollFollowingTests: XCTestCase {
    /// Content of 2000 under an inset of 100, in a viewport of 800.
    private func geometry(_ distance: CGFloat, end: CGFloat = 1300, inset: CGFloat = 100) -> ExpressiveScrollGeometry {
        ExpressiveScrollGeometry(offset: distance - inset, start: -inset, end: end - inset)
    }

    private func follower(_ bars: Bar..., at distance: CGFloat = 0, end: CGFloat = 1300) -> ExpressiveScrollFollower {
        let follower = ExpressiveScrollFollower()
        follower.update(to: geometry(distance, end: end))
        follower.move = { [unowned follower] offset in
            var next = follower.geometry
            next.offset = offset
            follower.update(to: next)
        }
        bars.forEach { follower.connect($0) }
        return follower
    }

    // MARK: - Who gets what of a movement

    func testABarAboveTakesTheMovementBeforeTheContent() {
        let bar = Bar(.enterAlways)
        let follower = follower(bar)
        follower.beginDrag()
        follower.scroll(to: geometry(40))
        XCTAssertEqual(bar.offset, -40)
        XCTAssertEqual(bar.consumed, [0], "the content is where the bar's edge is")
        XCTAssertEqual(follower.contentOffset, 0)

        follower.scroll(to: geometry(100))
        XCTAssertEqual(bar.offset, -64)
        XCTAssertEqual(bar.consumed.last, -36)
        XCTAssertEqual(follower.contentOffset, 36)

        follower.scroll(to: geometry(90))
        XCTAssertEqual(bar.offset, -54, "back at once, with the content still under it")
        XCTAssertEqual(bar.consumed.last, 0)
        XCTAssertEqual(follower.contentOffset, 36)
    }

    func testABarThatWaitsForTheStartTakesWhatTheContentLeaves() {
        let bar = Bar(.exitUntilCollapsed)
        let follower = follower(bar)
        follower.beginDrag()
        follower.scroll(to: geometry(164))
        XCTAssertEqual(bar.offset, -64)
        XCTAssertEqual(bar.consumed.last, -100)

        follower.scroll(to: geometry(94))
        XCTAssertEqual(bar.offset, -64)
        XCTAssertEqual(bar.consumed.last, 70)
        XCTAssertEqual(follower.contentOffset, 30)

        follower.scroll(to: geometry(44))
        XCTAssertEqual(bar.consumed.last, 30)
        XCTAssertEqual(bar.available.last, 20)
        XCTAssertEqual(bar.offset, -44)
        XCTAssertEqual(follower.contentOffset, 0)
        XCTAssertTrue(follower.isAtStart)
    }

    /// With both on one list, Compose collapses the bar at the top first and only then sends the
    /// toolbar away, as the list has not moved before that.
    func testWhatOneBarTakesTheNextDoesNotHearOf() {
        let top = Bar(.enterAlways), toolbar = Bar(.overlay)
        let follower = follower(toolbar, top)
        follower.beginDrag()
        follower.scroll(to: geometry(50))
        XCTAssertEqual(top.offset, -50)
        XCTAssertEqual(toolbar.offset, 0)
        follower.scroll(to: geometry(74))
        XCTAssertEqual(top.offset, -64)
        XCTAssertEqual(toolbar.offset, -10)
    }

    // MARK: - Ends

    func testABounceIsNotAScroll() {
        let bar = Bar(.overlay)
        let follower = follower(bar, at: 1280)
        follower.beginDrag()
        follower.scroll(to: geometry(1340), finger: -110)
        XCTAssertEqual(bar.consumed, [-20])
        XCTAssertEqual(bar.available, [-90], "the finger went further than the content")
        XCTAssertTrue(follower.isAtEnd)

        follower.scroll(to: geometry(1330), finger: 20)
        XCTAssertEqual(bar.consumed, [-20], "the finger is still taking the bounce back")
        follower.scroll(to: geometry(1290), finger: 45)
        XCTAssertEqual(bar.consumed.last, 10)

        follower.scroll(to: geometry(-30))
        XCTAssertEqual(bar.consumed.last, 1290)
        XCTAssertEqual(follower.contentOffset, 0)
        follower.scroll(to: geometry(-10))
        XCTAssertEqual(bar.consumed.count, 3)
    }

    /// Ten points before the end a finger can still collapse a bar of 64: what the content has no
    /// room for goes into the bar, and the content's end stays at the end.
    func testABarCollapsesAtTheVeryEnd() {
        let bar = Bar(.enterAlways)
        let follower = follower(bar, at: 1290)
        follower.beginDrag()
        follower.scroll(to: geometry(1330), finger: -80)
        XCTAssertEqual(bar.offset, -64)
        XCTAssertEqual(bar.consumed, [0])
        XCTAssertEqual(follower.contentOffset, 1300 - 64)
    }

    func testContentTooShortToScrollMovesNothingThatOnlyFollows() {
        let bar = Bar(.overlay)
        let follower = follower(bar, end: 0)
        XCTAssertTrue(follower.isAtStart)
        XCTAssertTrue(follower.isAtEnd)
        follower.beginDrag()
        follower.scroll(to: geometry(20, end: 0), finger: -40)
        follower.scroll(to: geometry(-20, end: 0), finger: 80)
        XCTAssertEqual(bar.consumed, [0, 0])
        XCTAssertEqual(bar.available, [-40, 80])
        follower.endDrag(velocity: 500)
        XCTAssertEqual(bar.velocities, [500])
        XCTAssertEqual(bar.offset, 0)
    }

    /// Compose collapses a bar over a list of three rows as well. Here the content needs the room for it.
    func testShortContentIsGivenRoomForTheBars() {
        let bars = [Bar(.enterAlways), Bar(.overlay), Bar(.exitUntilCollapsed, height: 48)]
        let rooms = bars.map { _ in ExpressiveScrollRoom() }
        let follower = follower()
        for (bar, room) in zip(bars, rooms) { follower.connect(bar, room: room) }

        follower.makeRoom(content: 200, viewport: 800, insets: 100)
        XCTAssertEqual(rooms.map(\.height), [612, 0, 0])
        follower.makeRoom(content: 800, viewport: 800, insets: 100)
        XCTAssertEqual(rooms.map(\.height), [12, 0, 0])
        follower.makeRoom(content: 1000, viewport: 800, insets: 100)
        XCTAssertEqual(rooms.map(\.height), [0, 0, 0])

        follower.makeRoom(content: 10, viewport: 800, insets: 100)
        XCTAssertEqual(rooms[0].height, 700, "all there is, and the bars collapse by 10")

        follower.makeRoom(content: 0, viewport: 0, insets: 0)
        XCTAssertEqual(rooms[0].height, 0, "not laid out yet")
        follower.makeRoom(content: 200, viewport: 800, insets: 100)
        follower.disconnect(bars[0])
        XCTAssertEqual(rooms[0].height, 0)
    }

    // MARK: - Movements that are nobody's

    /// `adjustedContentInset` shrinks with a large title, in the same step as the offset grows.
    func testALargeTitleThatClosesIsNotAScroll() {
        let bar = Bar(.overlay)
        let follower = follower(bar)
        follower.beginDrag()
        follower.scroll(to: geometry(0, inset: 60), finger: -40)
        XCTAssertEqual(bar.consumed, [])
        follower.scroll(to: geometry(12, inset: 48), finger: -24)
        XCTAssertEqual(bar.consumed, [-12])
    }

    func testAnInsetOrMoreContentIsNotAScroll() {
        let bar = Bar(.overlay)
        let follower = follower(bar, at: 300)
        follower.beginDrag()
        follower.scroll(to: ExpressiveScrollGeometry(offset: 200, start: -140, end: 1160))
        follower.scroll(to: ExpressiveScrollGeometry(offset: 200, start: -140, end: 5000))
        XCTAssertEqual(bar.consumed, [])
        XCTAssertEqual(follower.contentOffset, 340)
    }

    /// Compose dispatches nothing for `scrollToItem` either.
    func testCodeThatScrollsIsNotAFinger() {
        let bar = Bar(.enterAlways)
        let follower = follower(bar)
        follower.update(to: geometry(700))
        XCTAssertEqual(bar.offset, 0)
        XCTAssertEqual(bar.consumed, [])
        XCTAssertEqual(follower.contentOffset, 700)
        XCTAssertFalse(follower.isAtStart)
    }

    func testCodeThatScrollsToTheStartLeavesAGap() {
        let bar = Bar(.exitUntilCollapsed)
        let follower = follower(bar)
        follower.beginDrag()
        follower.scroll(to: geometry(500))
        follower.endDrag(velocity: 0)
        follower.rest()
        XCTAssertEqual(follower.gap, 0)
        follower.update(to: geometry(20))
        XCTAssertEqual(bar.offset, -64)
        XCTAssertEqual(follower.gap, 44)
    }

    // MARK: - Letting go

    func testAFlingThatRunsOutHasNoSpeedLeft() {
        let bar = Bar(.overlay)
        let follower = follower(bar)
        follower.beginDrag()
        XCTAssertTrue(follower.isDragging)
        XCTAssertEqual(bar.drags, 1)
        follower.scroll(to: geometry(100))
        follower.endDrag(velocity: -900)
        XCTAssertFalse(follower.isDragging)
        XCTAssertTrue(follower.isFlinging)
        XCTAssertEqual(bar.velocities, [])
        follower.scroll(to: geometry(400))
        XCTAssertEqual(bar.consumed.last, -300)
        follower.rest()
        follower.rest()
        XCTAssertEqual(bar.velocities, [0])
    }

    /// At 0.998 a millisecond, 2000 points a second is 1000 after about 500 points.
    func testAFlingThatArrivesAtTheStartHasTheRest() {
        let bar = Bar(.overlay)
        let follower = follower(bar, at: 500)
        follower.beginDrag()
        follower.endDrag(velocity: 2000)
        follower.scroll(to: geometry(200))
        XCTAssertEqual(bar.velocities, [])
        follower.scroll(to: geometry(-1))
        XCTAssertEqual(bar.velocities.count, 1)
        XCTAssertEqual(bar.velocities[0], 1000, accuracy: 5)
        follower.scroll(to: geometry(-40))
        follower.rest()
        XCTAssertEqual(bar.velocities.count, 1, "once, however long the bounce takes")
    }

    func testAFingerThatCatchesAFlingEndsIt() {
        let bar = Bar(.overlay)
        let follower = follower(bar, at: 100)
        follower.beginDrag()
        follower.endDrag(velocity: -2000)
        follower.beginDrag()
        follower.scroll(to: geometry(130))
        follower.endDrag(velocity: .nan)
        follower.rest()
        XCTAssertEqual(bar.velocities, [0])
    }

    /// A bar that is half way takes the content with it as it settles, and that has to wait for the
    /// bounce.
    func testABarHalfWayWaitsForTheBounce() {
        let bar = Bar(.enterAlways)
        let follower = follower(bar, at: 1290)
        follower.beginDrag()
        follower.scroll(to: geometry(1310), finger: -30)
        follower.endDrag(velocity: -400)
        XCTAssertEqual(bar.velocities, [])
        follower.scroll(to: geometry(1300))
        follower.rest()
        XCTAssertEqual(bar.velocities, [-400])
    }

    // MARK: - Taking the content along

    func testABarThatSettlesTakesTheContentAlong() {
        let bar = Bar(.enterAlways)
        let follower = follower(bar)
        follower.beginDrag()
        follower.scroll(to: geometry(424))
        follower.scroll(to: geometry(394))
        XCTAssertEqual(bar.offset, -34)
        follower.endDrag(velocity: 0)
        follower.rest()
        follower.carry { bar.offset = -64 }
        XCTAssertEqual(follower.geometry.distance, 424)
        XCTAssertEqual(follower.contentOffset, 360, "the content is as far under the bar as it was")
    }

    /// Another tab's list, say. In Compose it would start at its first row, right below the bar.
    /// A scroll view stops at whole pixels. A bar takes its content along in twenty steps or so, and each may
    /// be a sixth of a point off.
    func testPixelsDoNotAddUp() {
        let bar = Bar(.exitUntilCollapsed, height: 88)
        let follower = follower(bar)
        follower.move = { [unowned follower] offset in
            var next = follower.geometry
            next.offset = (offset * 3).rounded() / 3
            follower.update(to: next)
        }
        for _ in 0..<20 { follower.carry { bar.offset -= 1.15 } }
        XCTAssertEqual(follower.geometry.distance, 23, accuracy: 0.17)
        XCTAssertEqual(follower.gap, 0)

        // A finger has been at it since.
        follower.scroll(to: geometry(10))
        follower.carry { bar.offset -= 1 }
        XCTAssertEqual(follower.geometry.distance, 11)
    }

    func testNewContentStartsBelowACollapsedBar() {
        let bar = Bar(.exitUntilCollapsed)
        bar.offset = -64
        let follower = follower(bar)
        XCTAssertEqual(follower.geometry.distance, 64)
        XCTAssertEqual(follower.contentOffset, 0)
        XCTAssertEqual(bar.offset, -64)
    }

    func testNewContentThatArrivesEmptyIsPutInPlaceOnceItCanBe() {
        let bar = Bar(.exitUntilCollapsed)
        bar.offset = -64
        let follower = follower(bar, end: 0)
        XCTAssertEqual(follower.geometry.distance, 0)
        XCTAssertEqual(follower.gap, 0, "there is nothing for the bar to be apart from")
        follower.update(to: geometry(0, end: 900))
        XCTAssertEqual(follower.geometry.distance, 64)
    }

    func testABarLeavesWithoutATrace() {
        let first = Bar(.enterAlways), second = Bar(.enterAlways)
        let follower = follower(first)
        XCTAssertTrue(first.scroll === follower)
        follower.disconnect(first)
        XCTAssertNil(first.scroll)
        follower.connect(second)
        follower.beginDrag()
        follower.scroll(to: geometry(10))
        XCTAssertEqual(first.offset, 0)
        XCTAssertEqual(second.offset, -10)
    }

    // MARK: - Settling

    private func settle(from offset: CGFloat, velocity: CGFloat = 0, snap: ExpressiveSpring? = ExpressiveMotionScheme.expressive.defaultEffectsSpring, flings: Bool = true) -> (end: CGFloat, time: TimeInterval) {
        var settle = ExpressiveBarSettle(offset: offset, limit: -64, velocity: velocity, snap: snap, flings: flings, at: 10)
        var time = 10.0
        while !settle.isDone, time < 15 {
            time += 1 / 120
            settle.advance(to: time)
            XCTAssertTrue((-64...0).contains(settle.offset))
        }
        return (settle.offset, time - 10)
    }

    func testABarSnapsToTheNearerEnd() {
        XCTAssertEqual(settle(from: -31).end, 0)
        XCTAssertEqual(settle(from: -32).end, -64, "half is not nearer to being whole")
        XCTAssertEqual(settle(from: -50).end, -64)
        XCTAssertEqual(settle(from: -20, snap: ExpressiveMotionScheme.expressive.fastSpatialSpring).end, 0)
    }

    func testABarAtAnEndStaysThere() {
        XCTAssertEqual(settle(from: 0, velocity: -900).time, 0)
        XCTAssertEqual(settle(from: -0.5).end, -0.5, "less than a hundredth of the way is no way")
        XCTAssertEqual(settle(from: -64, velocity: 900).time, 0)
        XCTAssertTrue(ExpressiveBarSettle(offset: 0, limit: 0, velocity: 100, snap: nil, at: 0).isDone)
    }

    /// The speed that is left takes it further before it snaps, so it can end at the farther end.
    func testSpeedCarriesABarOver() {
        XCTAssertEqual(settle(from: -60, velocity: 1500).end, 0)
        XCTAssertEqual(settle(from: -10, velocity: -1500).end, -64)
        XCTAssertEqual(settle(from: -60, velocity: 1500, flings: false).end, -64)
    }

    private final class HandClock: ExpressiveFrameClock {
        var frame: ((TimeInterval) -> Void)?
        override func start(_ onFrame: @escaping (TimeInterval) -> Void) { frame = onFrame }
        override func stop() { frame = nil }
    }

    func testSettlingRunsUntilTheBarHasArrived() throws {
        let clock = HandClock(), settling = ExpressiveBarSettling(clock: clock)
        var offsets: [CGFloat] = []
        settling.start(from: 0, limit: -64, velocity: 500, snap: nil) { offsets.append($0) }
        XCTAssertNil(clock.frame, "nothing to do")

        let snap = ExpressiveMotionScheme.expressive.defaultEffectsSpring
        settling.start(from: -20, limit: -64, velocity: 0, snap: snap) { offsets.append($0) }
        var frames = 0
        while let frame = clock.frame, frames < 1000 {
            frame(Double(frames) / 60)
            frames += 1
        }
        XCTAssertEqual(offsets.first, -20, "it is drawn where it was let go")
        XCTAssertEqual(offsets.last, 0)
        XCTAssertEqual(offsets, offsets.sorted())
        XCTAssertLessThan(frames, 30)
    }

    func testABarWithNothingToSnapItStaysWhereItGotTo() {
        XCTAssertEqual(settle(from: -20, snap: nil).end, -20)
        let flung = settle(from: -20, velocity: -300, snap: nil).end
        XCTAssertLessThan(flung, -20)
        XCTAssertGreaterThan(flung, -64)
    }
}

#if os(macOS)
/// Against SwiftUI's own scroll views, in a window.
@MainActor
final class ExpressiveScrollProbeTests: XCTestCase {
    private final class Page: ObservableObject {
        enum Content { case none, scroll, list, sideways, short }
        @Published var content: Content
        init(_ content: Content) { self.content = content }
    }

    private struct Screen: View {
        @ObservedObject var page: Page
        let bar: Bar

        var body: some View {
            Group {
                switch page.content {
                case .none: Text(verbatim: "Loading")
                case .scroll: ScrollView { Color.red.frame(height: 2000) }
                case .list: List(0..<200, id: \.self) { Text(verbatim: "\($0)") }
                case .short: ScrollView { Color.red.frame(height: 90) }
                case .sideways:
                    VStack {
                        ScrollView(.horizontal) { Color.red.frame(width: 2000, height: 50) }
                        ScrollView { Color.red.frame(height: 900) }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .expressiveNestedScroll(bar)
        }
    }

    private func scrollViews(in view: NSView?) -> [NSScrollView] {
        guard let view else { return [] }
        return (view as? NSScrollView).map { [$0] } ?? view.subviews.flatMap(scrollViews)
    }

    private func swipe(_ scrollView: NSScrollView, by distance: CGFloat) {
        let center = NotificationCenter.default
        center.post(name: NSScrollView.willStartLiveScrollNotification, object: scrollView)
        let clip = scrollView.contentView
        clip.scroll(to: CGPoint(x: clip.bounds.minX, y: clip.bounds.minY + distance))
        center.post(name: NSScrollView.didLiveScrollNotification, object: scrollView)
        center.post(name: NSScrollView.didEndLiveScrollNotification, object: scrollView)
    }

    func testItFollowsWhateverIsThere() throws {
        let page = Page(.none), bar = Bar(.overlay)
        let window = offscreenWindow(Screen(page: page, bar: bar), size: CGSize(width: 300, height: 400))
        defer { window.close() }
        settle(0.1)
        XCTAssertNil(bar.scroll)

        page.content = .scroll
        settle(0.2)
        let first = try XCTUnwrap(bar.scroll, "it came late")
        XCTAssertEqual(first.geometry.end, 1600, accuracy: 1)
        swipe(try XCTUnwrap(scrollViews(in: window.contentView).first), by: 50)
        XCTAssertEqual(bar.consumed.reduce(0, +), -50)
        XCTAssertEqual(bar.velocities, [0])

        page.content = .list
        settle(0.3)
        let second = try XCTUnwrap(bar.scroll)
        XCTAssertFalse(second === first)
        XCTAssertTrue(second.isAtStart)
        XCTAssertEqual(bar.consumed.reduce(0, +), -50, "a new list has not been scrolled")

        page.content = .sideways
        settle(0.2)
        XCTAssertEqual(try XCTUnwrap(bar.scroll).geometry.end, 900, accuracy: 400)
        XCTAssertGreaterThan(try XCTUnwrap(bar.scroll).geometry.end, 0, "the row of cards is not it")
    }

    func testABarCollapsesOverShortContent() throws {
        let bar = Bar(.enterAlways)
        let window = offscreenWindow(
            Screen(page: Page(.short), bar: bar)
                .safeAreaInset(edge: .top, spacing: 0) { Color.blue.frame(height: 64) },
            size: CGSize(width: 300, height: 400)
        )
        defer { window.close() }
        settle(0.3)
        let follower = try XCTUnwrap(bar.scroll)
        XCTAssertEqual(follower.geometry.end - follower.geometry.start, 64, accuracy: 1)
        settle(0.2)
        XCTAssertEqual(follower.geometry.end - follower.geometry.start, 64, accuracy: 1, "and no more, later on")
        swipe(try XCTUnwrap(scrollViews(in: window.contentView).first), by: 64)
        XCTAssertEqual(bar.offset, -64)
        XCTAssertTrue(follower.isAtStart)
    }
}
#endif
