#if canImport(AppKit)
import AppKit
import SwiftUI
import XCTest
@testable import ExpressiveUI

/// The carousel in a window, for what only shows once SwiftUI is running it.
@MainActor
final class CarouselViewTests: XCTestCase {
    private struct Item: Identifiable { let id: Int }

    private final class Log {
        var evaluations = 0
        var widths: Set<CGFloat> = []
    }

    private func show(_ view: some View, width: CGFloat = 402) -> NSWindow {
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: width, height: 205),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: view.frame(height: 205))
        settle(window)
        return window
    }

    private func settle(_ window: NSWindow) {
        window.contentView?.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
    }

    private func drag(_ state: ExpressiveCarouselState, in window: NSWindow) {
        state.scroller.beginDrag()
        for _ in 0..<20 {
            state.scroller.drag(by: 2)
            settle(window)
        }
    }

    private func probe(in view: NSView?) -> CarouselScrollProbe? {
        if let probe = view as? CarouselScrollProbe { return probe }
        return view?.subviews.lazy.compactMap { self.probe(in: $0) }.first
    }

    /// Sends a wheel's events, one every hundredth of a second: points where it scrolls smoothly, and
    /// notches where it does not.
    private func turn(_ distances: [Int32], isSmooth: Bool = true, in window: NSWindow) throws {
        // SwiftUI puts it in when it gets to it, which on a busy machine is not at once.
        let deadline = Date(timeIntervalSinceNow: 3)
        while probe(in: window.contentView) == nil, Date() < deadline { settle(window) }
        let probe = try XCTUnwrap(probe(in: window.contentView))
        let start = ProcessInfo.processInfo.systemUptime
        for (index, distance) in distances.enumerated() {
            let event = try XCTUnwrap(CGEvent(
                scrollWheelEvent2Source: nil, units: isSmooth ? .pixel : .line, wheelCount: 2,
                wheel1: 0, wheel2: -distance, wheel3: 0
            ))
            event.timestamp = CGEventTimestamp((start + Double(index) * 0.01) * 1_000_000_000)
            let scroll = try XCTUnwrap(NSEvent(cgEvent: event))
            XCTAssertEqual(scroll.hasPreciseScrollingDeltas, isSmooth)
            XCTAssertTrue(scroll.phase.isEmpty && scroll.momentumPhase.isEmpty)
            probe.scrollWheel(with: scroll)
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.002))
        }
    }

    /// `MouseWheelScrollingLogic` adds up what comes until nothing has for `ScrollProgressTimeout`, and
    /// flings once. A wheel that scrolls smoothly sends many small events for one turn.
    func testOneTurnOfASmoothWheelIsOneItem() throws {
        let state = ExpressiveCarouselState(currentItem: 5)
        let window = show(ExpressiveCarousel((0..<20).map(Item.init), layout: .multiBrowse(), state: state) { _ in Color.red })
        let start = state.scroller.offset(in: state.scroller.metrics)
        /// There is no display link for a window that is not on a screen, so the frames are made here.
        func rest() {
            let end = Date(timeIntervalSinceNow: 1.2)
            while Date() < end {
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
                state.scroller.advance(to: CACurrentMediaTime())
            }
            XCTAssertFalse(state.scroller.isMoving)
        }

        try turn(Array(repeating: 6, count: 10), in: window)
        XCTAssertEqual(state.scroller.offset(in: state.scroller.metrics), start + 60, accuracy: 0.01, "it follows the wheel")
        XCTAssertTrue(state.scroller.isDragging)
        rest()
        XCTAssertEqual(state.currentItem, 6)

        try turn([-100], in: window)
        rest()
        XCTAssertEqual(state.currentItem, 5, "one event of its own is a turn too")

        try turn([1, 1], isSmooth: false, in: window)
        rest()
        XCTAssertEqual(state.currentItem, 7, "each notch is an item")
    }

    /// Only a finger stretches the row. The wheel stays with it until the turn is over, though there is
    /// nowhere to go, and then belongs to what is behind it.
    func testASmoothWheelStopsAtTheEnd() throws {
        let state = ExpressiveCarouselState()
        let window = show(ExpressiveCarousel((0..<20).map(Item.init), layout: .multiBrowse(), state: state) { _ in Color.red })
        try turn([20, -60, -60], in: window)
        XCTAssertEqual(state.scroller.offset(in: state.scroller.metrics), 0)
        XCTAssertEqual(state.scroller.pull, 0)
        XCTAssertTrue(state.scroller.isDragging)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.5))
        try turn([-60], in: window)
        XCTAssertFalse(state.scroller.isDragging)
    }

    /// A hand on the trackpad ends the turn of a wheel before its time. What would have ended it is not
    /// to end the next one.
    func testATurnThatWasCutShortLeavesTheNextOneAlone() throws {
        let state = ExpressiveCarouselState(currentItem: 5)
        let window = show(ExpressiveCarousel((0..<20).map(Item.init), layout: .multiBrowse(), state: state) { _ in Color.red })
        try turn([6], in: window)
        for phase in [NSEvent.Phase.mayBegin, .cancelled] {
            let event = try XCTUnwrap(CGEvent(
                scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: 0, wheel2: 0, wheel3: 0
            ))
            // `kCGScrollPhaseMayBegin` and `kCGScrollPhaseCancelled`.
            event.setIntegerValueField(.scrollWheelEventScrollPhase, value: phase == .mayBegin ? 128 : 8)
            let scroll = try XCTUnwrap(NSEvent(cgEvent: event))
            XCTAssertEqual(scroll.phase, phase)
            try XCTUnwrap(probe(in: window.contentView)).scrollWheel(with: scroll)
        }
        XCTAssertFalse(state.scroller.isDragging)

        for _ in 0..<40 {
            try turn([1], in: window)
            XCTAssertTrue(state.scroller.isDragging)
        }
    }

    /// Android does not compose an item again for scrolling it, and neither does this, unless the item
    /// asked to know how wide it is.
    func testItemsAreNotEvaluatedAgainForScrolling() {
        let items = (0..<20).map(Item.init)
        let state = ExpressiveCarouselState()
        let log = Log()
        let window = show(ExpressiveCarousel(items, layout: .multiBrowse(), state: state) { _ in
            let _ = log.evaluations += 1
            Color.red
        })
        let atRest = log.evaluations
        XCTAssertGreaterThan(atRest, 0)
        drag(state, in: window)
        XCTAssertEqual(state.scroller.offset(in: state.scroller.metrics), 40, accuracy: 0.01)
        XCTAssertEqual(log.evaluations, atRest)
    }

    func testAnItemThatReadsItsSizeIsToldEveryStep() {
        let items = (0..<20).map(Item.init)
        let state = ExpressiveCarouselState()
        let log = Log()
        let window = show(ExpressiveCarousel(items, layout: .multiBrowse(), state: state) { item, info in
            let _ = item.id == 0 ? { _ = log.widths.insert(info.size) }() : ()
            Color.red
        })
        drag(state, in: window)
        XCTAssertGreaterThan(log.widths.count, 15)
    }

    /// Dots under a carousel are animated from item to item, and the carousel is under the same animation.
    /// It is not for the items, which follow the finger.
    func testAnAnimationAroundItDoesNotHoldTheItemsBack() {
        struct Page: View {
            @ObservedObject var state: ExpressiveCarouselState
            let animation: Animation?

            var body: some View {
                ExpressiveCarousel((0..<20).map(Item.init), layout: .multiBrowse(), state: state) { _ in Color.red }
                    .animation(animation, value: state.currentItem)
            }
        }

        let edges = [nil, Animation.linear(duration: 30)].map { animation -> [Int] in
            let state = ExpressiveCarouselState()
            let window = show(Page(state: state, animation: animation))
            state.scroller.beginDrag()
            state.scroller.drag(by: 130)
            settle(window)
            settle(window)
            XCTAssertEqual(state.currentItem, 1)
            return self.edges(in: window)
        }
        XCTAssertGreaterThan(edges[0].count, 4)
        XCTAssertEqual(edges[0], edges[1])
    }

    /// Where the items begin and end along the middle of the carousel, as it is drawn. A `GeometryProxy`
    /// knows only where they are going.
    private func edges(in window: NSWindow) -> [Int] {
        guard let view = window.contentView, let picture = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return [] }
        view.cacheDisplay(in: view.bounds, to: picture)
        let isItem = (0..<picture.pixelsWide).map {
            (picture.colorAt(x: $0, y: picture.pixelsHigh / 2)?.redComponent ?? 0) > 0.5
        }
        return isItem.indices.dropFirst().filter { isItem[$0] != isItem[$0 - 1] }
    }

    /// The item that is asked for before there is anything to scroll is where it starts.
    func testItStartsAtTheItemItIsGiven() {
        let state = ExpressiveCarouselState(currentItem: 4)
        let window = show(ExpressiveCarousel((0..<20).map(Item.init), layout: .centeredHero(), state: state) { _ in Color.red })
        XCTAssertEqual(state.currentItem, 4)
        XCTAssertEqual(state.scroller.metrics.itemCount, 20)
        window.setContentSize(CGSize(width: 700, height: 205))
        settle(window)
        XCTAssertEqual(state.scroller.metrics.strategy.availableSpace, 700)
        XCTAssertEqual(state.scroller.position, CarouselPosition(item: 4))
        for width in [CGFloat(20), 5, 0, 402] {
            window.setContentSize(CGSize(width: width, height: 205))
            settle(window)
        }
        XCTAssertEqual(state.scroller.position, CarouselPosition(item: 4))
    }
}
#endif
