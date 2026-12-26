import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveTopAppBarGeometryTests: XCTestCase {
    private let icon = CGSize(width: 52, height: 48)

    private func row(_ height: CGFloat = 64, icon: CGSize? = nil, actions: CGFloat = 100) -> ExpressiveTopAppBarGeometry {
        var row = ExpressiveTopAppBarGeometry(width: 402, height: height)
        row.navigationIcon = icon ?? self.icon
        row.actions = CGSize(width: actions, height: 48)
        return row
    }

    /// The numbers are what the same bar measures on Android.
    func testASmallBarPutsItsPartsWhereAndroidDoes() {
        let title = CGSize(width: 179.7, height: 28)
        XCTAssertEqual(row().navigationIconOrigin(title: title), CGPoint(x: 0, y: 8))
        XCTAssertEqual(row().actionsOrigin(title: title), CGPoint(x: 302, y: 8))
        XCTAssertEqual(
            row().titleOrigin(title: title, lastBaseline: 21, aligned: 0, arrangement: .center), CGPoint(x: 52, y: 18)
        )
        XCTAssertEqual(row().titleWidth, 250)
    }

    func testATitleWithoutAnIconStartsAtSixteen() {
        let row = row(icon: CGSize(width: 4, height: 0))
        let origin = row.titleOrigin(
            title: CGSize(width: 100, height: 28), lastBaseline: 21, aligned: 0, arrangement: .center
        )
        XCTAssertEqual(origin.x + ExpressiveTopAppBarMetrics.horizontalPadding, 16)
    }

    func testACenteredTitleIsInTheMiddleOfTheBarUntilAnIconIsInTheWay() {
        func x(_ width: CGFloat, actions: CGFloat = 52) -> CGFloat {
            row(actions: actions).titleOrigin(
                title: CGSize(width: width, height: 28), lastBaseline: 21, aligned: 0.5, arrangement: .center
            ).x
        }
        XCTAssertEqual(x(96), 153)
        XCTAssertEqual(x(96, actions: 100), 153, "not in the middle of what is left")
        XCTAssertEqual(x(220, actions: 100), 82, "ends where the actions begin")
        XCTAssertEqual(x(298), 52, "starts where the icon ends")
    }

    func testALargeTitleKeepsItsBaselineOffTheBottom() {
        func y(_ height: CGFloat, title: CGFloat, baseline: CGFloat, _ distance: CGFloat) -> CGFloat {
            row(height).titleOrigin(
                title: CGSize(width: 200, height: title), lastBaseline: baseline, aligned: 0, arrangement: .bottom(distance)
            ).y
        }
        XCTAssertEqual(y(88, title: 36, baseline: 27, 28), 33)
        // 24 under the baseline and the line above it come to more than the 48 there are.
        XCTAssertEqual(y(48, title: 32, baseline: 25, 24), 0)
        XCTAssertEqual(y(72, title: 56, baseline: 51, 24), 0)
        XCTAssertEqual(y(48, title: 36, baseline: 27, 0), 12, "at the very bottom")
    }

    func testATallTitleMakesTheRowTaller() {
        let title = CGSize(width: 200, height: 80)
        XCTAssertEqual(row().fullHeight(title: title), 80)
        XCTAssertEqual(row().navigationIconOrigin(title: title).y, 16)
        var collapsing = row()
        collapsing.heightOffset = -30
        XCTAssertEqual(collapsing.currentHeight(title: title), 50)
        collapsing.heightOffset = -200
        XCTAssertEqual(collapsing.currentHeight(title: title), 0)
    }

    func testPaddingIsAroundTheRow() {
        var row = row()
        row.padding = EdgeInsets(top: 10, leading: 20, bottom: 4, trailing: 30)
        let title = CGSize(width: 400, height: 28)
        XCTAssertEqual(row.fullHeight(title: title), 78)
        XCTAssertEqual(row.titleWidth, 200)
        XCTAssertEqual(row.navigationIconOrigin(title: title), CGPoint(x: 20, y: 18))
        XCTAssertEqual(row.actionsOrigin(title: title).x, 272)
        let fitted = CGSize(width: 200, height: 28)
        XCTAssertEqual(row.titleOrigin(title: fitted, lastBaseline: 21, aligned: 0, arrangement: .center).x, 72)
        XCTAssertEqual(row.titleOrigin(title: fitted, lastBaseline: 21, aligned: 1, arrangement: .center).x, 72)
    }

    func testTheHeightsAreTheTokens() {
        let heights = ExpressiveTopAppBarSize.allCases.map { size in
            [false, true].map { size.expandedHeight(hasSubtitle: $0) }
        }
        XCTAssertEqual(heights, [[64, 64], [112, 112], [152, 152], [112, 136], [120, 152], [112, 136]])
    }
}

