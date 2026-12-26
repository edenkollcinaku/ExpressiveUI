import SwiftUI
import XCTest

@testable import ExpressiveUI

final class ExpressivePaneLayoutTests: XCTestCase {
    private typealias Window = ExpressiveWindowSizeClass
    private let listDetail: [ExpressivePaneRole] = [.list, .detail, .extra]

    private func directive(_ width: CGFloat, _ height: CGFloat) -> ExpressivePaneDirective {
        .standard(for: Window(CGSize(width: width, height: height)))
    }

    private func arrange(
        _ history: [ExpressivePaneRole], columns: Int, rows: Int = 1, order: [ExpressivePaneRole]? = nil,
        reflow: [ExpressivePaneRole: ExpressivePaneRole] = [:]
    ) -> ExpressivePaneArrangement {
        ExpressivePaneArrangement(
            history,
            by: ExpressivePaneRules(
                order: order ?? listDetail, directive: ExpressivePaneDirective(columns: columns, rows: rows), reflow: reflow
            )
        )
    }

    private func frames(
        _ history: [ExpressivePaneRole], in size: CGSize, sizes: [ExpressivePaneRole: ExpressivePaneSize] = [:],
        split: ExpressivePaneSplit? = nil, reflow: [ExpressivePaneRole: ExpressivePaneRole] = [:]
    ) -> ExpressivePaneFrames {
        let directive = directive(size.width, size.height)
        let rules = ExpressivePaneRules(order: listDetail, directive: directive, reflow: reflow)
        return ExpressivePaneFrames(
            ExpressivePaneArrangement(history, by: rules), in: size, directive: directive, sizes: sizes,
            line: split?.position(in: size.width, spacing: directive.columnSpacing)
        )
    }

    // MARK: Directive

    func testHowManyPanes() {
        for (width, columns, spacing, pane) in [
            (CGFloat(402), 1, CGFloat(0), CGFloat(360)), (700, 1, 0, 360), (840, 2, 24, 360), (1200, 3, 24, 412),
            (1700, 3, 24, 412),
        ] {
            let directive = directive(width, 800)
            XCTAssertEqual(directive.columns, columns)
            XCTAssertEqual(directive.columnSpacing, spacing)
            XCTAssertEqual(directive.paneWidth, pane)
            XCTAssertEqual(directive.rows, 1)
            XCTAssertEqual(directive.paneHeight, 420)
        }
    }

    func testTwoRowsOnlyInOneTallColumn() {
        XCTAssertEqual(directive(402, 899).rows, 1)
        XCTAssertEqual(directive(402, 900).rows, 2)
        XCTAssertEqual(directive(402, 900).rowSpacing, 24)
        XCTAssertEqual(directive(840, 1000).rows, 1)
        XCTAssertEqual(directive(840, 1000).rowSpacing, 0)
    }

    func testDenseHasTwoColumnsFromMediumOn() {
        let dense = { ExpressivePaneDirective.dense(for: Window(CGSize(width: $0, height: 1000))) }
        XCTAssertEqual(dense(599).columns, 1)
        XCTAssertEqual(dense(600).columns, 2)
        XCTAssertEqual(dense(600).columnSpacing, 24)
        XCTAssertEqual(dense(600).rows, 1)
        XCTAssertEqual(dense(840), .standard(for: Window(CGSize(width: 840, height: 1000))))
    }

    // MARK: Who is shown

    func testTheLatestDestinationsHaveTheFirstClaim() {
        XCTAssertEqual(arrange([.list], columns: 1).columns, [.list])
        XCTAssertEqual(arrange([.list, .detail], columns: 1).columns, [.detail])
        XCTAssertEqual(arrange([.list, .extra], columns: 2).columns, [.list, .extra])
        XCTAssertEqual(arrange([.list, .detail, .extra], columns: 2).columns, [.detail, .extra])
        // The same pane again and again takes one place.
        XCTAssertEqual(arrange([.list, .detail, .detail, .detail], columns: 2).columns, [.list, .detail])
    }

