import SwiftUI
import XCTest

@testable import ExpressiveUI

final class BottomSheetGeometryTests: XCTestCase {
    private typealias Geometry = ExpressiveSheetGeometry
    private let all: Set<ExpressiveSheetValue> = [.hidden, .partiallyExpanded, .expanded]

    private func anchors(_ sheetHeight: CGFloat, enabled: Set<ExpressiveSheetValue>? = nil) -> Geometry.Anchors {
        Geometry.anchors(fullHeight: 874, sheetHeight: sheetHeight, enabled: enabled ?? all)
    }

    // MARK: Over the page

    func testATallSheetOpensHalfWay() {
        XCTAssertEqual(anchors(874), [.hidden: 874, .partiallyExpanded: 437, .expanded: 0])
        XCTAssertEqual(anchors(600), [.hidden: 874, .partiallyExpanded: 437, .expanded: 274])
    }

    func testAShortSheetOpensAsFarAsItReaches() {
        XCTAssertEqual(anchors(200), [.hidden: 874, .partiallyExpanded: 674, .expanded: 674])
    }

    func testASheetTallerThanTheScreenStopsAtTheTop() {
        XCTAssertEqual(anchors(2000).position(of: .expanded), 0)
    }

    func testAnEmptySheetHasNothingToExpand() {
        XCTAssertFalse(anchors(0).contains(.expanded))
        XCTAssertEqual(anchors(0, enabled: [.hidden, .expanded]), [.hidden: 874])
    }

    func testWithoutPartiallyExpanded() {
        XCTAssertEqual(anchors(600, enabled: [.hidden, .expanded]), [.hidden: 874, .expanded: 274])
    }

    func testWhereASheetGoesWhenItsHeightChanges() {
        // Half open, it stays half open.
        XCTAssertEqual(Geometry.target(.partiallyExpanded, from: anchors(600), to: anchors(700)), .partiallyExpanded)
        // Short, it was showing everything and goes on showing everything.
        XCTAssertEqual(Geometry.target(.partiallyExpanded, from: anchors(200), to: anchors(700)), .expanded)
        XCTAssertEqual(Geometry.target(.expanded, from: anchors(700), to: anchors(200)), .expanded)
        XCTAssertEqual(Geometry.target(.expanded, from: anchors(700), to: anchors(0)), .hidden)
        XCTAssertEqual(Geometry.target(.hidden, from: anchors(200), to: anchors(700)), .hidden)
        // The first layout has nothing to compare with.
        XCTAssertEqual(Geometry.target(.partiallyExpanded, from: [:], to: anchors(200)), .partiallyExpanded)
    }

    func testAFlickNearTheFloorIsHeldBack() {
        XCTAssertEqual(Geometry.dampened(velocity: 2000, distanceToFloor: 125), 2000)
        XCTAssertEqual(Geometry.dampened(velocity: 2000, distanceToFloor: 62.5), 500)
        XCTAssertEqual(Geometry.dampened(velocity: 2000, distanceToFloor: 10), 125, "still a fling")
        XCTAssertEqual(Geometry.dampened(velocity: 100, distanceToFloor: 62.5), 25, "never was one")
        XCTAssertEqual(Geometry.dampened(velocity: 2000, distanceToFloor: -5), 125)
        XCTAssertEqual(Geometry.dampened(velocity: -2000, distanceToFloor: 10), -2000, "upwards")
        XCTAssertEqual(Geometry.dampened(velocity: 2000, distanceToFloor: nil), 2000, "no floor")
        XCTAssertEqual(Geometry.dampened(velocity: 20000, distanceToFloor: 800), 8000)
        XCTAssertEqual(Geometry.dampened(velocity: -20000, distanceToFloor: 800), -8000)
    }

    // MARK: In a scaffold