/// A closure with no label is the navigation icon, whichever Swift reads it.
@MainActor
final class ExpressiveTopAppBarCallTests: XCTestCase {
    func testWhereTheClosuresGo() {
        func parts<T, S, N, A>(_ bar: ExpressiveTopAppBar<T, S, N, A>) -> [String] { ["\(T.self)", "\(N.self)", "\(A.self)"] }
        XCTAssertEqual(parts(ExpressiveTopAppBar("A") { Color.red }), ["Text", "Color", "EmptyView"])
        XCTAssertEqual(parts(ExpressiveTopAppBar("A") { Color.red } actions: { Divider() }), ["Text", "Color", "Divider"])
        XCTAssertEqual(parts(ExpressiveTopAppBar("A", actions: { Divider() })), ["Text", "EmptyView", "Divider"])
        XCTAssertEqual(parts(ExpressiveTopAppBar("A")), ["Text", "EmptyView", "EmptyView"])
        XCTAssertEqual(parts(ExpressiveTopAppBar { Spacer() }), ["Spacer", "EmptyView", "EmptyView"])
        XCTAssertEqual(
            parts(ExpressiveTopAppBar { Spacer() } actions: { Divider() }), ["Spacer", "EmptyView", "Divider"]
        )
        XCTAssertEqual(
            parts(ExpressiveTopAppBar { isExpanded in Spacer().opacity(isExpanded ? 1 : 0) })[1...], ["EmptyView", "EmptyView"]
        )
    }
}

@MainActor
final class ExpressiveTopAppBarStateTests: XCTestCase {
    private final class HandClock: ExpressiveFrameClock {
        private var frame: ((TimeInterval) -> Void)?
        var isRunning: Bool { frame != nil }

        override func start(_ onFrame: @escaping (TimeInterval) -> Void) { frame = onFrame }
        override func stop() { frame = nil }

        func run() {
            for step in 0..<600 where isRunning { frame?(Double(step) / 60) }
        }
    }

    private let clock = HandClock()
    private let follower = ExpressiveScrollFollower()
    private let rules = ExpressiveTopAppBarRules()

    /// A list of 2000 below a bar of 152, on a screen of 800.
    private func scrolled(
        _ behavior: (ExpressiveTopAppBarState) -> ExpressiveTopAppBarScrollBehavior, limit: CGFloat = 88
    ) -> ExpressiveTopAppBarState {
        let state = ExpressiveTopAppBarState(clock: clock)
        rules.behavior = behavior(state)
        state.rules = rules
        state.measure(limit)
        follower.update(to: ExpressiveScrollGeometry(offset: 0, start: 0, end: 1352))
        follower.move = { [unowned follower] in
            var next = follower.geometry
            next.offset = $0
            follower.update(to: next)
        }
        follower.connect(state)
        return state
    }

    private func drag(_ distance: CGFloat) {
        var next = follower.geometry
        next.offset -= distance
        follower.scroll(to: next, finger: distance)
    }

    /// How far below the bar's lower edge the content's own start is.
    private func gap(_ state: ExpressiveTopAppBarState) -> CGFloat {
        -follower.geometry.offset - state.heightOffset
    }

