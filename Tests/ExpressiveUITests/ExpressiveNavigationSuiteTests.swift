import SwiftUI
import XCTest

@testable import ExpressiveUI

final class ExpressiveNavigationSuiteTests: XCTestCase {
    func testWhatAWindowGets() {
        func type(_ width: CGFloat, _ height: CGFloat) -> ExpressiveNavigationSuiteType {
            .standard(for: ExpressiveWindowSizeClass(CGSize(width: width, height: height)))
        }
        XCTAssertEqual(type(402, 874), .shortBarCompact)
        // Narrow comes before low.
        XCTAssertEqual(type(599, 400), .shortBarCompact)
        XCTAssertEqual(type(874, 402), .shortBarMedium)
        XCTAssertEqual(type(600, 480), .wideRailCollapsed)
        XCTAssertEqual(type(2000, 1400), .wideRailCollapsed)
    }

    private func geometry(
        _ side: ExpressiveNavigationSuiteType.Side?, _ progress: CGFloat
    ) -> ExpressiveNavigationSuiteGeometry {
        // A bar of 64 or a rail of 96, over 34 and 20 of safe area.
        ExpressiveNavigationSuiteGeometry(
            size: CGSize(width: 780, height: 800), insets: EdgeInsets(top: 60, leading: 20, bottom: 34, trailing: 0),
            side: side, thickness: side == .bottom ? 98 : 116, progress: progress
        )
    }

    func testThePageHasWhatTheBarLeaves() {
        XCTAssertEqual(geometry(.bottom, 1).taken, EdgeInsets(top: 0, leading: 0, bottom: 64, trailing: 0))
        XCTAssertEqual(geometry(.bottom, 1).offset, 0)
        XCTAssertEqual(geometry(.bottom, 0.5).taken.bottom, 15)
        XCTAssertEqual(geometry(.bottom, 0.5).offset, 49)
        // What is left of the bar is in the safe area.
        XCTAssertEqual(geometry(.bottom, 0.2).taken.bottom, 0)
        XCTAssertEqual(geometry(.bottom, 0).offset, 98)
        // A spring goes past where it is going.
        XCTAssertEqual(geometry(.bottom, -0.01).taken, EdgeInsets())
    }

    /// A keyboard of 336 goes over the bar of 98, and the page gives up nothing more for that.
    func testThePageEndsAtTheKeyboard() {
        for progress in [CGFloat(1), 0.5, 0] {
            let geometry = ExpressiveNavigationSuiteGeometry(
                size: CGSize(width: 402, height: 476), insets: EdgeInsets(top: 62, leading: 0, bottom: 336, trailing: 0),
                side: .bottom, thickness: 98, progress: progress
            )
            XCTAssertEqual(geometry.taken, EdgeInsets())
        }
    }

    func testThePageHasWhatTheRailLeaves() {
        XCTAssertEqual(geometry(.leading, 1).taken, EdgeInsets(top: 0, leading: 96, bottom: 0, trailing: 0))
        XCTAssertEqual(geometry(.leading, 0.5).taken.leading, 38)
        XCTAssertEqual(geometry(.leading, 0).taken, EdgeInsets())
        XCTAssertEqual(geometry(nil, 1).taken, EdgeInsets())
    }

    @MainActor
    func testTheStateSaysWhereItIsGoingAndWhenItIsThere() async {
        let state = ExpressiveNavigationSuiteState()
        XCTAssertEqual(state.currentValue, .visible)
        let hiding = Task { await state.hide() }
        try? await Task.sleep(nanoseconds: 30_000_000)
        XCTAssertEqual(state.targetValue, .hidden)
        XCTAssertEqual(state.currentValue, .visible)
        XCTAssertTrue(state.isAnimating)
        let hasArrived = await hiding.value
        XCTAssertTrue(hasArrived)
        XCTAssertEqual(state.currentValue, .hidden)
        XCTAssertFalse(state.isAnimating)
    }

    @MainActor
    func testSentBackOnTheWay() async {
        let state = ExpressiveNavigationSuiteState()
        let hiding = Task { await state.toggle() }
        try? await Task.sleep(nanoseconds: 30_000_000)
        let showing = Task { await state.toggle() }
        let hasGone = await hiding.value
        let hasComeBack = await showing.value
        XCTAssertFalse(hasGone)
        XCTAssertTrue(hasComeBack)
        XCTAssertEqual(state.currentValue, .visible)
    }

    @MainActor
    func testLessMotion() async {
        let state = ExpressiveNavigationSuiteState(initialValue: .hidden)
        state.isAnimated = false
        let hasArrived = await state.show()
        XCTAssertTrue(hasArrived)
        XCTAssertEqual(state.currentValue, .visible)
        state.snap(to: .hidden)
        XCTAssertEqual(state.targetValue, .hidden)
        XCTAssertFalse(state.isAnimating)
    }
}