    private func scaffold(
        sheet: CGFloat, peek: CGFloat, enabled: Set<ExpressiveSheetValue> = [.partiallyExpanded, .expanded],
        first: Bool = false, partial: Bool = false
    ) -> Geometry.Anchors {
        Geometry.scaffoldAnchors(
            layoutHeight: 874, sheetHeight: sheet, peekHeight: peek, enabled: enabled,
            isFirstLayout: first, restsPartiallyExpanded: partial
        )
    }

    func testScaffoldAnchors() {
        XCTAssertEqual(scaffold(sheet: 600, peek: 256), [.partiallyExpanded: 618, .expanded: 274])
        XCTAssertEqual(
            scaffold(sheet: 600, peek: 256, enabled: all), [.partiallyExpanded: 618, .hidden: 874, .expanded: 274]
        )
    }

    func testASheetThatIsAllPeekIsExpanded() {
        let anchors = scaffold(sheet: 256, peek: 256)
        XCTAssertEqual(anchors, [.expanded: 618])
        XCTAssertEqual(Geometry.scaffoldTarget(.partiallyExpanded, in: anchors), .expanded)
    }

    func testNoPeekIsAWayOfHiding() {
        XCTAssertEqual(scaffold(sheet: 600, peek: 0), [.hidden: 874, .expanded: 274])
        XCTAssertEqual(
            scaffold(sheet: 600, peek: 0, first: true), [.partiallyExpanded: 874, .hidden: 874, .expanded: 274],
            "the peek height may still be on its way"
        )
        XCTAssertTrue(scaffold(sheet: 600, peek: 0, partial: true).contains(.partiallyExpanded))
    }

    func testAnEmptyScaffoldSheetHides() {
        let anchors = scaffold(sheet: 0, peek: 0)
        XCTAssertEqual(anchors, [.hidden: 874])
        XCTAssertEqual(Geometry.scaffoldTarget(.expanded, in: anchors), .hidden)
        XCTAssertEqual(Geometry.scaffoldTarget(.partiallyExpanded, in: anchors), .hidden)
    }
}

@MainActor
final class SheetStateTests: XCTestCase {
    private var clock: ManualClock!

    private func sheet(
        _ initial: ExpressiveSheetValue = .hidden,
        enabled: Set<ExpressiveSheetValue> = [.hidden, .partiallyExpanded, .expanded],
        height: CGFloat = 874,
        confirm: @escaping (ExpressiveSheetValue) -> Bool = { _ in true }
    ) -> ExpressiveSheetState {
        clock = ManualClock()
        let state = ExpressiveSheetState(
            initialValue: initial, enabledValues: enabled, confirmValueChange: confirm, clock: clock
        )
        lay(state, height: height)
        return state
    }

    private func lay(_ state: ExpressiveSheetState, height: CGFloat) {
        let anchors = ExpressiveSheetGeometry.anchors(
            fullHeight: 874, sheetHeight: height, enabled: state.enabledValues
        )
        state.update(
            anchors, target: ExpressiveSheetGeometry.target(state.targetValue, from: state.drag.anchors, to: anchors),
            animation: nil
        )
    }

    /// Lets a movement asked for in a task begin.
    private func settle() async {
        for _ in 0..<20 { await Task.yield() }
    }

    /// Starts a movement, winds the clock, and returns what the movement returned.
    private func run(_ movement: @escaping @MainActor () async -> Bool) async -> Bool {
        let task = Task { await movement() }
        await settle()
        clock.run()
        return await task.value
    }

    func testShowStopsHalfWayWhereItCan() async {
        let state = sheet()
        XCTAssertFalse(state.isVisible)
        let arrived = await run { await state.show() }
        XCTAssertTrue(arrived)
        XCTAssertEqual(state.currentValue, .partiallyExpanded)
        XCTAssertEqual(state.offset, 437)
        XCTAssertTrue(state.isVisible)

        let full = sheet(enabled: [.hidden, .expanded])
        _ = await run { await full.show() }
        XCTAssertEqual(full.currentValue, .expanded)
        XCTAssertFalse(full.hasPartiallyExpandedState)
    }