    func testAPinnedBarOnlyChangesColour() {
        let state = scrolled({ .pinned($0) }, limit: 64)
        XCTAssertEqual(state.overlappedFraction, 0)
        follower.beginDrag()
        drag(-16)
        XCTAssertEqual(state.heightOffset, 0)
        XCTAssertEqual(state.contentOffset, -16)
        XCTAssertEqual(state.overlappedFraction, 0.25)
        drag(-500)
        XCTAssertEqual(state.overlappedFraction, 1)
        follower.endDrag(velocity: 0)
        follower.rest()
        XCTAssertFalse(clock.isRunning)
        follower.update(to: ExpressiveScrollGeometry(offset: 0, start: 0, end: 1352))
        XCTAssertEqual(state.overlappedFraction, 0, "code that scrolls counts as well")
    }

    func testExitUntilCollapsedComesBackOnlyAtTheStart() {
        let state = scrolled { .exitUntilCollapsed($0) }
        follower.beginDrag()
        drag(-44)
        XCTAssertEqual(state.collapsedFraction, 0.5)
        XCTAssertEqual(state.contentOffset, 0, "the bar has had all of it")
        XCTAssertEqual(gap(state), 0)
        drag(-144)
        XCTAssertEqual(state.collapsedFraction, 1)
        XCTAssertEqual(state.contentOffset, -100)
        drag(90)
        XCTAssertEqual(state.collapsedFraction, 1, "not yet")
        drag(30)
        XCTAssertEqual(state.heightOffset, -68)
        XCTAssertEqual(state.contentOffset, 0)
        XCTAssertEqual(gap(state), 0)
    }

    func testEnterAlwaysComesBackAtOnce() {
        let state = scrolled({ .enterAlways($0) }, limit: 64)
        follower.beginDrag()
        drag(-500)
        XCTAssertEqual(state.collapsedFraction, 1)
        drag(32)
        XCTAssertEqual(state.collapsedFraction, 0.5)
        XCTAssertEqual(state.contentOffset, -436, "and the content stays where it is")
    }

    func testABarLetGoHalfWaySettlesWithItsContent() {
        let state = scrolled { .exitUntilCollapsed($0) }
        follower.beginDrag()
        drag(-60)
        follower.endDrag(velocity: 0)
        follower.rest()
        XCTAssertTrue(clock.isRunning)
        clock.run()
        XCTAssertEqual(state.heightOffset, -88)
        XCTAssertEqual(follower.geometry.offset, 88)
        XCTAssertEqual(state.contentOffset, 0)

        follower.beginDrag()
        drag(70)
        follower.endDrag(velocity: 0)
        follower.rest()
        clock.run()
        XCTAssertEqual(state.heightOffset, 0)
        XCTAssertEqual(follower.geometry.offset, 0)
    }

    func testAFingerStopsABarThatIsSettling() {
        let state = scrolled { .exitUntilCollapsed($0) }
        follower.beginDrag()
        drag(-60)
        follower.endDrag(velocity: 0)
        follower.rest()
        follower.beginDrag()
        XCTAssertFalse(clock.isRunning)
        XCTAssertEqual(state.heightOffset, -60)
    }

    func testABarThatDoesNotSnapStaysWhereItIs() {
        let state = scrolled { .exitUntilCollapsed($0, snaps: false, flings: false) }
        follower.beginDrag()
        drag(-60)
        follower.endDrag(velocity: -900)
        follower.rest()
        clock.run()
        XCTAssertEqual(state.heightOffset, -60)
    }

    func testABarThatMayNotScrollTakesNoNotice() {
        var mayScroll = false
        let state = scrolled { .enterAlways($0, canScroll: { mayScroll }) }
        follower.beginDrag()
        drag(-60)
        XCTAssertEqual(state.heightOffset, 0)
        XCTAssertEqual(state.overlappedFraction, 0)
        mayScroll = true
        drag(-60)
        XCTAssertEqual(state.heightOffset, -60)
        XCTAssertEqual(state.contentOffset, -60)
    }

    func testDraggingTheBarBringsTheContentAlong() {
        let state = scrolled { .exitUntilCollapsed($0) }
        state.dragBegan()
        state.drag(-50)
        XCTAssertEqual(state.heightOffset, -50)
        XCTAssertEqual(follower.geometry.offset, 50)
        state.settle(velocity: 0)
        clock.run()
        XCTAssertEqual(state.heightOffset, -88)
        XCTAssertEqual(follower.geometry.offset, 88)
    }