#if os(macOS)
import AppKit

/// The scaffold in real windows, off the screen.
@MainActor
final class ExpressiveNavigationSuiteScaffoldTests: XCTestCase {
    private let frames = FrameLog()
    private let tabs = [
        ExpressiveNavigationBarItem(value: 0, systemImage: "tray", label: "Inbox"),
        ExpressiveNavigationBarItem(value: 1, systemImage: "star", label: "Starred"),
        ExpressiveNavigationBarItem(value: 2, systemImage: "gear", label: "Settings"),
    ]

    private func open(
        _ type: ExpressiveNavigationSuiteType?, width: CGFloat, height: CGFloat = 700,
        state: ExpressiveNavigationSuiteState? = nil, arrangement: ExpressiveWideNavigationRailArrangement = .top,
        alignment: HorizontalAlignment = .trailing, direction: LayoutDirection = .leftToRight
    ) -> NSWindow {
        let frames = frames
        let page = ExpressiveNavigationSuiteScaffold(
            type: { type ?? .standard(for: $0) }, state: state, arrangement: arrangement, primaryActionAlignment: alignment
        ) {
            ForEach(0..<3) { index in
                ExpressiveNavigationSuiteItem(isSelected: index == 0) {} label: {
                    Text(verbatim: "Item \(index)")
                } icon: {
                    Image(systemName: "star")
                }
                .logFrame("item\(index)", to: frames)
            }
        } content: {
            Text(verbatim: "Page").frame(maxWidth: .infinity, maxHeight: .infinity).logFrame("page", to: frames)
        } primaryAction: { _ in
            Color.red.frame(width: 56, height: 56).logFrame("action", to: frames)
        }
        return offscreenWindow(page.environment(\.layoutDirection, direction), size: CGSize(width: width, height: height))
    }

    private func check(_ name: String, _ frame: CGRect, line: UInt = #line) {
        let logged = frames[name]
        for (edge, expected) in [
            (logged.minX, frame.minX), (logged.minY, frame.minY), (logged.maxX, frame.maxX), (logged.maxY, frame.maxY),
        ] {
            XCTAssertEqual(edge, expected, accuracy: 0.5, "\(name) \(logged)", line: line)
        }
    }

    func testABarUnderAPhone() {
        open(nil, width: 400).close()
        check("page", CGRect(x: 0, y: 0, width: 400, height: 636))
        check("action", CGRect(x: 328, y: 564, width: 56, height: 56))
        XCTAssertGreaterThanOrEqual(frames["item0"].minY, 636)
        XCTAssertEqual(frames["item1"].midX, 200, accuracy: 0.5)
    }

    func testTheActionOverABar() {
        open(nil, width: 400, alignment: .leading).close()
        check("action", CGRect(x: 16, y: 564, width: 56, height: 56))
        open(nil, width: 400, alignment: .center).close()
        check("action", CGRect(x: 172, y: 564, width: 56, height: 56))
        open(nil, width: 400, direction: .rightToLeft).close()
        check("action", CGRect(x: 16, y: 564, width: 56, height: 56))
    }

    func testAHigherBar() {
        open(.bar, width: 400).close()
        check("page", CGRect(x: 0, y: 0, width: 400, height: 620))
    }

    /// 60% of the bar for three destinations.
    func testABarInALowWindow() {
        open(nil, width: 874, height: 402).close()
        check("page", CGRect(x: 0, y: 0, width: 874, height: 338))
        XCTAssertEqual(frames["item0"].minX, 174.8, accuracy: 0.5)
        XCTAssertEqual(frames["item2"].maxX, 699.2, accuracy: 0.5)
    }

    func testARailBesideATablet() {
        open(nil, width: 1000).close()
        check("page", CGRect(x: 96, y: 0, width: 904, height: 700))
        check("action", CGRect(x: 0, y: 44, width: 56, height: 56))
        open(nil, width: 1000, direction: .rightToLeft).close()
        check("page", CGRect(x: 0, y: 0, width: 904, height: 700))
        check("action", CGRect(x: 944, y: 44, width: 56, height: 56))
        open(.wideRailExpanded, width: 1000).close()
        check("page", CGRect(x: 220, y: 0, width: 780, height: 700))
        open(.rail, width: 1000).close()
        check("page", CGRect(x: 80, y: 0, width: 920, height: 700))
        open(.drawer, width: 1000).close()
        check("page", CGRect(x: 360, y: 0, width: 640, height: 700))
        XCTAssertEqual(frames["item0"].minX, 12, accuracy: 0.5)
        XCTAssertEqual(frames["item0"].maxX, 348, accuracy: 0.5)
        open(.some(.none), width: 1000).close()
        check("page", CGRect(x: 0, y: 0, width: 1000, height: 700))
    }