    func testThereAndBack() async {
        let state = sheet(.partiallyExpanded)
        _ = await run { await state.expand() }
        XCTAssertEqual(state.offset, 0)
        _ = await run { await state.partialExpand() }
        XCTAssertEqual(state.currentValue, .partiallyExpanded)
        _ = await run { await state.hide() }
        XCTAssertEqual(state.offset, 874)
        XCTAssertFalse(state.isVisible)
    }

    func testARefusalMovesNothing() async {
        let state = sheet(.expanded, confirm: { $0 != .hidden })
        let hidden = await state.hide()
        XCTAssertFalse(hidden)
        XCTAssertEqual(state.currentValue, .expanded)
        XCTAssertFalse(clock.isRunning)
    }

    /// Dragging one that will not go lets it move under the finger and brings it back after.
    func testARefusedDragComesBack() {
        let state = sheet(.partiallyExpanded, enabled: [.hidden, .partiallyExpanded, .expanded], confirm: { $0 != .hidden })
        state.drag.hold()
        state.drag.drag(by: 300)
        XCTAssertEqual(state.offset, 737)
        XCTAssertTrue(state.isVisible)
        state.release(velocity: 2000, dampens: true)
        clock.run()
        XCTAssertEqual(state.offset, 437)
        XCTAssertEqual(state.currentValue, .partiallyExpanded)
    }

    func testAThrowTakesItToTheNextPosition() {
        let state = sheet(.partiallyExpanded)
        state.drag.hold()
        state.drag.drag(by: -20)
        state.release(velocity: -900, dampens: true)
        clock.run()
        XCTAssertEqual(state.currentValue, .expanded)
        state.drag.hold()
        state.drag.drag(by: 20)
        state.release(velocity: 6000, dampens: true)
        clock.run()
        XCTAssertEqual(state.currentValue, .partiallyExpanded, "one at a time, however hard the throw")
    }

    func testASlowDragHasToHaveComeAsFarAsItWasTold() {
        for (threshold, distance, value) in [
            (56, -55, ExpressiveSheetValue.partiallyExpanded), (56, -57, .expanded), (200, -190, .partiallyExpanded),
            (200, -210, .expanded)
        ] as [(CGFloat, CGFloat, ExpressiveSheetValue)] {
            clock = ManualClock()
            let state = ExpressiveSheetState(
                initialValue: .partiallyExpanded, enabledValues: [.hidden, .partiallyExpanded, .expanded],
                positionalThreshold: threshold, confirmValueChange: { _ in true }, clock: clock
            )
            lay(state, height: 874)
            state.drag.hold()
            state.drag.drag(by: distance)
            state.release(velocity: -60, dampens: true)
            clock.run()
            XCTAssertEqual(state.currentValue, value, "\(distance) of \(threshold)")
        }
    }

    func testTheDragThatHidesItIsHeardOf() {
        let state = sheet(.partiallyExpanded)
        var arrivals: [ExpressiveSheetValue] = []
        state.drag.onArrive = { arrivals.append($0) }
        state.drag.hold()
        state.drag.drag(by: 100)
        state.release(velocity: 500, dampens: true)
        clock.run()
        XCTAssertEqual(arrivals, [.hidden])
    }

    /// Dismissed before it had arrived, when its current value was hidden all along.
    func testSoIsBeingSentBackOnTheWayIn() async {
        let state = sheet()
        var arrivals: [ExpressiveSheetValue] = []
        state.drag.onArrive = { arrivals.append($0) }
        let showing = Task { await state.show() }
        await settle()
        clock.run(for: 0.1)
        XCTAssertEqual(state.currentValue, .hidden)
        XCTAssertEqual(state.targetValue, .partiallyExpanded)
        _ = await run { await state.hide() }
        let shown = await showing.value
        XCTAssertFalse(shown)
        XCTAssertEqual(arrivals, [.hidden])
    }