    func testWhatIsLeftGoesByPriority() {
        XCTAssertEqual(arrange([.list], columns: 2).columns, [.list, .detail])
        XCTAssertEqual(arrange([.detail], columns: 2).columns, [.list, .detail])
        XCTAssertEqual(arrange([.extra], columns: 2).columns, [.detail, .extra])
        XCTAssertEqual(arrange([], columns: 1).columns, [.detail])
        XCTAssertEqual(arrange([.list], columns: 3).columns, listDetail)
    }

    func testNoRoomForAPaneThatDoesNotExist() {
        let two: [ExpressivePaneRole] = [.list, .detail]
        XCTAssertEqual(arrange([.list], columns: 3, order: two).columns, two)
        XCTAssertEqual(arrange([.list, .extra], columns: 1, order: two).columns, [.list])
        XCTAssertEqual(arrange([.list], columns: 0, order: two).columns, [.list])
    }

    func testReflowingTakesOneColumnTwoRowsAndTheOtherPane() {
        let order: [ExpressivePaneRole] = [.main, .supporting, .extra]
        let under: [ExpressivePaneRole: ExpressivePaneRole] = [.supporting: .main]
        XCTAssertEqual(arrange([.main], columns: 1, rows: 2, order: order, reflow: under).reflowed, .supporting)
        XCTAssertNil(arrange([.main], columns: 1, rows: 1, order: order, reflow: under).reflowed)
        XCTAssertNil(arrange([.main], columns: 2, rows: 2, order: order, reflow: under).reflowed)
        XCTAssertNil(arrange([.extra], columns: 1, rows: 2, order: order, reflow: under).reflowed)
        // One at most.
        let both: [ExpressivePaneRole: ExpressivePaneRole] = [.supporting: .main, .extra: .main]
        XCTAssertEqual(arrange([.main], columns: 1, rows: 2, order: order, reflow: both).reflowed, .supporting)
    }

    // MARK: Widths

    func testTheDetailGetsWhatIsLeft() {
        let two = frames([.list], in: CGSize(width: 840, height: 700))
        XCTAssertEqual(two.frames[.list], CGRect(x: 0, y: 0, width: 360, height: 700))
        XCTAssertEqual(two.frames[.detail], CGRect(x: 384, y: 0, width: 456, height: 700))
        XCTAssertEqual(two.line, 372)

        let three = frames([.list], in: CGSize(width: 1500, height: 700))
        XCTAssertEqual(three.frames[.list]?.width, 412)
        XCTAssertEqual(three.frames[.detail]?.width, 1500 - 2 * 412 - 48)
        XCTAssertEqual(three.frames[.extra]?.maxX, 1500)
        XCTAssertNil(three.line)

        XCTAssertEqual(frames([.list], in: CGSize(width: 402, height: 874)).frames, [.list: CGRect(x: 0, y: 0, width: 402, height: 874)])
    }

    func testTooLittleRoomIsSharedInProportion() {
        let three = frames([.list], in: CGSize(width: 1200, height: 700))
        for pane in listDetail { XCTAssertEqual(three.frames[pane]?.width ?? 0, 384, accuracy: 0.001) }

        let sizes: [ExpressivePaneRole: ExpressivePaneSize] = [
            .list: .init(width: .points(600)), .detail: .init(width: .points(1200)),
        ]
        let two = frames([.list], in: CGSize(width: 924, height: 700), sizes: sizes)
        XCTAssertEqual(two.frames[.list]?.width ?? 0, 300, accuracy: 0.001)
        XCTAssertEqual(two.frames[.detail]?.width ?? 0, 600, accuracy: 0.001)
    }

    func testAPaneMayHaveAWidthOfItsOwn() {
        let size = CGSize(width: 1000, height: 700)
        XCTAssertEqual(frames([.list], in: size, sizes: [.list: .init(width: .points(250))]).frames[.list]?.width, 250)
        XCTAssertEqual(frames([.list], in: size, sizes: [.list: .init(width: .fraction(0.4))]).frames[.list]?.width, 400)
        for odd in [CGFloat.nan, -50, .infinity] {
            let odd = frames([.list], in: size, sizes: [.list: .init(width: .points(odd))])
            XCTAssertEqual(odd.frames[.list]?.width, 0)
            XCTAssertEqual(odd.frames[.detail]?.width, 976)
        }
    }

