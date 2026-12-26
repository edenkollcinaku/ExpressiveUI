#if os(macOS)
import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveToolbarTests: XCTestCase {
    private let theme = ExpressiveColors.baselineLight
    private let screen = CGSize(width: 402, height: 800)

    private func buttons(_ range: Range<Int>, _ log: FrameLog) -> some View {
        ForEach(range, id: \.self) { index in
            ExpressiveToolbarButton(systemImage: "plus", label: "Button") {}.logFrame("\(index)", to: log)
        }
    }

    private func items(_ count: Int, action: @escaping (Int) -> Void = { _ in }) -> [ExpressiveToolbarItem] {
        (0..<count).map { index in .init(systemImage: "plus", label: "Item \(index)") { action(index) } }
    }

    // MARK: Colours

    private func palette(
        _ variant: ExpressiveToolbarVariant, _ colors: ExpressiveToolbarColors = .init()
    ) -> ExpressiveToolbarPalette {
        ExpressiveToolbarPalette(variant, overriding: colors, in: theme)
    }

    func testTheTwoSetsOfColours() {
        XCTAssertEqual(palette(.standard).container, theme.surfaceContainer)
        XCTAssertEqual(palette(.standard).content, theme.onSurface)
        XCTAssertEqual(palette(.standard).fab.containerColor(in: theme), theme.primaryContainer)
        XCTAssertEqual(palette(.standard).fab.contentColor(in: theme), theme.onPrimaryContainer)
        XCTAssertEqual(palette(.vibrant).container, theme.primaryContainer)
        XCTAssertEqual(palette(.vibrant).content, theme.onPrimaryContainer)
        XCTAssertEqual(palette(.vibrant).fab.containerColor(in: theme), theme.tertiaryContainer)
        XCTAssertEqual(palette(.vibrant).fab.contentColor(in: theme), theme.onTertiaryContainer)
    }

    func testAContainerOfYourOwnBringsItsContent() {
        XCTAssertEqual(palette(.standard, .init(container: theme.secondaryContainer)).content, theme.onSecondaryContainer)
        XCTAssertEqual(palette(.standard, .init(container: .orange)).content, theme.onSurface, "that of the variant")
        XCTAssertEqual(palette(.vibrant, .init(container: .orange)).content, theme.onPrimaryContainer)
        XCTAssertEqual(palette(.standard, .init(container: .orange, content: .black)).content, .black)
        XCTAssertEqual(palette(.vibrant, .init(fabContainer: theme.primary)).fab.contentColor(in: theme), theme.onPrimary)
        XCTAssertEqual(palette(.vibrant, .init(fabContainer: .orange)).fab.contentColor(in: theme), theme.onTertiaryContainer)
        XCTAssertEqual(palette(.vibrant, .init(fabContainer: theme.primary)).container, theme.primaryContainer)
    }

    // MARK: Items

    func testAnActionIsNeitherOnNorOff() {
        var item = ExpressiveToolbarItem(systemImage: "plus", label: "Add") {}
        XCTAssertNil(item.selection)
        XCTAssertFalse(item.isSelected)
        item.isSelected = false
        XCTAssertEqual(item.selection, false)
        XCTAssertEqual(ExpressiveToolbarItem(systemImage: "bold", label: "Bold", isSelected: false) {}.selection, false)
    }

    func testAnItemTurnsItsBindingOver() {
        var isOn = false
        let binding = Binding(get: { isOn }, set: { isOn = $0 })
        ExpressiveToolbarItem(systemImage: "bold", label: "Bold", isOn: binding).action()
        XCTAssertTrue(isOn)
        XCTAssertTrue(ExpressiveToolbarItem(systemImage: "bold", label: "Bold", isOn: binding).isSelected)
    }

    // MARK: Sizes

    func testAToolbarIs64AcrossAndAsLongAsItsButtons() {
        for axis in [Axis.horizontal, .vertical] {
            let log = layOut(in: screen) { log in
                ExpressiveFloatingToolbar(axis: axis) { buttons(0..<4, log) }.logFrame("bar", to: log)
            }
            XCTAssertEqual(log["bar"].size, axis.size(208, 64))
            XCTAssertEqual(axis.main(log["0"].size), 48)
            let step = CGSize(width: log["1"].minX - log["0"].minX, height: log["1"].minY - log["0"].minY)
            XCTAssertEqual(step, axis.size(48, 0))
        }
    }

    /// The first button is 4 from the top and bottom of its touch target and reaches its ends, so 4 is
    /// added at each end. Next to the buttons of the sides it is not.
    func testTheMainActionStandsInTheMiddleOfWhatIsLeft() {
        for axis in [Axis.horizontal, .vertical] {
            func log(isExpanded: Bool) -> FrameLog {
                layOut(in: screen) { log in
                    ExpressiveFloatingToolbar(axis: axis, expanded: isExpanded) {
                        buttons(0..<2, log)
                    } content: {
                        ExpressiveToolbarButton(systemImage: "plus", label: "Add", variant: .filled, length: 64) {}
                            .logFrame("main", to: log)
                    } trailing: {
                        buttons(2..<4, log)
                    }
                    .logFrame("bar", to: log)
                }
            }
            XCTAssertEqual(log(isExpanded: true)["bar"].size, axis.size(4 * 48 + 64 + 16, 64))
            let collapsed = log(isExpanded: false)
            XCTAssertEqual(collapsed["bar"].size, axis.size(64 + 8 + 16, 64))
            XCTAssertEqual(collapsed["main"].midX, collapsed["bar"].midX, accuracy: 0.5)
            XCTAssertEqual(collapsed["main"].midY, collapsed["bar"].midY, accuracy: 0.5)
        }
    }

    func testANarrowMainActionNeedsNoMoreRoom() {
        let log = layOut(in: screen) { log in
            ExpressiveFloatingToolbar(expanded: true) { buttons(0..<1, log) }.logFrame("bar", to: log)
        }
        XCTAssertEqual(log["bar"].size, CGSize(width: 64, height: 64))
    }

    /// The first button says how much room there is at the ends, in a row of its own as well.
    func testAMainActionThatComesFirstIsBalancedInARowToo() {
        let main = ExpressiveToolbarItem(systemImage: "plus", label: "Add", length: 64) {}
        for axis in [Axis.horizontal, .vertical] {
            let log = layOut(in: screen) { log in
                HStack(alignment: .top) {
                    ExpressiveFloatingToolbar(axis: axis) {
                        ExpressiveToolbarButton(item: main)
                        ExpressiveToolbarButton(systemImage: "plus", label: "Button") {}
                    }
                    .logFrame("views", to: log)
                    ExpressiveFloatingToolbar(axis: axis, items: [main] + items(1)).logFrame("items", to: log)
                    ExpressiveFloatingToolbar(axis: axis, items: [main] + items(1), maxItemCount: 1)
                        .logFrame("menu", to: log)
                }
            }
            XCTAssertEqual(log["views"].size, axis.size(64 + 48 + 8 + 16, 64))
            XCTAssertEqual(log["items"].size, log["views"].size)
            XCTAssertEqual(log["menu"].size, CGSize(width: 64, height: 64), "only the three dots")
        }
    }

    /// In Compose this one is as much higher as the text is long.
    func testATextThatComesFirstDoesNotMakeTheToolbarHigher() {
        let log = layOut(in: screen) { log in
            ExpressiveFloatingToolbar {
                Color.clear.frame(width: 100, height: 20)
                buttons(0..<1, log)
            }
            .logFrame("bar", to: log)
        }
        XCTAssertEqual(log["bar"].size, CGSize(width: 100 + 48 + 16, height: 64))
    }

    /// There is no menu for views. The first of them are there, and the last are cut off.
    func testATooLongToolbarOfViewsStaysOnTheScreen() {
        for axis in [Axis.horizontal, .vertical] {
            let log = layOut(in: CGSize(width: 402, height: 402)) { log in
                Color.clear.expressiveFloatingToolbar(alignment: axis == .horizontal ? .bottom : .trailing) {
                    ExpressiveFloatingToolbar(axis: axis) { buttons(0..<12, log) }.logFrame("bar", to: log)
                }
            }
            XCTAssertEqual(log["bar"].size, axis.size(370, 64))
            XCTAssertEqual(axis == .horizontal ? log["0"].minX : log["0"].minY, 24, accuracy: 0.5)
        }
    }

    func testPaddingAndEmptyContent() {
        let log = layOut(in: screen) { log in
            VStack {
                ExpressiveFloatingToolbar(contentPadding: .init(top: 20, leading: 30, bottom: 20, trailing: 0)) {
                    buttons(0..<1, log)
                }
                .logFrame("padded", to: log)
                ExpressiveFloatingToolbar { EmptyView() }.logFrame("empty", to: log)
                ExpressiveFloatingToolbar(items: []).logFrame("no items", to: log)
            }
        }
        XCTAssertEqual(log["padded"].size, CGSize(width: 78, height: 88))
        XCTAssertEqual(log["empty"].size, CGSize(width: 16, height: 64))
        XCTAssertEqual(log["no items"].size, CGSize(width: 16, height: 64))
    }

    // MARK: The FAB

    func testTheToolbarAndItsFABKeepTheirRoom() {
        for axis in [Axis.horizontal, .vertical] {
            for isExpanded in [true, false] {
                let log = layOut(in: screen) { log in
                    ExpressiveFloatingToolbar(axis: axis, expanded: isExpanded, fab: .init(label: "Add") {}) {
                        buttons(0..<4, log)
                    }
                    .logFrame("both", to: log)
                }
                XCTAssertEqual(log["both"].size, axis.size(208 + 8 + 56, 80))
            }
        }
    }

    /// The FAB stays on the screen, and what does not fit beside it can be scrolled to.
    func testALongToolbarGivesWayToItsFAB() {
        let log = layOut(in: screen) { log in
            ExpressiveFloatingToolbar(expanded: true, fab: .init(label: "Add") {}) { buttons(0..<12, log) }
                .logFrame("both", to: log)
        }
        XCTAssertEqual(log["both"].size, CGSize(width: 402, height: 80))
        XCTAssertEqual(log["0"].minX, 8, accuracy: 0.5)
        XCTAssertEqual(log["11"].minX, 8 + 11 * 48, accuracy: 0.5)
    }

    // MARK: Overflow

    func testARowShowsWhatFitsBesideTheOthers() {
        let log = layOut(in: CGSize(width: 370, height: 400)) { log in
            ExpressiveFloatingToolbar {
                buttons(0..<2, log)
            } content: {
                ExpressiveToolbarButton(systemImage: "plus", label: "Add", variant: .filled, length: 64) {}
            } trailing: {
                ExpressiveAppBarRow(items: items(6)).logFrame("row", to: log)
            }
            .logFrame("bar", to: log)
        }
        // 370 less 16, 96 and 64 is 194: three and the three dots.
        XCTAssertEqual(log["row"].width, 192)
        XCTAssertEqual(log["bar"].width, 16 + 96 + 64 + 192)
    }

    func testAColumnShowsWhatFits() {
        let log = layOut(in: CGSize(width: 402, height: 320)) { log in
            ExpressiveFloatingToolbar(axis: .vertical, items: items(8)).logFrame("bar", to: log)
        }
        XCTAssertEqual(log["bar"].size, CGSize(width: 64, height: 16 + 6 * 48))
    }

    func testADockedToolbarSpreadsWhatFits() {
        let log = layOut(in: screen) { log in
            VStack(spacing: 0) {
                ExpressiveDockedToolbar(items: items(12)).logFrame("bar", to: log)
                ExpressiveDockedToolbar { buttons(0..<3, log) }
                ExpressiveDockedToolbar(expandedHeight: 96) { buttons(3..<4, log) }.logFrame("tall", to: log)
                ExpressiveDockedToolbar(expandedHeight: .nan) { EmptyView() }.logFrame("odd", to: log)
            }
        }
        XCTAssertEqual(log["bar"].size, CGSize(width: 402, height: 64))
        XCTAssertEqual(log["0"].minX, 16)
        XCTAssertEqual(log["1"].midX, 201, accuracy: 0.5)
        XCTAssertEqual(log["2"].maxX, 386, accuracy: 0.5)
        XCTAssertEqual(log["tall"].height, 96)
        XCTAssertEqual(log["3"].midY, log["tall"].midY, accuracy: 0.5)
        XCTAssertEqual(log["odd"].height, 64)
    }

    // MARK: Coming and going

    @MainActor private final class Clicks: ObservableObject {
        @Published var isExpanded = false
        var log: [String] = []

        func button(_ name: String, length: CGFloat? = nil) -> some View {
            ExpressiveToolbarButton(systemImage: "plus", label: "Button", length: length) { self.log.append(name) }
        }
    }

    private func click(_ x: CGFloat, in window: NSWindow) {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = NSEvent.mouseEvent(
                with: type, location: CGPoint(x: x, y: 100), modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1
            )
            event.map(window.sendEvent)
            settle(0.02)
        }
    }

    func testOnlyWhatShowsOfTheToolbarTakesClicks() {
        let clicks = Clicks()
        let window = offscreenWindow(
            Color.white.onTapGesture { clicks.log.append("page") }
                .overlay {
                    // 208 of it are to be seen, from 96 to 304. The fifth button would be at 296 to 344.
                    ExpressiveFloatingToolbar { ForEach(0..<6, id: \.self) { clicks.button("\($0)") } }.frame(width: 208)
                },
            size: CGSize(width: 400, height: 200)
        )
        defer { window.close() }
        settle(0.2)
        [128, 98, 270, 320, 360, 20].forEach { click($0, in: window) }
        XCTAssertEqual(clicks.log, ["0", "3", "page", "page", "page"])
    }

    private struct Opening: View {
        @ObservedObject var clicks: Clicks
        let frames: FrameLog
        private let slow = ExpressiveSpring(dampingRatio: 1, stiffness: 1)

        var body: some View {
            ExpressiveFloatingToolbar(expanded: clicks.isExpanded) {
                clicks.button("1")
                clicks.button("2")
            } content: {
                clicks.button("main", length: 64)
            } trailing: {
                clicks.button("3")
                clicks.button("4")
            }
            .logFrame("bar", to: frames)
            .expressiveMotion(ExpressiveMotionScheme(defaultSpatial: slow, fastSpatial: slow, slowSpatial: slow))
        }
    }

    /// Half way, the hidden half of each side lies on the main action.
    func testTheMainActionTakesClicksWhileTheSidesOpen() {
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let clicks = Clicks()
            let frames = FrameLog()
            let window = offscreenWindow(
                Opening(clicks: clicks, frames: frames).environment(\.layoutDirection, direction),
                size: CGSize(width: 400, height: 200)
            )
            defer { window.close() }
            settle(0.1)
            clicks.isExpanded = true
            let end = Date().addingTimeInterval(20)
            while frames["bar"].width < 150, Date() < end { settle(0.01) }
            XCTAssertLessThan(frames["bar"].width, 230, "it was to be caught half way")
            [200, 172, 228].forEach { click($0, in: window) }
            XCTAssertEqual(clicks.log, ["main", "main", "main"])
        }
    }

    func testSidesThatTurnRoundHalfWayAreHeldByTheSameEnd() {
        let turn = ExpressiveToolbarTurn()
        turn.head(for: false)
        XCTAssertFalse(turn.isOpening)
        turn.head(for: true)
        XCTAssertTrue(turn.isOpening)
        turn.progress = 0.4
        turn.head(for: false)
        XCTAssertTrue(turn.isOpening, "still on the way in")
        turn.progress = -0.05
        turn.head(for: true)
        XCTAssertTrue(turn.isOpening, "the spring has not settled")
        turn.progress = 1
        turn.head(for: true)
        turn.head(for: false)
        XCTAssertFalse(turn.isOpening)
    }

    /// Two buttons of 48 before the content, half way. Held by the far end the first is all there, and
    /// by the near one the second.
    func testWhichEndHoldsASide() {
        for (isPinnedToEnd, first) in [(false, CGFloat(0)), (true, -48)] {
            let log = layOut(in: CGSize(width: 200, height: 100)) { log in
                ExpressiveToolbarSidesLayout(
                    axis: .horizontal, progress: 0.5, isExpanded: true, isPinnedToEnd: (isPinnedToEnd, false)
                ) {
                    ExpressiveToolbarStack(axis: .horizontal) { buttons(0..<2, log) }
                    ExpressiveToolbarStack(axis: .horizontal) { buttons(2..<3, log) }
                    ExpressiveToolbarStack(axis: .horizontal) { EmptyView() }
                }
                .logFrame("bar", to: log)
            }
            XCTAssertEqual(log["bar"].width, 96, accuracy: 0.5)
            XCTAssertEqual(log["0"].minX - log["bar"].minX, first, accuracy: 0.5)
            XCTAssertEqual(log["2"].minX - log["bar"].minX, 48, accuracy: 0.5)
        }
    }

    // MARK: VoiceOver

    /// A side that shows must not bring back what a row in it has put into its menu.
    func testWhatIsInTheMenuIsNotReadOutAsWell() {
        let names = buttonsForVoiceOver(
            in: ExpressiveFloatingToolbar(expanded: true) {
                ExpressiveToolbarButton(systemImage: "plus", label: "Add") {}
            } trailing: {
                ExpressiveAppBarRow(items: items(5), maxItemCount: 3)
            }
        )
        XCTAssertEqual(names, ["Add", "Item 0", "Item 1", "More options"])
    }

    func testACollapsedToolbarIsNotReadOut() {
        for isExpanded in [true, false] {
            XCTAssertEqual(
                buttonsForVoiceOver(in: ExpressiveFloatingToolbar(expanded: isExpanded, fab: .init(label: "New") {}) {
                    ExpressiveToolbarButton(systemImage: "plus", label: "Add") {}
                }),
                isExpanded ? ["Add", "New"] : ["New"]
            )
        }
    }

    /// The only button there is must not take the frame of the toolbar.
    func testTheLastButtonKeepsItsOwnFrame() {
        let toolbar = ExpressiveFloatingToolbar(expanded: false) {
            ExpressiveToolbarButton(systemImage: "plus", label: "Bold") {}
        } content: {
            ExpressiveToolbarButton(systemImage: "plus", label: "Add", length: 64) {}
        } trailing: {
            ExpressiveToolbarButton(systemImage: "plus", label: "Link") {}
        }
        XCTAssertEqual(sizeForVoiceOver(of: "Add", in: toolbar), CGSize(width: 64, height: 48))
    }

    /// `customToolbarActions`, on the FAB or on the actions that always show.
    func testVoiceOverCanCollapseAToolbar() {
        let beside = ExpressiveFloatingToolbar(expanded: true, fab: .init(label: "New") {}) {
            ExpressiveToolbarButton(systemImage: "plus", label: "Add") {}
        }
        XCTAssertEqual(buttonsForVoiceOver(in: beside, after: "Collapse toolbar", of: "New"), ["New"])
        XCTAssertNil(buttonsForVoiceOver(in: beside, after: "Expand toolbar", of: "New"), "it is")
        XCTAssertEqual(
            buttonsForVoiceOver(in: beside.expansionLabels(expand: "More", collapse: "Fewer"), after: "Fewer", of: "New"),
            ["New"]
        )

        let sides = ExpressiveFloatingToolbar(expanded: true) {
            ExpressiveToolbarButton(systemImage: "plus", label: "Add") {}
        } trailing: {
            ExpressiveToolbarButton(systemImage: "link", label: "Link") {}
        }
        XCTAssertEqual(buttonsForVoiceOver(in: sides, after: "Collapse toolbar", of: "Add"), ["Add"])

        let alone = ExpressiveFloatingToolbar { ExpressiveToolbarButton(systemImage: "plus", label: "Add") {} }
        XCTAssertNil(buttonsForVoiceOver(in: alone, after: "Collapse toolbar", of: "Add"), "there is nothing to collapse")
    }

    func testRightToLeft() {
        let log = layOut(in: screen, direction: .rightToLeft) { log in
            VStack(spacing: 0) {
                ExpressiveDockedToolbar { buttons(0..<2, log) }
                ExpressiveFloatingToolbar(expanded: true, fab: .init(label: "Add") {}) { buttons(2..<4, log) }
                    .logFrame("both", to: log)
            }
        }
        XCTAssertEqual(log["0"].maxX, 386, accuracy: 0.5)
        XCTAssertEqual(log["1"].minX, 16, accuracy: 0.5)
        XCTAssertEqual(log["2"].maxX, log["both"].maxX - 8, accuracy: 0.5, "the FAB is at the left")
    }
}
#endif