    func testGrowingContentCarriesTheSheetUp() {
        let state = sheet(.partiallyExpanded, height: 200)
        XCTAssertEqual(state.offset, 674)
        lay(state, height: 300)
        XCTAssertEqual(state.offset, 574)
        XCTAssertEqual(state.currentValue, .expanded, "it was showing all of itself")
        lay(state, height: 1200)
        XCTAssertEqual(state.offset, 0)
    }

    func testItArrivesOnlyOnceThereIsSomewhereToGo() async {
        clock = ManualClock()
        let state = ExpressiveSheetState(
            initialValue: .hidden, enabledValues: [.hidden, .partiallyExpanded, .expanded],
            confirmValueChange: { _ in true }, clock: clock
        )
        state.arrive()
        await settle()
        XCTAssertFalse(clock.isRunning)
        lay(state, height: 874)
        await settle()
        XCTAssertEqual(state.offset, 874)
        clock.run()
        XCTAssertEqual(state.currentValue, .partiallyExpanded)
    }

    func testBeingTakenAwayIsNotAQuestion() {
        let state = sheet(.expanded, confirm: { $0 != .hidden })
        state.leave()
        clock.run()
        XCTAssertEqual(state.offset, 874)
        state.reset()
        XCTAssertEqual(state.currentValue, .hidden)
    }

    func testBackGoesToHalfFirst() async {
        let state = sheet(.expanded)
        state.back()
        await settle()
        clock.run()
        XCTAssertEqual(state.currentValue, .partiallyExpanded)
        state.back()
        await settle()
        clock.run()
        XCTAssertEqual(state.currentValue, .hidden)
    }

    /// The gap a spring opens under the sheet, which the surface is made longer by.
    func testOverflowIsOnlyPastTheLastAnchor() async {
        let state = sheet(.partiallyExpanded, height: 600)
        var most: CGFloat = 0
        let expanding = Task { await state.expand() }
        await settle()
        for _ in 0..<60 {
            clock.run(for: 0.009)
            most = max(most, state.position.overflow)
        }
        clock.run()
        _ = await expanding.value
        XCTAssertGreaterThan(most, 1)
        XCTAssertLessThan(most, 5)
        XCTAssertEqual(state.position.overflow, 0)
    }
}

final class DragHandleTests: XCTestCase {
    func testADragWinsOverThePressItBeganWith() {
        XCTAssertEqual(ExpressiveDragHandleState(isPressed: false, isDragged: false), .resting)
        XCTAssertEqual(ExpressiveDragHandleState(isPressed: true, isDragged: false), .pressed)
        XCTAssertEqual(ExpressiveDragHandleState(isPressed: true, isDragged: true), .dragged)
        XCTAssertEqual(ExpressiveDragHandleState(isPressed: false, isDragged: true), .dragged)
    }

    func testEachStateHasItsOwn() {
        let sizes = ExpressiveDragHandleSizes(draggedSize: CGSize(width: 20, height: 60))
        XCTAssertEqual(sizes.size(in: .resting), CGSize(width: 4, height: 48))
        XCTAssertEqual(sizes.size(in: .pressed), CGSize(width: 12, height: 52))
        XCTAssertEqual(sizes.size(in: .dragged), CGSize(width: 20, height: 60))

        let colors = ExpressiveDragHandleColors(pressedColor: .red)
        XCTAssertEqual(colors.color(in: .resting, scheme: .baselineLight), ExpressiveColors.baselineLight.outline)
        XCTAssertEqual(colors.color(in: .pressed, scheme: .baselineLight), .red)
        XCTAssertEqual(colors.color(in: .dragged, scheme: .baselineLight), ExpressiveColors.baselineLight.onSurface)

        let shapes = ExpressiveDragHandleShapes()
        let corners = ExpressiveCornerScale()
        XCTAssertEqual(shapes.shape(in: .resting, corners: corners), ExpressiveCornerShape(.full))
        XCTAssertEqual(shapes.shape(in: .dragged, corners: corners), ExpressiveCornerShape(12))
    }
}