    func testSettingTheOffsetBringsTheContentAlong() {
        let state = scrolled { .exitUntilCollapsed($0) }
        follower.beginDrag()
        drag(-288)
        follower.endDrag(velocity: 0)
        follower.rest()
        state.heightOffset = 0
        XCTAssertEqual(state.collapsedFraction, 0)
        XCTAssertEqual(state.contentOffset, -200, "with the same rows below the bar")
        XCTAssertEqual(follower.geometry.offset, 200)
        state.heightOffset = -1000
        XCTAssertEqual(state.heightOffset, -88)
    }

    func testCodeThatScrollsToTheStartOpensTheBar() {
        let state = scrolled { .exitUntilCollapsed($0) }
        follower.beginDrag()
        drag(-288)
        follower.endDrag(velocity: 0)
        follower.rest()
        follower.update(to: ExpressiveScrollGeometry(offset: 0, start: 0, end: 1352))
        XCTAssertEqual(state.collapsedFraction, 0)
    }

    func testLargerTextLeavesACollapsedBarCollapsed() {
        let state = scrolled { .exitUntilCollapsed($0) }
        follower.beginDrag()
        drag(-288)
        follower.endDrag(velocity: 0)
        follower.rest()
        state.measure(120)
        XCTAssertEqual(state.collapsedFraction, 1)
        XCTAssertEqual(state.contentOffset, -200)
        state.heightOffset = -30
        state.measure(90)
        XCTAssertEqual(state.heightOffset, -30)
    }

    func testAStateCanStartHalfWay() {
        let state = ExpressiveTopAppBarState(heightOffsetLimit: -88, heightOffset: -44, contentOffset: 0)
        XCTAssertEqual(state.collapsedFraction, 0.5)
        XCTAssertEqual(ExpressiveTopAppBarState().collapsedFraction, 0)
        XCTAssertEqual(ExpressiveTopAppBarState().overlappedFraction, 0)
        XCTAssertEqual(ExpressiveTopAppBarState(contentOffset: -5).overlappedFraction, 1)
    }

    func testAnOffsetThatIsNoNumberIsNotTaken() {
        XCTAssertEqual(ExpressiveTopAppBarState(heightOffset: .nan).heightOffset, 0)
        let state = scrolled { .exitUntilCollapsed($0) }
        state.heightOffset = -40
        state.heightOffset = .nan
        XCTAssertEqual(state.heightOffset, -40)
    }

    /// Whoever draws the bar is told while it moves, and left alone while only the content does.
    func testItOnlySpeaksUpWhenSomethingLooksDifferent() {
        let state = scrolled { .exitUntilCollapsed($0) }
        var changes = 0
        let watching = state.objectWillChange.sink { changes += 1 }
        defer { watching.cancel() }
        follower.beginDrag()
        drag(-88)
        XCTAssertGreaterThan(changes, 0)
        drag(-88)
        changes = 0
        for _ in 0..<10 { drag(-20) }
        XCTAssertEqual(changes, 0)
    }
}

#if os(macOS)
/// The bar on a screen, over a scroll view.
@MainActor
final class ExpressiveTopAppBarScreenTests: XCTestCase {
    private struct Screen: View {
        @ObservedObject var state: ExpressiveTopAppBarState
        var size = ExpressiveTopAppBarSize.large
        var title: LocalizedStringKey = "Inbox"
        let padding: (EdgeInsets) -> Void

        var body: some View {
            ExpressiveScaffold { insets in
                let _ = padding(insets)
                ScrollView { Color.red.frame(height: 2000).padding(insets) }.expressiveScrollBehavior(state)
            } topBar: {
                ExpressiveTopAppBar(title, size: size, scrollBehavior: .exitUntilCollapsed(state))
            }
        }
    }

