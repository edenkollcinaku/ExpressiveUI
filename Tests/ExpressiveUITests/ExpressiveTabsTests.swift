import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveTabsTests: XCTestCase {
    // MARK: - Height

    func testATabIsTallerOnlyWhenItHasBothAnIconAndText() {
        XCTAssertEqual(ExpressiveTabMetrics.height(text: 20, icon: nil, iconToBaseline: 20), 48)
        XCTAssertEqual(ExpressiveTabMetrics.height(text: nil, icon: 24, iconToBaseline: 20), 48)
        XCTAssertEqual(ExpressiveTabMetrics.height(text: 20, icon: 24, iconToBaseline: 20), 72)
    }

    /// The distance to an icon is counted without one too.
    func testTwoLinesOfTextMakeATabTaller() {
        XCTAssertEqual(ExpressiveTabMetrics.height(text: 40, icon: nil, iconToBaseline: 20), 60)
        XCTAssertEqual(ExpressiveTabMetrics.height(text: 40, icon: 24, iconToBaseline: 20), 84)
    }

    func testAnEmptyTabIsStillATab() {
        XCTAssertEqual(ExpressiveTabMetrics.height(text: nil, icon: nil, iconToBaseline: 20), 48)
    }

    // MARK: - Text and icon

    func testTextStandsOnItsBaselineAndTheIconAboveIt() {
        let tops = ExpressiveTabMetrics.tops(
            height: 72, icon: 24, firstBaseline: 15, lastBaseline: 15, iconToBaseline: 20
        )
        XCTAssertEqual(tops.text + 15, 72 - 17)
        // The icon's foot is 20 above the first baseline.
        XCTAssertEqual(tops.icon + 24, tops.text + 15 - 20)
    }

    func testMoreLinesStandLower() {
        let tops = ExpressiveTabMetrics.tops(
            height: 84, icon: 24, firstBaseline: 15, lastBaseline: 35, iconToBaseline: 20
        )
        XCTAssertEqual(tops.text + 35, 84 - 9)
        XCTAssertEqual(tops.icon + 24, tops.text + 15 - 20)
    }

    // MARK: - Indicator

    func testAnIndicatorIsAsWideAsTheTextInsideThePadding() {
        XCTAssertEqual(ExpressiveTabMetrics.contentWidth(ideal: 80, tab: 134), 48)
    }

    func testAnIndicatorStaysInsideATabThatItsTextIsTooWideFor() {
        XCTAssertEqual(ExpressiveTabMetrics.contentWidth(ideal: 300, tab: 134), 102)
    }

    func testAnIndicatorHasALeastWidth() {
        XCTAssertEqual(ExpressiveTabMetrics.contentWidth(ideal: 24, tab: 134), 24)
        XCTAssertEqual(ExpressiveTabMetrics.contentWidth(ideal: 0, tab: 0), 24)
    }

    func testAnIndicatorIsCentredInItsTab() {
        let place = ExpressiveTabIndicatorLayout(leading: 134, width: 34, tabWidth: 134)
        XCTAssertEqual(place.indicatorLeading, 184)
    }

    /// The tab's width is not on the spring, so half the difference between two tabs is a step at
    /// the start of the way.
    func testAnIndicatorSetsOffFromTheMiddleOfAWiderTab() {
        var place = ExpressiveTabIndicatorLayout(leading: 232, width: 142, tabWidth: 174)
        place.animatableData = ExpressiveTabIndicatorLayout(leading: 52, width: 34, tabWidth: 90).animatableData
        XCTAssertEqual(place.indicatorLeading, 52 + (90 - 34) / 2 + (174 - 90) / 2)
    }

    // MARK: - Positions

    func testAPositionKnowsBothItsEdges() {
        let position = ExpressiveTabPosition(leading: 134, width: 90, contentWidth: 58)
        XCTAssertEqual(position.trailing, 224)
    }

    func testTheContextPicksOutTheSelectedTab() {
        let positions = (0..<3).map { ExpressiveTabPosition(leading: CGFloat($0) * 100, width: 100, contentWidth: 68) }
        XCTAssertEqual(ExpressiveTabIndicatorContext(positions: positions, selectedIndex: 2).selected.leading, 200)
    }

    // MARK: - The row, measured

    @MainActor private func size<V: View>(_ view: V, width: CGFloat? = nil) -> CGSize? {
        let renderer = ImageRenderer(content: view)
        renderer.proposedSize = ProposedViewSize(width: width, height: nil)
        renderer.scale = 1
        guard let image = renderer.cgImage else { return nil }
        return CGSize(width: image.width, height: image.height)
    }

    @MainActor func testARowIsAsTallAsItsTallestTab() {
        let text = ExpressiveTabRow(selection: .constant(0)) {
            ExpressiveTab("One", value: 0)
            ExpressiveTab("Two", value: 1)
        }
        XCTAssertEqual(size(text, width: 400), CGSize(width: 400, height: 48))
        let mixed = ExpressiveTabRow(selection: .constant(0)) {
            ExpressiveTab("One", value: 0)
            ExpressiveTab("Two", systemImage: "heart", value: 1)
        }
        XCTAssertEqual(size(mixed, width: 400), CGSize(width: 400, height: 72))
    }

    @MainActor func testALeadingIconDoesNotMakeATabTaller() {
        let row = ExpressiveTabRow(selection: .constant(0)) {
            ExpressiveTab("One", systemImage: "heart", value: 0, layout: .leadingIcon)
            ExpressiveTab("Two", systemImage: "heart", value: 1, layout: .iconOnly)
        }
        XCTAssertEqual(size(row, width: 400)?.height, 48)
    }

    /// Text in a slot has the lines of its role, like the text the tab sets itself.
    @MainActor func testTextInASlotMakesTheSameTabAsATitle() {
        for text in ["One", "One\nTwo"] {
            let title = ExpressiveTabRow(selection: .constant(0)) {
                ExpressiveTab(Text(verbatim: text), systemImage: "heart", value: 0)
            }
            let slot = ExpressiveTabRow(selection: .constant(0)) {
                ExpressiveTab(value: 0) { Text(verbatim: text) } icon: { Image(systemName: "heart") }
            }
            XCTAssertEqual(size(slot, width: 400), size(title, width: 400))
        }
    }

    /// Reports what an indicator is told, by way of a row that is really laid out.
    @MainActor private func context<Tabs: View>(
        selected: Int, width: CGFloat, direction: LayoutDirection = .leftToRight, @ViewBuilder tabs: () -> Tabs
    ) -> ExpressiveTabIndicatorContext? {
        var seen: ExpressiveTabIndicatorContext?
        let row = ExpressiveTabRow(selection: .constant(selected), tabs: tabs) { context -> Color in
            seen = context
            return Color.clear
        }
        _ = size(row.environment(\.layoutDirection, direction), width: width)
        return seen
    }

    @MainActor func testFixedTabsShareTheWidth() throws {
        let context = try XCTUnwrap(context(selected: 1, width: 300) {
            ForEach(0..<3) { ExpressiveTab(Text(verbatim: "\($0)"), value: $0) }
        })
        XCTAssertEqual(context.positions.map(\.width), [100, 100, 100])
        XCTAssertEqual(context.positions.map(\.leading), [0, 100, 200])
        XCTAssertEqual(context.selectedIndex, 1)
    }

    /// Positions are counted from the edge the script starts at.
    @MainActor func testPositionsAreCountedFromTheRightInArabic() throws {
        let context = try XCTUnwrap(context(selected: 0, width: 300, direction: .rightToLeft) {
            ForEach(0..<3) { ExpressiveTab(Text(verbatim: "\($0)"), value: $0) }
        })
        XCTAssertEqual(context.positions.map(\.leading), [0, 100, 200])
        XCTAssertEqual(context.selected.leading, 0)
    }

    @MainActor func testOneTabHasTheRowToItself() throws {
        let context = try XCTUnwrap(context(selected: 0, width: 300) { ExpressiveTab("Only", value: 0) })
        XCTAssertEqual(context.positions.map(\.width), [300])
    }

    @MainActor func testNoTabsAndNoSelectionDrawNoIndicator() {
        XCTAssertNil(context(selected: 0, width: 300) { EmptyView() })
        XCTAssertNil(context(selected: 7, width: 300) { ExpressiveTab("Only", value: 0) })
    }

    // MARK: - Scrolling to the selected tab

    func testTheSelectedTabGoesToTheMiddleAsFarAsTheRowScrolls() {
        XCTAssertEqual(ExpressiveTabScroller.target(centre: 500, visible: 300, content: 1000), 350)
        XCTAssertEqual(ExpressiveTabScroller.target(centre: 97, visible: 300, content: 1000), 0)
        XCTAssertEqual(ExpressiveTabScroller.target(centre: 950, visible: 300, content: 1000), 700)
        XCTAssertEqual(ExpressiveTabScroller.target(centre: 97, visible: 300, content: 200), 0)
    }

    #if os(macOS)
    @MainActor private final class Choice: ObservableObject {
        @Published var tab: Int
        init(_ tab: Int) { self.tab = tab }
    }

    private struct TenTabs: View {
        @ObservedObject var choice: Choice
        var body: some View {
            // 52 at each end and ten of 100: 1104 wide.
            ExpressiveTabRow(selection: $choice.tab, layout: .scrollable(minTabWidth: 100)) {
                ForEach(0..<10) { ExpressiveTab(Text(verbatim: "\($0)"), value: $0) }
            }
            .frame(width: 300)
        }
    }

    /// A row laid out in a window that is never shown.
    @MainActor private func hosted(_ choice: Choice, _ direction: LayoutDirection) -> (NSView, NSWindow) {
        let host = NSHostingView(rootView: TenTabs(choice: choice).environment(\.layoutDirection, direction))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 48), styleMask: .borderless, backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        return (host, window)
    }

    private func wait(_ seconds: TimeInterval) { RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds)) }

    /// How far from its left the row has scrolled.
    @MainActor private func scrolled(_ host: NSView) -> CGFloat {
        func scrollView(in view: NSView) -> NSScrollView? {
            (view as? NSScrollView) ?? view.subviews.lazy.compactMap(scrollView).first
        }
        return scrollView(in: host)?.contentView.bounds.minX.rounded() ?? -1
    }

    /// Tabs that are wider while they are selected, in a row that scrolls.
    private struct GrowingTabs: View {
        @ObservedObject var choice: Choice
        let seen: (ExpressiveTabIndicatorContext) -> Void

        var body: some View {
            ExpressiveTabRow(selection: $choice.tab, layout: .scrollable(minTabWidth: 10)) {
                ForEach(0..<3) { tab in
                    ExpressiveTab(value: tab) { Color.red.frame(width: tab == choice.tab ? 150 : 100, height: 40) }
                }
            } indicator: { context -> Color in
                seen(context)
                return .clear
            }
            .frame(width: 600)
        }
    }

    /// The indicator's spring starts over whenever it is told of another place, and a button's release
    /// is animated, so a tab that grew a little on every frame would hold the indicator where it was.
    @MainActor func testAnIndicatorIsToldOnceWhereTabsThatGrowAreGoing() {
        let choice = Choice(0)
        var seen: [ExpressiveTabIndicatorContext] = []
        let host = NSHostingView(rootView: GrowingTabs(choice: choice) { seen.append($0) })
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 48), styleMask: .borderless, backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer { window.close() }
        host.layoutSubtreeIfNeeded()
        wait(0.2)
        seen = []
        withAnimation(.linear(duration: 0.4)) { choice.tab = 1 }
        wait(0.6)
        let places = seen.map(\.positions).reduce(into: [[ExpressiveTabPosition]]()) { if $0.last != $1 { $0.append($1) } }
        XCTAssertEqual(places.last?.map(\.leading), [52, 152, 302])
        XCTAssertEqual(places.last?.map(\.contentWidth), [68, 118, 68])
        XCTAssertLessThanOrEqual(places.count, 2)
    }

    /// Where the row comes to rest for each of the choices.
    @MainActor private func offsets(_ choices: [Int], _ direction: LayoutDirection = .leftToRight) -> [CGFloat] {
        let choice = Choice(choices[0])
        let (host, window) = hosted(choice, direction)
        defer { window.close() }
        return choices.map {
            choice.tab = $0
            wait(1)
            return scrolled(host)
        }
    }

    @MainActor func testARowScrollsToTheTabItOpensOnAndToEachOneAfterIt() {
        // The middle of tab 6 is 702 along, and the row ends 804 along.
        XCTAssertEqual(offsets([6, 0, 9, 5]), [552, 0, 804, 452])
    }

    /// Each scroll starts from where the row is. On its way to one tab and sent to the next, the row
    /// must not be seen to step back.
    @MainActor func testAScrollSentFurtherOnDoesNotStepBack() {
        let choice = Choice(0)
        let (host, window) = hosted(choice, .leftToRight)
        defer { window.close() }
        wait(0.2)
        choice.tab = 6
        wait(0.1)
        choice.tab = 9
        var last = scrolled(host)
        for _ in 0..<10 {
            wait(0.016)
            XCTAssertGreaterThanOrEqual(scrolled(host), last)
            last = scrolled(host)
        }
    }

    @MainActor func testARowScrollsFromTheRightInArabic() {
        XCTAssertEqual(offsets([0, 6, 9], .rightToLeft), [804, 804 - 552, 0])
    }
    #endif
}