final class AnimatedChangeTests: XCTestCase {
    /// Only a change made with an animation counts, so that the next one without does not repeat it.
    func testOnlyAnimatedChangesCount() {
        var change = ExpressiveAnimatedChange()
        change.note(Transaction())
        XCTAssertEqual(change.count, 0)
        change.note(Transaction(animation: .default))
        XCTAssertEqual(change.count, 1)
        change.note(Transaction())
        XCTAssertEqual(change.count, 1)
        XCTAssertEqual(change.animation, .default)
        var still = Transaction(animation: .default)
        still.disablesAnimations = true
        change.note(still)
        XCTAssertEqual(change.count, 1)
    }
}

#if canImport(AppKit)
private final class Heights: @unchecked Sendable {
    var seen: Set<CGFloat> = []
}

/// Notes every height on the way when the change is animated.
private struct HeightProbe: Shape {
    var height: CGFloat
    let heights: Heights
    var animatableData: CGFloat {
        get { height }
        set { height = newValue }
    }

    func path(in rect: CGRect) -> Path {
        heights.seen.insert(height)
        return Path(rect)
    }
}

/// A presented sheet whose content belongs to the page, in a window off the edge of the screen.
@MainActor
final class PresentedSheetTests: XCTestCase {
    private final class Model: ObservableObject {
        @Published var isPresented = true
        @Published var height: CGFloat = 100
    }

    private struct Page: View {
        @ObservedObject var model: Model
        let sheet: ExpressiveSheetState
        let heights: Heights

        var body: some View {
            Color.clear.expressiveBottomSheet(isPresented: $model.isPresented, state: sheet) {
                HeightProbe(height: model.height, heights: heights).fill(.red).frame(height: model.height)
            }
        }
    }