    func testWhereTheDestinationsAre() {
        for type in [ExpressiveNavigationSuiteType.wideRailCollapsed, .rail, .drawer] {
            var tops: [CGFloat] = []
            for arrangement in [ExpressiveWideNavigationRailArrangement.top, .center, .bottom] {
                open(type, width: 1000, arrangement: arrangement).close()
                tops.append(frames["item0"].minY)
            }
            XCTAssertEqual(tops, tops.sorted())
            XCTAssertEqual(Set(tops).count, 3)
            XCTAssertLessThanOrEqual(frames["item2"].maxY, 700)
            XCTAssertGreaterThan(frames["item2"].maxY, 680)
        }
    }

    func testPutAway() {
        let state = ExpressiveNavigationSuiteState()
        let window = open(nil, width: 400, state: state)
        defer { window.close() }
        XCTAssertTrue(Set(accessibleWords(in: window)).isSuperset(of: ["Page", "Item 0", "Item 1", "Item 2"]))
        Task { await state.hide() }
        settle(0.8)
        check("page", CGRect(x: 0, y: 0, width: 400, height: 700))
        check("action", CGRect(x: 328, y: 628, width: 56, height: 56))
        XCTAssertGreaterThanOrEqual(frames["item0"].minY, 700)
        XCTAssertEqual(accessibleWords(in: window), ["Page"])
        state.snap(to: .visible)
        settle(0.05)
        check("page", CGRect(x: 0, y: 0, width: 400, height: 636))
    }

    /// The page is resized on the way, so that nothing covers it.
    func testTheRailTakesThePageWithIt() {
        let state = ExpressiveNavigationSuiteState()
        let window = open(nil, width: 1000, state: state)
        defer { window.close() }
        Task { await state.hide() }
        var seen: Set<CGFloat> = []
        for _ in 0..<40 {
            settle(0.01)
            XCTAssertEqual(frames["page"].maxX, 1000, accuracy: 0.5)
            // The button is at the leading edge of the rail, which is as far out as the page has grown.
            XCTAssertEqual(frames["page"].minX - frames["action"].minX, 96, accuracy: 1)
            seen.insert(frames["page"].minX)
        }
        XCTAssertGreaterThan(seen.count, 4)
        XCTAssertEqual(frames["page"].minX, 0, accuracy: 0.5)
    }

    /// A page beside a rail of 96 has 804, which would be a medium window.
    func testThePanesOnThePageGoByTheWindow() {
        let navigator = ExpressivePaneNavigator<Int>(startingAt: .list)
        let frames = frames
        let page = ExpressiveNavigationSuiteScaffold(selection: .constant(0), items: tabs) {
            ExpressiveListDetailScaffold(navigator: navigator) {
                Color.clear.logFrame("list", to: frames)
            } detail: { _ in
                Color.clear.logFrame("detail", to: frames)
            }
        }
        offscreenWindow(page, size: CGSize(width: 900, height: 700)).close()
        check("list", CGRect(x: 96, y: 0, width: 360, height: 700))
        check("detail", CGRect(x: 480, y: 0, width: 420, height: 700))
    }

    private final class Log {
        var identities: Set<UUID> = []
    }

    private struct Page: View {
        @State private var identity = UUID()
        let log: Log
        let frames: FrameLog

        var body: some View {
            let _ = log.identities.insert(identity)
            Color.clear.logFrame("page", to: frames)
        }
    }

    func testThePageKeepsItsStateWhenABarBecomesARail() {
        let log = Log()
        let page = ExpressiveNavigationSuiteScaffold(selection: .constant(0), items: tabs) { Page(log: log, frames: frames) }
        let window = offscreenWindow(page, size: CGSize(width: 400, height: 700))
        defer { window.close() }
        check("page", CGRect(x: 0, y: 0, width: 400, height: 636))
        window.setContentSize(CGSize(width: 1000, height: 700))
        settle(0.1)
        check("page", CGRect(x: 96, y: 0, width: 904, height: 700))
        window.setContentSize(CGSize(width: 1000, height: 400))
        settle(0.1)
        check("page", CGRect(x: 0, y: 0, width: 1000, height: 336))
        XCTAssertEqual(log.identities.count, 1)
    }

    func testTheDestinationsOfAnArrayInADrawer() {
        for type in [ExpressiveNavigationSuiteType.drawer, .wideRailCollapsed, .shortBarMedium] {
            let page = ExpressiveNavigationSuiteScaffold(selection: .constant(0), items: tabs, type: { _ in type }) {
                Text(verbatim: "Page")
            }
            let window = offscreenWindow(page, size: CGSize(width: 1000, height: 700))
            defer { window.close() }
            XCTAssertTrue(Set(accessibleWords(in: window)).isSuperset(of: ["Page", "Inbox", "Starred", "Settings"]), "\(type)")
        }
    }
}
#endif