    func testTheContentKeepsItsPlaceWhileTheBarCollapses() throws {
        let state = ExpressiveTopAppBarState()
        var insets = EdgeInsets()
        let window = offscreenWindow(Screen(state: state) { insets = $0 }, size: CGSize(width: 402, height: 800))
        defer { window.close() }
        settle(0.3)
        XCTAssertEqual(state.heightOffsetLimit, -88)
        XCTAssertEqual(insets.top, 152)
        XCTAssertNotNil(state.scroll)

        state.heightOffset = -44
        settle(0.2)
        XCTAssertEqual(state.heightOffsetLimit, -88, "it is not measured shorter for being shorter")
        XCTAssertEqual(insets.top, 152)
        XCTAssertEqual(try XCTUnwrap(state.scroll).geometry.distance, 44)
    }

    /// Without a scaffold: the inset is the scroll view's own then, and not in its content.
    func testABarInASafeAreaTakesTheContentAlong() throws {
        let state = ExpressiveTopAppBarState()
        let window = offscreenWindow(
            ScrollView { Color.red.frame(height: 2000) }
                .expressiveScrollBehavior(state)
                .safeAreaInset(edge: .top, spacing: 0) {
                    ExpressiveTopAppBar("Inbox", size: .large, scrollBehavior: .exitUntilCollapsed(state))
                },
            size: CGSize(width: 402, height: 800)
        )
        defer { window.close() }
        settle(0.3)
        let scroll = try XCTUnwrap(state.scroll)
        let whole = scroll.geometry
        XCTAssertEqual(whole.distance, 0)

        state.heightOffset = -44
        settle(0.2)
        XCTAssertEqual(scroll.geometry.distance, 44)
        XCTAssertEqual(scroll.geometry.start, whole.start, "the inset is the whole bar's all the time")
        XCTAssertEqual(state.contentOffset, 0)
    }

    private final class Frames {
        var icon = CGRect.zero, action = CGRect.zero, title = CGRect.zero
    }

    private func reading(_ frame: @escaping (CGRect) -> Void) -> some View {
        GeometryReader { proxy in
            let _ = frame(proxy.frame(in: .global))
            Color.clear
        }
    }