    private func wait(_ seconds: TimeInterval, until isDone: () -> Bool = { false }) {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end, !isDone() { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
    }

    /// A page can be made long before it is shown: the next one in a pager, or the first of an app
    /// that is slow to start.
    func testAPageThatIsShownLateStillPresents() {
        let model = Model()
        let sheet = ExpressiveSheetState()
        let host = NSHostingView(
            rootView: Page(model: model, sheet: sheet, heights: Heights()).frame(width: 400, height: 800)
        )
        host.frame = CGRect(x: 0, y: 0, width: 400, height: 800)
        host.layoutSubtreeIfNeeded()
        wait(3.5)
        let window = offScreenWindow(host)
        defer { window.close() }
        wait(4) { sheet.currentValue == .partiallyExpanded }
        XCTAssertEqual(sheet.currentValue, .partiallyExpanded)
    }

    private func offScreenWindow(_ content: NSView) -> NSWindow {
        let window = NSWindow(
            contentRect: CGRect(x: -5000, y: -5000, width: 400, height: 800),
            styleMask: [.borderless], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = content
        window.orderFrontRegardless()
        return window
    }

    func testItComesAndGoesAndCarriesThePagesAnimations() {
        let model = Model()
        let sheet = ExpressiveSheetState()
        let heights = Heights()
        let window = offScreenWindow(
            NSHostingView(rootView: Page(model: model, sheet: sheet, heights: heights).frame(width: 400, height: 800))
        )
        defer { window.close() }

        wait(4) { sheet.currentValue == .partiallyExpanded }
        XCTAssertEqual(sheet.currentValue, .partiallyExpanded)
        XCTAssertEqual(sheet.offset, 800 - 148)

        heights.seen = []
        model.height = 200
        wait(0.3)
        XCTAssertEqual(heights.seen, [200], "a change without an animation is there at once")
        XCTAssertEqual(sheet.offset, 800 - 248)

        heights.seen = []
        withAnimation(.linear(duration: 0.2)) { model.height = 300 }
        wait(0.5)
        XCTAssertTrue(heights.seen.contains { $0 > 200 && $0 < 300 }, "and one with goes through the heights between")

        // Away and back again, more than once.
        for _ in 0..<2 {
            model.isPresented = false
            wait(4) { sheet.currentValue == .hidden && window.childWindows?.isEmpty != false }
            XCTAssertEqual(sheet.currentValue, .hidden)
            model.isPresented = true
            wait(4) { sheet.currentValue != .hidden }
            XCTAssertTrue(sheet.isVisible)
        }
        // And by itself, which the page hears of.
        Task { await sheet.hide() }
        wait(4) { !model.isPresented }
        XCTAssertFalse(model.isPresented)
    }
}
#endif

#if canImport(AppKit)
/// Where a scaffold puts its parts on a screen with a status bar and a home indicator.
@MainActor
final class BottomSheetScaffoldLayoutTests: XCTestCase {
    private func scaffold(
        _ state: ExpressiveSheetState, sheetHeight: CGFloat = 700, topBar: CGFloat? = nil,
        direction: LayoutDirection = .leftToRight, width: CGFloat = 402
    ) -> FrameLog {
        layOut(in: CGSize(width: width, height: 874), direction: direction) { log in
            ExpressiveBottomSheetScaffold(state: state, peekHeight: 256) {
                Color.clear.logFrame("page", to: log)
            } sheet: {
                Color.clear.frame(height: sheetHeight - 48).logFrame("sheet", to: log)
            } topBar: {
                if let topBar { Color.clear.frame(height: topBar).logFrame("bar", to: log) }
            } snackbar: {
                Color.clear.frame(width: 100, height: 48).logFrame("snackbar", to: log)
            }
            .safeAreaInset(edge: .top, spacing: 0) { Color.clear.frame(height: 62) }
            .safeAreaInset(edge: .bottom, spacing: 0) { Color.clear.frame(height: 34) }
        }
    }

    private func state(_ value: ExpressiveSheetValue) -> ExpressiveSheetState {
        ExpressiveSheetState(initialValue: value, enabledValues: [.hidden, .partiallyExpanded, .expanded])
    }

    func testThePageStopsAtThePeek() {
        let log = scaffold(state(.partiallyExpanded))
        XCTAssertEqual(log["page"], CGRect(x: 0, y: 62, width: 402, height: 874 - 256 - 62))
        XCTAssertEqual(log["sheet"].minY, 874 - 256 + 48, "under the handle")
        XCTAssertEqual(log["snackbar"], CGRect(x: 151, y: 874 - 256 - 48, width: 100, height: 48))
    }

    func testTheTopBarTakesItsHeightFromThePage() {
        let log = scaffold(state(.partiallyExpanded), topBar: 64)
        XCTAssertEqual(log["bar"], CGRect(x: 0, y: 62, width: 402, height: 64))
        XCTAssertEqual(log["page"], CGRect(x: 0, y: 126, width: 402, height: 874 - 256 - 126))
    }

    func testASnackbarLeavesASheetThatIsNotHalfOpen() {
        for value in [ExpressiveSheetValue.expanded, .hidden] {
            XCTAssertEqual(scaffold(state(value))["snackbar"].maxY, 874 - 34)
        }
    }

    /// Compose lays a sheet's content out in a `Column`.
    func testNarrowContentIsAgainstTheLeadingEdge() {
        for (direction, x) in [(LayoutDirection.leftToRight, 0), (.rightToLeft, 302)] as [(LayoutDirection, CGFloat)] {
            let log = layOut(in: CGSize(width: 402, height: 874), direction: direction) { log in
                ExpressiveBottomSheetScaffold {
                    Color.clear
                } sheet: {
                    Color.clear.frame(width: 100, height: 300).logFrame("sheet", to: log)
                }
            }
            XCTAssertEqual(log["sheet"].minX, x)
        }
    }

    func testASheetThatDoesNotFitStopsAtTheTop() {
        let state = state(.expanded)
        _ = scaffold(state, sheetHeight: 2000)
        XCTAssertEqual(state.offset, 0)
    }

    func testAPeekThatIsNoHeightIsNone() {
        for peek in [-20, CGFloat.nan] {
            let state = ExpressiveSheetState(initialValue: .partiallyExpanded)
            _ = layOut(in: CGSize(width: 402, height: 874)) { _ in
                ExpressiveBottomSheetScaffold(state: state, peekHeight: peek) { Color.clear } sheet: { Color.red.frame(height: 300) }
            }
            XCTAssertEqual(state.offset, 874)
        }
    }

    func testAWideScreenHasTheSheetInTheMiddle() {
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let log = scaffold(state(.expanded), direction: direction, width: 1000)
            XCTAssertEqual(log["sheet"].minX, 180)
            XCTAssertEqual(log["sheet"].width, 640)
            XCTAssertEqual(log["page"].width, 1000)
        }
    }
}

/// A sheet that is part of the page, which has no window of its own to hear the key.
@MainActor
final class BottomSheetInPlaceTests: XCTestCase {
    private func sheet(_ state: ExpressiveSheetState, dismissesOnEscape: Bool = true) -> NSWindow {
        offscreenWindow(
            ExpressiveBottomSheet(state: state, dismissesOnEscape: dismissesOnEscape) { Color.clear },
            size: CGSize(width: 402, height: 874)
        )
    }

