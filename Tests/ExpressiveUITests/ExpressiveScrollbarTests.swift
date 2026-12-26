import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveScrollbarTests: XCTestCase {
    private func thumb(
        offset: CGFloat = 0, content: CGFloat, viewport: CGFloat, track: CGFloat? = nil,
        minLength: CGFloat = 24, maxFraction: CGFloat = 0.9
    ) -> (offset: CGFloat, length: CGFloat)? {
        ExpressiveScrollMetrics(offset: offset, contentLength: content, viewportLength: viewport)
            .thumb(inTrackOf: track ?? viewport, minLength: minLength, maxLengthFraction: maxFraction)
    }

    // MARK: - Length

    func testTheThumbIsToTheTrackAsTheViewportIsToTheContent() {
        XCTAssertEqual(thumb(content: 1000, viewport: 200)?.length, 40)
        XCTAssertEqual(thumb(content: 1000, viewport: 200, track: 100, minLength: 0)?.length, 20)
    }

    func testTheThumbHasALeastAndAGreatestLength() {
        XCTAssertEqual(thumb(content: 100_000, viewport: 200)?.length, 24)
        XCTAssertEqual(thumb(content: 201, viewport: 200)?.length, 180)
    }

    func testThereIsNoThumbWhenTheContentFits() {
        XCTAssertNil(thumb(content: 200, viewport: 200))
        XCTAssertNil(thumb(content: 100, viewport: 200))
        XCTAssertNil(thumb(content: 0, viewport: 0))
    }

    func testThereIsNoThumbInATrackShorterThanOne() {
        XCTAssertNil(thumb(content: 1000, viewport: 20))
        XCTAssertNil(thumb(content: 1000, viewport: 200, track: -4, minLength: 0))
    }

    /// Nine tenths of this track is less than the least length. The least wins, where Compose throws.
    func testTheLeastLengthWinsOverTheGreatest() {
        XCTAssertEqual(thumb(content: 1000, viewport: 25)?.length, 24)
        XCTAssertEqual(thumb(content: 300, viewport: 200, maxFraction: -1)?.length, 24)
        XCTAssertEqual(thumb(content: 201, viewport: 200, maxFraction: 7)?.length ?? 0, 199, accuracy: 0.01)
    }

    func testMeasurementsThatAreNotNumbersDrawNothing() {
        XCTAssertNil(thumb(content: .nan, viewport: 200))
        XCTAssertNil(thumb(content: 1000, viewport: .nan))
    }

    // MARK: - Offset

    func testTheThumbReachesBothEndsOfTheTrack() {
        XCTAssertEqual(thumb(offset: 0, content: 1000, viewport: 200)?.offset, 0)
        XCTAssertEqual(thumb(offset: 400, content: 1000, viewport: 200)?.offset, 80)
        XCTAssertEqual(thumb(offset: 800, content: 1000, viewport: 200)?.offset, 160)
    }

    func testAPullPastTheEndLeavesTheThumbAtTheEnd() {
        XCTAssertEqual(thumb(offset: -60, content: 1000, viewport: 200)?.offset, 0)
        XCTAssertEqual(thumb(offset: 900, content: 1000, viewport: 200)?.offset, 160)
    }

    // MARK: - From a scroll view

    private func metrics(
        _ axis: Axis, isRightToLeft: Bool = false, offset: CGPoint, insets: EdgeInsets = .init()
    ) -> ExpressiveScrollMetrics {
        ExpressiveScrollMetrics(
            axis: axis, isRightToLeft: isRightToLeft, offset: offset,
            content: CGSize(width: 1000, height: 2000), visible: CGSize(width: 200, height: 400), insets: insets
        )
    }

    /// A scroll view under a bar rests at minus the bar's height.
    func testInsetsAreNotScrolling() {
        let read = metrics(
            .vertical, offset: CGPoint(x: 0, y: -50), insets: EdgeInsets(top: 50, leading: 0, bottom: 30, trailing: 0)
        )
        XCTAssertEqual(read, ExpressiveScrollMetrics(offset: 0, contentLength: 2000, viewportLength: 320))
    }

    func testAcrossIsCountedFromTheLeadingEdge() {
        XCTAssertEqual(metrics(.horizontal, offset: .zero).offset, 0)
        // Arabic starts at the far right, which a scroll view calls its greatest offset.
        XCTAssertEqual(metrics(.horizontal, isRightToLeft: true, offset: CGPoint(x: 800, y: 0)).offset, 0)
        XCTAssertEqual(metrics(.horizontal, isRightToLeft: true, offset: .zero).offset, 800)
    }

    func testInsetsAcrossSwapSidesWithTheScript() {
        let insets = EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 10)
        XCTAssertEqual(metrics(.horizontal, offset: CGPoint(x: -20, y: 0), insets: insets).offset, 0)
        XCTAssertEqual(
            metrics(.horizontal, isRightToLeft: true, offset: CGPoint(x: 820, y: 0), insets: insets).offset, 0
        )
    }

    #if os(macOS)
    // MARK: - In a window

    /// Lays a scroll view out in a window that is never shown, and scrolls it.
    @MainActor private func scroll(_ content: some View, to offset: CGPoint) {
        let host = NSHostingView(rootView: content)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 200), styleMask: .borderless, backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = host
        func wait() { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.2)) }
        host.layoutSubtreeIfNeeded()
        wait()
        func scrollView(in view: NSView) -> NSScrollView? {
            (view as? NSScrollView) ?? view.subviews.lazy.compactMap(scrollView).first
        }
        guard let found = scrollView(in: host) else { return XCTFail("There is no scroll view.") }
        found.contentView.scroll(to: offset)
        found.reflectScrolledClipView(found.contentView)
        wait()
        window.close()
    }

    @MainActor private func read(
        _ axis: Axis, _ direction: LayoutDirection, watchingPlatformScrollView: Bool, scrollingTo offset: CGPoint,
        under bar: CGFloat = 0, between sides: (leading: CGFloat, trailing: CGFloat) = (0, 0)
    ) -> [ExpressiveScrollMetrics] {
        var readings: [ExpressiveScrollMetrics] = []
        scroll(
            ScrollView(axis == .vertical ? .vertical : .horizontal) {
                Color.red.frame(width: axis == .vertical ? 100 : 1000, height: axis == .vertical ? 1000 : 100)
            }
            .safeAreaInset(edge: .top, spacing: 0) { Color.green.frame(height: bar) }
            .safeAreaInset(edge: .leading, spacing: 0) { Color.green.frame(width: sides.leading) }
            .safeAreaInset(edge: .trailing, spacing: 0) { Color.green.frame(width: sides.trailing) }
            .modifier(ExpressiveScrollMetricsReader(axis: axis) { readings.append($0) })
            .environment(\.expressiveWatchesPlatformScrollView, watchingPlatformScrollView)
            .environment(\.layoutDirection, direction)
            .frame(width: 200, height: 200),
            to: offset
        )
        return readings
    }

    /// The wait is counted in nanoseconds, and this one does not fit.
    @MainActor func testABarCanWaitForEver() {
        scroll(
            ScrollView { Color.red.frame(height: 1000) }.expressiveScrollbar(fadeDelay: .infinity),
            to: CGPoint(x: 0, y: 300)
        )
    }

    @MainActor func testWhatLiesOverAScrollViewIsNotItsViewport() {
        for watching in [true, false] {
            let readings = read(
                .vertical, .leftToRight, watchingPlatformScrollView: watching, scrollingTo: CGPoint(x: 0, y: 300),
                under: 40
            )
            XCTAssertEqual(readings.last?.viewportLength, 160)
            XCTAssertEqual(readings.last?.contentLength, 1000)
        }
    }

    /// Two bars of different widths, one at each side, with the content at its start under them and
    /// then at its end.
    @MainActor func testWhatLiesAtTheSidesIsNotScrolling() {
        // From the left, a scroll view that starts at the right is at its end when it is at its start.
        let cases: [(LayoutDirection, start: CGFloat, end: CGFloat)] = [
            (.leftToRight, -20, 1000 - 200 + 50), (.rightToLeft, 1000 - 200 + 20, -50),
        ]
        for watching in [true, false] {
            for (direction, start, end) in cases {
                func offset(at x: CGFloat) -> CGFloat? {
                    read(
                        .horizontal, direction, watchingPlatformScrollView: watching, scrollingTo: CGPoint(x: x, y: 0),
                        between: (20, 50)
                    ).last?.offset
                }
                XCTAssertEqual(offset(at: start), 0)
                XCTAssertEqual(offset(at: end), 1000 - 130)
            }
        }
    }

    @MainActor func testTheOlderWayOfReadingAScrollViewSaysTheSame() throws {
        // Each is scrolled 300 from its leading edge.
        let cases: [(Axis, LayoutDirection, CGPoint)] = [
            (.vertical, .leftToRight, CGPoint(x: 0, y: 300)),
            (.horizontal, .leftToRight, CGPoint(x: 300, y: 0)),
            (.horizontal, .rightToLeft, CGPoint(x: 500, y: 0)),
        ]
        for (axis, direction, offset) in cases {
            let watched = read(axis, direction, watchingPlatformScrollView: true, scrollingTo: offset)
            XCTAssertEqual(watched.first, ExpressiveScrollMetrics(offset: 0, contentLength: 1000, viewportLength: 200))
            XCTAssertEqual(watched.last, ExpressiveScrollMetrics(offset: 300, contentLength: 1000, viewportLength: 200))
            guard #available(macOS 15, *) else { continue }
            let told = read(axis, direction, watchingPlatformScrollView: false, scrollingTo: offset)
            XCTAssertEqual(told.first, watched.first)
            XCTAssertEqual(told.last, watched.last)
        }
    }
    #endif
}