    func testTheUpperPaneHasAtLeastHalf() {
        let under: [ExpressivePaneRole: ExpressivePaneRole] = [.extra: .list]
        let size = CGSize(width: 440, height: 956)
        let own = frames([.list], in: size, reflow: under)
        XCTAssertEqual(own.frames[.list], CGRect(x: 0, y: 0, width: 440, height: 512))
        XCTAssertEqual(own.frames[.extra], CGRect(x: 0, y: 536, width: 440, height: 420))

        let greedy = frames([.list], in: size, sizes: [.extra: .init(height: .points(800))], reflow: under)
        XCTAssertEqual(greedy.frames[.list]?.height, 478)
        XCTAssertEqual(greedy.frames[.extra]?.height, 454)
        let modest = frames([.list], in: size, sizes: [.extra: .init(height: .fraction(0.25))], reflow: under)
        XCTAssertEqual(modest.frames[.extra]?.height, 239)
    }

    // MARK: The line

    func testTheLineTakesHalfTheGapFromEach() {
        let split = frames([.list], in: CGSize(width: 1000, height: 700), split: .fraction(0.5))
        XCTAssertEqual(split.frames[.list], CGRect(x: 0, y: 0, width: 488, height: 700))
        XCTAssertEqual(split.frames[.detail], CGRect(x: 512, y: 0, width: 488, height: 700))
    }

    func testAPaneIsGoneNearTheEdge() {
        let size = CGSize(width: 1000, height: 700)
        // The second pane gets the gap back over the last of it, so that nothing jumps.
        for (line, start) in [(CGFloat(0), CGFloat(0)), (6, 12), (11.9, 23.8), (12, 24)] {
            let split = frames([.list], in: size, split: .fromStart(line))
            XCTAssertNil(split.frames[.list])
            XCTAssertEqual(split.frames[.detail]?.minX ?? -1, start, accuracy: 0.001)
            XCTAssertEqual(split.frames[.detail]?.maxX ?? -1, 1000, accuracy: 0.001)
        }
        for (line, end) in [(CGFloat(0), CGFloat(1000)), (6, 988), (12, 976)] {
            let split = frames([.list], in: size, split: .fromEnd(line))
            XCTAssertNil(split.frames[.detail])
            XCTAssertEqual(split.frames[.list]?.maxX ?? -1, end, accuracy: 0.001)
        }
        XCTAssertNotNil(frames([.list], in: size, split: .fromStart(13)).frames[.list])
    }

    func testWhereASplitIs() {
        let position = { (split: ExpressivePaneSplit) in split.position(in: 1000, spacing: 24) }
        XCTAssertEqual(position(.fraction(0.25)), 250)
        XCTAssertEqual(position(.fromStart(300)), 300)
        XCTAssertEqual(position(.fromEnd(300)), 700)
        XCTAssertEqual(position(.firstPane(360)), 372)
        XCTAssertEqual(position(.firstPane(0)), 0)
        XCTAssertEqual(position(.fromStart(4000)), 1000)
        XCTAssertEqual(position(.fraction(-1)), 0)
        XCTAssertEqual(position(.fraction(.nan)), 500)
        XCTAssertEqual(ExpressivePaneSplit.fromStart(20).position(in: 0, spacing: 24), 0)
    }
}

@MainActor
final class ExpressivePaneNavigatorTests: XCTestCase {
    private func navigator(
        columns: Int, back: ExpressivePaneBackBehavior = .untilPanesChange, history: [ExpressivePaneDestination<Int>] = []
    ) -> ExpressivePaneNavigator<Int> {
        let navigator = ExpressivePaneNavigator<Int>(startingAt: .list, restoring: history, backBehavior: back)
        navigator.rules = ExpressivePaneRules(
            order: [.list, .detail, .extra], directive: ExpressivePaneDirective(columns: columns)
        )
        return navigator
    }