    func testEscapeTakesItAway() throws {
        let state = ExpressiveSheetState(initialValue: .partiallyExpanded)
        let window = sheet(state)
        defer { window.close() }
        try window.pressEscape()
        XCTAssertEqual(state.currentValue, .hidden)
    }

    func testUnlessItIsToldNotTo() throws {
        let state = ExpressiveSheetState(initialValue: .partiallyExpanded)
        let window = sheet(state, dismissesOnEscape: false)
        defer { window.close() }
        try window.pressEscape()
        XCTAssertEqual(state.currentValue, .partiallyExpanded)
    }
}

/// The handle notices being held without keeping the drag that is on it from the page.
@MainActor
final class DragHandleGestureTests: XCTestCase {
    private final class Pane: ObservableObject {
        @Published var width: CGFloat = 100
    }

    private struct Page: View {
        @ObservedObject var pane: Pane

        var body: some View {
            ExpressiveVerticalDragHandle()
                .gesture(DragGesture(coordinateSpace: .global).onChanged { pane.width = 100 + $0.translation.width })
                .frame(width: 400, height: 200)
        }
    }

    func testThePagesDragGetsThrough() throws {
        let pane = Pane()
        let window = NSWindow(
            contentRect: CGRect(x: -5000, y: -5000, width: 400, height: 200),
            styleMask: [.borderless], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: Page(pane: pane))
        window.contentView = host
        window.orderFrontRegardless()
        defer { window.close() }

        func wait(_ seconds: TimeInterval) { RunLoop.main.run(until: Date().addingTimeInterval(seconds)) }
        func send(_ type: NSEvent.EventType, x: CGFloat) throws {
            window.sendEvent(
                try XCTUnwrap(
                    NSEvent.mouseEvent(
                        with: type, location: CGPoint(x: x, y: 100), modifierFlags: [],
                        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                        context: nil, eventNumber: 0, clickCount: 1, pressure: 1
                    )
                )
            )
            wait(0.03)
        }
        /// How many points across the middle of the window are drawn on.
        func handleWidth() throws -> CGFloat {
            let image = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: image)
            let row = image.pixelsHigh / 2
            let drawn = (0..<image.pixelsWide).filter { (image.colorAt(x: $0, y: row)?.alphaComponent ?? 0) > 0.5 }
            return CGFloat(drawn.count) * 400 / CGFloat(image.pixelsWide)
        }

        wait(0.3)
        XCTAssertEqual(try handleWidth(), 4)
        try send(.leftMouseDown, x: 200)
        wait(0.2)
        XCTAssertEqual(try handleWidth(), 12)
        for step in 1...10 { try send(.leftMouseDragged, x: 200 + CGFloat(step) * 6) }
        wait(0.2)
        XCTAssertEqual(pane.width, 160)
        try send(.leftMouseUp, x: 260)
        wait(0.2)
        XCTAssertEqual(try handleWidth(), 4)
    }
}
#endif
