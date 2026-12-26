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