    func testRightToLeftIsTheOtherWayRound() {
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let frames = Frames()
            let window = offscreenWindow(
                VStack(spacing: 0) {
                    ExpressiveTopAppBar(size: .large) { isExpanded in
                        Color.red.frame(width: 100, height: 28)
                            .background(self.reading { if isExpanded { frames.title = $0 } })
                    } navigationIcon: {
                        Button("Back", systemImage: "arrow.backward") {}.background(self.reading { frames.icon = $0 })
                    } actions: {
                        Button("Search", systemImage: "magnifyingglass") {}.background(self.reading { frames.action = $0 })
                    }
                    Spacer(minLength: 0)
                }
                .environment(\.layoutDirection, direction),
                size: CGSize(width: 402, height: 400)
            )
            defer { window.close() }
            settle(0.1)
            let isMirrored = direction == .rightToLeft
            func x(_ frame: CGRect) -> CGFloat { isMirrored ? 402 - frame.maxX : frame.minX }
            XCTAssertEqual(x(frames.icon) + frames.icon.width / 2, 28, accuracy: 0.5)
            XCTAssertEqual(x(frames.action) + frames.action.width / 2, 402 - 28, accuracy: 0.5)
            XCTAssertEqual(x(frames.title), 16, accuracy: 0.5)
            XCTAssertEqual(frames.icon.midY, 32, accuracy: 0.5)
        }
    }

    /// `hideTopRowSemantics` and `hideBottomRowSemantics`: a bar of two rows has two titles, and one of them is
    /// read out. What a title keeps from VoiceOver itself is not brought back.
    func testOneTitleIsReadOut() {
        for collapsed in [CGFloat(0), 0.4, 0.6, 1] {
            let state = ExpressiveTopAppBarState(heightOffsetLimit: -88, heightOffset: -88 * collapsed)
            let names = buttonsForVoiceOver(
                in: ExpressiveTopAppBar(size: .large, scrollBehavior: .exitUntilCollapsed(state)) { isExpanded in
                    HStack {
                        Button(isExpanded ? "Large" : "Small") {}
                        Button("Picture") {}.accessibilityHidden(true)
                    }
                } navigationIcon: {
                    Button("Back", systemImage: "arrow.backward") {}
                } actions: {
                    Button("Search", systemImage: "magnifyingglass") {}
                }
                .frame(width: 402)
            )
            XCTAssertEqual(
                names, collapsed < 0.5 ? ["Back", "Search", "Large"] : ["Back", "Small", "Search"], "\(collapsed)"
            )
        }
    }

    /// A screen can open on a bar that has collapsed, and nobody knows yet by how much.
    func testABarCanStartOutCollapsed() throws {
        for offset in [-1000, -CGFloat.infinity] {
            let state = ExpressiveTopAppBarState(heightOffset: offset)
            let window = offscreenWindow(Screen(state: state) { _ in }, size: CGSize(width: 402, height: 800))
            defer { window.close() }
            settle(0.3)
            XCTAssertEqual(state.heightOffsetLimit, -88)
            XCTAssertEqual(state.collapsedFraction, 1)
            XCTAssertEqual(try XCTUnwrap(state.scroll).geometry.distance, 88, "with the content right below it")
        }
    }

    private final class Choice: ObservableObject {
        @Published var size: ExpressiveTopAppBarSize?
        @Published var expandedHeight: CGFloat?
        weak var state: ExpressiveTopAppBarState?

        init(_ size: ExpressiveTopAppBarSize?) { self.size = size }
    }

    private struct ChosenBar: View {
        @ObservedObject var choice: Choice
        @ObservedObject var state: ExpressiveTopAppBarState

        var body: some View {
            if choice.size == .small {
                ExpressiveTopAppBar("Inbox", scrollBehavior: .pinned(state)).transition(.opacity)
            } else if let size = choice.size {
                ExpressiveTopAppBar(
                    "Inbox", size: size, expandedHeight: choice.expandedHeight, scrollBehavior: .exitUntilCollapsed(state)
                )
                .transition(.opacity)
            }
        }
    }

    func testABarThatHasCollapsedIsStillMeasuredWhole() {
        let choice = Choice(.large), state = ExpressiveTopAppBarState()
        let window = offscreenWindow(ChosenBar(choice: choice, state: state), size: CGSize(width: 402, height: 400))
        defer { window.close() }
        settle(0.1)
        state.heightOffset = -88
        settle(0.1)
        choice.expandedHeight = 112
        settle(0.1)
        XCTAssertEqual(state.heightOffsetLimit, -48)
        XCTAssertEqual(state.heightOffset, -48)
        choice.expandedHeight = 200
        settle(0.1)
        XCTAssertEqual(state.heightOffset, -136)
    }

    /// The icons keep their 48 however short the bar gets, and would lie over the content unseen.
    func testABarThatIsGoneTakesNoClicks() {
        final class Clicks { var log: [String] = [] }
        let clicks = Clicks(), state = ExpressiveTopAppBarState()
        let window = offscreenWindow(
            Color.white.onTapGesture { clicks.log.append("page") }
                .overlay(alignment: .top) {
                    ExpressiveTopAppBar("Title", scrollBehavior: .enterAlways(state)) {
                        Button("Back", systemImage: "arrow.backward") { clicks.log.append("back") }
                    }
                },
            size: CGSize(width: 402, height: 400)
        )
        defer { window.close() }
        settle(0.2)
        func click(_ y: CGFloat) {
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                let event = NSEvent.mouseEvent(
                    with: type, location: CGPoint(x: 28, y: 400 - y), modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 0, clickCount: 1, pressure: 1
                )
                event.map(window.sendEvent)
                settle(0.05)
            }
        }
        click(32)
        state.heightOffset = -64
        settle(0.2)
        click(12)
        XCTAssertEqual(clicks.log, ["back", "page"])
    }

    /// While one fades out and the other in, both of them have the state.
    func testABarInThePlaceOfAnotherIsTheOneFollowed() {
        let choice = Choice(.large), state = ExpressiveTopAppBarState()
        let window = offscreenWindow(ChosenBar(choice: choice, state: state), size: CGSize(width: 402, height: 400))
        defer { window.close() }
        settle(0.1)
        XCTAssertEqual(state.takesAtMost, 88)
        withAnimation(.linear(duration: 0.1)) { choice.size = .small }
        settle(0.4)
        XCTAssertEqual(state.heightOffsetLimit, -64)
        XCTAssertEqual(state.takesAtMost, 0, "a pinned bar takes nothing")
        XCTAssertNotNil(state.rules)
    }

    private struct Page: View {
        @StateObject private var state = ExpressiveTopAppBarState()
        @State private var isLocked = false
        let choice: Choice

        var body: some View {
            let _ = choice.state = state
            ExpressiveScaffold { insets in
                ScrollView { Color.red.frame(height: 2000).padding(insets) }.expressiveScrollBehavior(state)
            } topBar: {
                ExpressiveTopAppBar("Inbox", scrollBehavior: .pinned(state, canScroll: { !isLocked }))
            }
        }
    }

    private struct Pages: View {
        @ObservedObject var choice: Choice
        var body: some View { if choice.size != nil { Page(choice: choice) } }
    }

    /// The behaviour has the state in it, and the closure the page that has the state. None of them may keep
    /// the others.
    func testAStateGoesWithItsScreen() {
        let choice = Choice(.small)
        let window = offscreenWindow(Pages(choice: choice), size: CGSize(width: 402, height: 400))
        defer { window.close() }
        settle(0.2)
        XCTAssertNotNil(choice.state)
        choice.size = nil
        settle(0.3)
        XCTAssertNil(choice.state)
    }

    private struct QuietPage: View {
        @State private var state = ExpressiveTopAppBarState()
        let drawn: (ExpressiveTopAppBarState) -> Void

        var body: some View {
            let _ = drawn(state)
            ExpressiveScaffold { insets in
                ScrollView { Color.red.frame(height: 2000).padding(insets) }.expressiveScrollBehavior(state)
            } topBar: {
                ExpressiveTopAppBar("Inbox", size: .large, scrollBehavior: .exitUntilCollapsed(state))
            }
        }
    }

    func testAScreenThatOnlyPassesTheStateOnIsNotDrawnAgain() throws {
        var state: ExpressiveTopAppBarState?, count = 0
        let window = offscreenWindow(
            QuietPage {
                state = $0
                count += 1
            },
            size: CGSize(width: 402, height: 800)
        )
        defer { window.close() }
        settle(0.3)
        count = 0
        for offset in [-20, -40, -88] as [CGFloat] {
            state?.heightOffset = offset
            settle(0.05)
        }
        XCTAssertEqual(try XCTUnwrap(state?.scroll).geometry.distance, 88)
        XCTAssertEqual(count, 0)
    }

    private func height(_ bar: some View) -> CGFloat { NSHostingView(rootView: bar.frame(width: 402)).fittingSize.height }

    /// The title is a slot. What is not a text keeps its height, and stands at the bottom of a row of its own:
    /// Compose takes a baseline that is not there to be at the top.
    func testAPictureForATitle() {
        XCTAssertEqual(height(ExpressiveTopAppBar { Color.red.frame(width: 90, height: 100) }), 100)

        let frames = Frames()
        let window = offscreenWindow(
            VStack(spacing: 0) {
                ExpressiveTopAppBar(size: .large) { isExpanded in
                    Color.red.frame(width: 90, height: 40)
                        .background(self.reading { if isExpanded { frames.title = $0 } })
                }
                Spacer(minLength: 0)
            },
            size: CGSize(width: 402, height: 400)
        )
        defer { window.close() }
        settle(0.1)
        XCTAssertEqual(frames.title.maxY, 152, accuracy: 0.5)
    }

    func testALongTitleMakesATallerBar() {
        let state = ExpressiveTopAppBarState()
        var insets = EdgeInsets()
        let title: LocalizedStringKey = "A title that is far too long to fit on one line of a screen as narrow as this, or on two"
        let window = offscreenWindow(
            Screen(state: state, title: title) { insets = $0 }, size: CGSize(width: 300, height: 800)
        )
        defer { window.close() }
        settle(0.3)
        XCTAssertLessThan(state.heightOffsetLimit, -88)
        XCTAssertGreaterThan(insets.top, 152)
    }
}
#endif
