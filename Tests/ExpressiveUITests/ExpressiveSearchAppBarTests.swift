#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveSearchAppBarTests: XCTestCase {
    private struct Bar: View {
        let log: FrameLog
        var hasIcons = true
        var query = ""

        var body: some View {
            ExpressiveSearchAppBar {
                ExpressiveSearchBar(text: .constant(query), isExpanded: .constant(false)) { EmptyView() }
                    .logFrame("bar", to: log)
            } navigationIcon: {
                if hasIcons {
                    Button {} label: { Image(systemName: "line.3.horizontal") }.logFrame("menu", to: log)
                }
            } actions: {
                if hasIcons {
                    Button {} label: { Image(systemName: "star") }.logFrame("first", to: log)
                    Button {} label: { Image(systemName: "person") }.logFrame("second", to: log)
                }
            }
            .logFrame("app bar", to: log)
        }
    }

    func testOnAPhoneTheBarHasWhatTheIconsLeave() {
        let log = layOut(in: CGSize(width: 402, height: 200)) { Bar(log: $0) }
        XCTAssertEqual(log["app bar"].size, CGSize(width: 402, height: 64))
        XCTAssertEqual(log["menu"].minX, 4)
        XCTAssertEqual(log["menu"].size, CGSize(width: 48, height: 48), "a button in the slot is an icon button")
        XCTAssertEqual(log["bar"].minX, 60)
        XCTAssertEqual(log["bar"].size, CGSize(width: 402 - 60 - 108, height: 56))
        XCTAssertEqual(log["second"].minX, log["first"].maxX)
        XCTAssertEqual(log["second"].maxX, 398)
    }

    func testARightToLeftBarIsTheOtherWayRound() {
        let log = layOut(in: CGSize(width: 402, height: 200), direction: .rightToLeft) { Bar(log: $0) }
        XCTAssertEqual(log["menu"].maxX, 398)
        XCTAssertEqual(log["bar"].maxX, 342)
        XCTAssertEqual(log["second"].minX, 4)
    }

    func testOnATabletTheBarIsAsWideAsItNeedsInTheMiddle() {
        let log = layOut(in: CGSize(width: 1000, height: 200)) { Bar(log: $0, hasIcons: false) }
        XCTAssertEqual(log["bar"], CGRect(x: 320, y: log["bar"].minY, width: 360, height: 56))
        let long = layOut(in: CGSize(width: 1000, height: 200)) {
            Bar(log: $0, hasIcons: false, query: String(repeating: "word ", count: 12))
        }
        XCTAssertGreaterThan(long["bar"].width, 400)
        XCTAssertLessThan(long["bar"].width, 720)
        XCTAssertEqual(long["bar"].midX, 500, accuracy: 0.5)
    }

    // MARK: What the bar does as the page scrolls

    /// A page of 1000 to scroll, under a bar of 100.
    private func follower(_ bar: ExpressiveSearchBarScrollBehavior, height: CGFloat = 100) -> ExpressiveScrollFollower {
        let follower = ExpressiveScrollFollower()
        follower.update(to: geometry(at: 0))
        follower.move = { [unowned follower] offset in
            follower.update(to: ExpressiveScrollGeometry(offset: offset, start: -100, end: 900))
        }
        follower.connect(bar)
        bar.measure(height)
        return follower
    }

    private func geometry(at distance: CGFloat) -> ExpressiveScrollGeometry {
        ExpressiveScrollGeometry(offset: distance - 100, start: -100, end: 900)
    }

    private func scroll(_ follower: ExpressiveScrollFollower, through distances: CGFloat...) {
        follower.beginDrag()
        distances.forEach { follower.scroll(to: geometry(at: $0)) }
    }

    func testTheBarGoesWithTheContentAndComesBackFromAnywhere() {
        let bar = ExpressiveSearchBarScrollBehavior()
        let page = follower(bar)
        scroll(page, through: 30)
        XCTAssertEqual(bar.offset, -30)
        scroll(page, through: 500)
        XCTAssertEqual(bar.offset, -100)
        scroll(page, through: 460)
        XCTAssertEqual(bar.offset, -60)
        scroll(page, through: 300)
        XCTAssertEqual(bar.offset, 0)
    }

    /// There is nothing over the first line of the content but the bar.
    func testAPageThatScrollsByItselfLeavesTheBarAndNoHole() {
        let bar = ExpressiveSearchBarScrollBehavior()
        let page = follower(bar)
        page.update(to: geometry(at: 500))
        XCTAssertEqual(bar.offset, 0)
        XCTAssertTrue(bar.isOverlapping)
        scroll(page, through: 700)
        XCTAssertEqual(bar.offset, -100)
        page.endDrag(velocity: 0)
        page.rest()
        page.update(to: geometry(at: 40))
        XCTAssertEqual(bar.offset, -40)
        XCTAssertFalse(bar.isOverlapping)
    }

    func testTheColoursChangeOnceTheContentIsUnderTheBar() {
        let bar = ExpressiveSearchBarScrollBehavior()
        let page = follower(bar)
        XCTAssertFalse(bar.isOverlapping)
        scroll(page, through: 100)
        XCTAssertFalse(bar.isOverlapping, "the bar went up just as far")
        scroll(page, through: 101)
        XCTAssertFalse(bar.isOverlapping)
        scroll(page, through: 102)
        XCTAssertTrue(bar.isOverlapping)
        scroll(page, through: 500, 480)
        XCTAssertTrue(bar.isOverlapping)
    }

    func testTheBarTakesTheContentAlongWhenItIsDragged() {
        let bar = ExpressiveSearchBarScrollBehavior()
        let page = follower(bar)
        XCTAssertEqual(bar.drag(by: -40), -40)
        XCTAssertEqual(page.geometry.distance, 40)
        XCTAssertEqual(bar.drag(by: 100), 40, "it has no more room than that")
        XCTAssertEqual(page.geometry.distance, 0)
        XCTAssertFalse(bar.isOverlapping)
    }

    func testABarThatStopsFollowingIsAllThere() {
        let bar = ExpressiveSearchBarScrollBehavior()
        let page = follower(bar)
        scroll(page, through: 500)
        bar.isEnabled = false
        XCTAssertEqual(bar.offset, 0)
        XCTAssertFalse(bar.isOverlapping)
        scroll(page, through: 700)
        XCTAssertEqual(bar.offset, 0)
        XCTAssertEqual(bar.takesAtMost, 0)
    }

    func testABarThatIsGoneStaysGoneAtAnotherHeight() {
        let bar = ExpressiveSearchBarScrollBehavior()
        let page = follower(bar)
        scroll(page, through: 500)
        bar.measure(140)
        XCTAssertEqual(bar.offset, -140)
        bar.measure(.nan)
        XCTAssertEqual(bar.offset, 0)
        XCTAssertEqual(bar.limit, 0)
    }

    // MARK: Over a page that scrolls

    private struct Page: View {
        let log: FrameLog
        var scrollsAway = true
        var height: CGFloat = 3000

        var body: some View {
            ScrollView {
                Color.blue.frame(height: height).logFrame("content", to: log)
            }
            .expressiveSearchAppBar(scrollsAway: scrollsAway) { Bar(log: log) }
        }
    }

    private func scrollView(in window: NSWindow) throws -> NSScrollView {
        func search(_ view: NSView) -> NSScrollView? {
            view as? NSScrollView ?? view.subviews.lazy.compactMap(search).first
        }
        return try XCTUnwrap(window.contentView.flatMap(search))
    }

    /// As a trackpad does it.
    private func scroll(_ view: NSScrollView, by distances: [CGFloat]) {
        NotificationCenter.default.post(name: NSScrollView.willStartLiveScrollNotification, object: view)
        for distance in distances {
            view.contentView.scroll(to: CGPoint(x: 0, y: view.contentView.bounds.minY + distance))
            settle(0.02)
        }
        NotificationCenter.default.post(name: NSScrollView.didEndLiveScrollNotification, object: view)
    }

    func testTheBarGoesWithThePageAndSettles() throws {
        let log = FrameLog()
        let window = offscreenWindow(Page(log: log), size: CGSize(width: 402, height: 500))
        defer { window.close() }
        settle(0.1)
        let view = try scrollView(in: window)
        XCTAssertEqual(log["app bar"].minY, 0)
        XCTAssertEqual(log["content"].minY, 64, "the page starts under the bar")

        scroll(view, by: [10, 10])
        XCTAssertEqual(log["app bar"].minY, -20, accuracy: 0.5)
        XCTAssertEqual(log["content"].minY, 44, accuracy: 0.5)
        settle(0.5)
        XCTAssertEqual(log["app bar"].minY, 0, accuracy: 0.5, "less than half gone comes back")
        XCTAssertEqual(log["content"].minY, 64, accuracy: 0.5, "with the page")

        scroll(view, by: [20, 20])
        settle(0.5)
        XCTAssertEqual(log["app bar"].minY, -64, accuracy: 0.5, "more than half gone goes")
        XCTAssertEqual(log["content"].minY, 0, accuracy: 0.5)

        scroll(view, by: [400, -64])
        settle(0.2)
        XCTAssertEqual(log["app bar"].minY, 0, accuracy: 0.5, "and it is back from anywhere")
    }

    /// Compose's bar goes whether or not the page has anywhere to go.
    func testTheBarGoesOverAShortPageToo() throws {
        let log = FrameLog()
        let window = offscreenWindow(Page(log: log, height: 300), size: CGSize(width: 402, height: 500))
        defer { window.close() }
        settle(0.2)
        XCTAssertEqual(log["content"].minY, 64)
        scroll(try scrollView(in: window), by: [40, 24])
        settle(0.5)
        XCTAssertEqual(log["app bar"].minY, -64, accuracy: 0.5)
        XCTAssertEqual(log["content"].minY, 0, accuracy: 0.5)
    }

    func testABarThatStaysStays() throws {
        let log = FrameLog()
        let window = offscreenWindow(Page(log: log, scrollsAway: false), size: CGSize(width: 402, height: 500))
        defer { window.close() }
        settle(0.1)
        scroll(try scrollView(in: window), by: [200])
        settle(0.1)
        XCTAssertEqual(log["app bar"].minY, 0)
        XCTAssertEqual(log["content"].minY, -136, accuracy: 0.5)
    }
}
#endif