    func testBackFromTheDetailInOneColumn() {
        let navigator = navigator(columns: 1)
        XCTAssertFalse(navigator.canGoBack)
        XCTAssertFalse(navigator.goBack())
        navigator.navigate(to: .detail, item: 1)
        navigator.navigate(to: .detail, item: 2)
        XCTAssertTrue(navigator.isShown(.detail))
        XCTAssertFalse(navigator.isShown(.list))
        XCTAssertTrue(navigator.canGoBack)
        XCTAssertTrue(navigator.goBack())
        XCTAssertEqual(navigator.history, [.init(.list)])
        XCTAssertFalse(navigator.canGoBack)
    }

    func testSideBySideBackLeaves() {
        let navigator = navigator(columns: 2)
        navigator.navigate(to: .detail, item: 1)
        navigator.navigate(to: .detail, item: 2)
        XCTAssertFalse(navigator.canGoBack)
        navigator.navigate(to: .extra, item: 3)
        XCTAssertTrue(navigator.goBack())
        XCTAssertEqual(navigator.current, .init(.detail, item: 2))
        XCTAssertFalse(navigator.canGoBack)
    }

    func testTheOtherWaysBack() {
        let history: [ExpressivePaneDestination<Int>] = [
            .init(.list), .init(.detail, item: 1), .init(.detail, item: 2), .init(.detail, item: 2),
        ]
        let left = { [self] (behavior: ExpressivePaneBackBehavior, columns: Int) -> Int in
            let navigator = navigator(columns: columns, back: behavior, history: history)
            navigator.goBack()
            return navigator.history.count
        }
        XCTAssertEqual(left(.latest, 2), 3)
        XCTAssertEqual(left(.untilItemChanges, 2), 2)
        XCTAssertEqual(left(.untilPaneChanges, 2), 1)
        XCTAssertEqual(left(.untilPanesChange, 2), 4)
        XCTAssertEqual(left(.untilPanesChange, 1), 1)

        // The same item in another pane, but with other panes on the screen.
        let same = navigator(columns: 1, back: .untilItemChanges, history: [.init(.list, item: 5), .init(.detail, item: 5)])
        XCTAssertTrue(same.canGoBack)
    }

    func testAPaneKeepsItsItemWhileItLeaves() {
        let one = navigator(columns: 1)
        one.navigate(to: .detail, item: 7)
        one.goBack()
        XCTAssertNil(one.current.item)
        XCTAssertEqual(one.item(in: .detail), 7)
        one.navigate(to: .detail)
        XCTAssertNil(one.item(in: .detail))

        // On the screen, there is nothing picked and it says so.
        let two = navigator(columns: 2, back: .latest)
        two.navigate(to: .detail, item: 7)
        two.goBack()
        XCTAssertNil(two.item(in: .detail))
    }

    func testALongHistoryIsNotSlow() {
        let long = [ExpressivePaneDestination<Int>(.list)] + (0..<20_000).map { .init(.detail, item: $0) }
        let navigator = navigator(columns: 2, history: long)
        let start = Date()
        XCTAssertFalse(navigator.canGoBack)
        XCTAssertLessThan(Date().timeIntervalSince(start), 0.5)
    }

    func testAHistoryCanBeSavedAndRestored() throws {
        let before = navigator(columns: 1)
        before.navigate(to: .detail, item: 7)
        let data = try JSONEncoder().encode(before.history)
        let history = try JSONDecoder().decode([ExpressivePaneDestination<Int>].self, from: data)
        let after = ExpressivePaneNavigator(startingAt: .list, restoring: history)
        XCTAssertEqual(after.current, .init(.detail, item: 7))
        XCTAssertTrue(after.canGoBack)
        XCTAssertEqual(ExpressivePaneNavigator<Int>(startingAt: .list, item: 3, restoring: []).history, [.init(.list, item: 3)])
    }

    func testEachPairOfPanesHasALineOfItsOwn() {
        let navigator = navigator(columns: 2)
        navigator.setSplit(.fraction(0.3))
        XCTAssertEqual(navigator.split, .fraction(0.3))
        navigator.navigate(to: .extra)
        navigator.navigate(to: .detail)
        XCTAssertNil(navigator.split)
        navigator.setSplit(.fromEnd(300))
        navigator.goBack()
        navigator.goBack()
        XCTAssertEqual(navigator.split, .fraction(0.3))
        navigator.setSplit(nil)
        XCTAssertNil(navigator.split)
    }
}
