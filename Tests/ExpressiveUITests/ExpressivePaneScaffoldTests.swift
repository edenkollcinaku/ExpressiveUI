#if os(macOS)
import AppKit
import SwiftUI
import XCTest

@testable import ExpressiveUI

/// The scaffolds in real windows, off the screen.
@MainActor
final class ExpressivePaneScaffoldTests: XCTestCase {
    /// What the panes of a page have to say about themselves.
    private final class Log {
        var appearances: [String: Int] = [:]
        var identities: [String: Set<UUID>] = [:]
        var window: ExpressiveWindowSizeClass?
        var keys = 0
    }

    private struct Pane: View {
        @Environment(\.expressiveWindowSizeClass) private var window
        @State private var identity = UUID()
        @State private var text = ""
        let name: String
        let log: Log
        let frames: FrameLog

        var body: some View {
            let _ = log.identities[name, default: []].insert(identity)
            let _ = log.window = window
            VStack {
                TextField("Field", text: $text)
                Button("Key") { log.keys += 1 }.keyboardShortcut("k", modifiers: [])
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .logFrame(name, to: frames)
            .onAppear { log.appearances[name, default: 0] += 1 }
        }
    }

    private let log = Log()
    private let frames = FrameLog()

    private func pane(_ name: String) -> Pane { Pane(name: name, log: log, frames: frames) }

    private func open(
        _ navigator: ExpressivePaneNavigator<Int>, width: CGFloat, height: CGFloat = 600,
        direction: LayoutDirection = .leftToRight, isResizable: Bool = false, anchors: [ExpressivePaneSplit] = []
    ) -> NSWindow {
        let page = ExpressiveListDetailScaffold(navigator: navigator, isResizable: isResizable, anchors: anchors) {
            self.pane("list")
        } detail: { _ in
            self.pane("detail")
        }
        return offscreenWindow(page.environment(\.layoutDirection, direction), size: CGSize(width: width, height: height))
    }

    private func check(_ name: String, _ x: ClosedRange<CGFloat>, line: UInt = #line) {
        XCTAssertEqual(frames[name].minX, x.lowerBound, accuracy: 0.5, line: line)
        XCTAssertEqual(frames[name].maxX, x.upperBound, accuracy: 0.5, line: line)
    }

    func testTwoPanesInEitherDirection() {
        open(ExpressivePaneNavigator(startingAt: .list), width: 900).close()
        check("list", 0...360)
        check("detail", 384...900)
        XCTAssertEqual(log.window?.width, .expanded)

        open(ExpressivePaneNavigator(startingAt: .list), width: 900, direction: .rightToLeft).close()
        check("list", 540...900)
        check("detail", 0...516)
    }

    func testAPaneIsBuiltWhenItIsFirstShown() {
        let navigator = ExpressivePaneNavigator<Int>(startingAt: .list)
        let window = open(navigator, width: 500)
        defer { window.close() }
        XCTAssertEqual(log.appearances, ["list": 1])
        navigator.navigate(to: .detail)
        settle(0.1)
        XCTAssertEqual(log.appearances, ["list": 1, "detail": 1])
    }

    func testAPaneKeepsItsStateThroughEverything() throws {
        let navigator = ExpressivePaneNavigator<Int>(startingAt: .list)
        let window = open(navigator, width: 500)
        defer { window.close() }
        let field = try XCTUnwrap(window.contentView?.firstDescendant(NSTextField.self))
        window.makeFirstResponder(field)
        let editor = try XCTUnwrap(field.currentEditor() as? NSTextView)
        editor.insertText("half a sentence", replacementRange: NSRange(location: 0, length: 0))

        withAnimation { navigator.navigate(to: .detail, item: 1) }
        settle(0.9)
        check("detail", 0...500)
        window.setContentSize(CGSize(width: 1000, height: 600))
        settle(0.1)
        check("list", 0...360)
        window.setContentSize(CGSize(width: 500, height: 600))
        settle(0.1)
        navigator.goBack()
        settle(0.9)
        check("list", 0...500)

        XCTAssertEqual(log.appearances, ["list": 1, "detail": 1])
        XCTAssertEqual(log.identities["list"]?.count, 1)
        XCTAssertEqual(log.identities["detail"]?.count, 1)
        XCTAssertIdentical(field.window, window)
        XCTAssertEqual(field.stringValue, "half a sentence")
    }

    func testAPaneThatIsAwayHearsNoKeysAndHasNoFocus() throws {
        let navigator = ExpressivePaneNavigator<Int>(startingAt: .list)
        let window = open(navigator, width: 500)
        defer { window.close() }
        let field = try XCTUnwrap(window.contentView?.firstDescendant(NSTextField.self))
        window.makeFirstResponder(field)
        XCTAssertNotNil(field.currentEditor())
        navigator.navigate(to: .detail)
        settle(0.9)
        XCTAssertNil(field.currentEditor())
        // One of the two has the shortcut, and one of the two is there.
        XCTAssertTrue(pressKey("k", in: window))
        XCTAssertEqual(log.keys, 1)
    }

    func testTabGoesThroughOnePaneAndThenTheNext() throws {
        let page = ExpressiveListDetailScaffold(navigator: ExpressivePaneNavigator<Int>(startingAt: .list)) {
            VStack { ForEach(0..<2) { TextField("list \($0)", text: .constant("")) } }
        } detail: { _ in
            VStack { ForEach(0..<2) { TextField("detail \($0)", text: .constant("")) } }
        }
        let window = offscreenWindow(page, size: CGSize(width: 1000, height: 600))
        defer { window.close() }
        window.makeFirstResponder(try XCTUnwrap(window.contentView?.firstDescendant(NSTextField.self)))
        var names: [String?] = []
        for _ in 0..<4 {
            names.append(((window.firstResponder as? NSText)?.delegate as? NSTextField)?.placeholderString)
            window.firstResponder?.insertTab(nil)
            settle(0.05)
        }
        // From wherever it begins, the two of a pane are next to each other.
        let panes = names.map { $0?.prefix(4) }
        XCTAssertEqual(Set(names).count, 4)
        XCTAssertEqual(panes[0], panes[1])
        XCTAssertEqual(panes[2], panes[3])
    }

    func testEscapeGoesBackWhereThereIsABack() throws {
        let navigator = ExpressivePaneNavigator<Int>(startingAt: .list)
        let window = open(navigator, width: 500)
        defer { window.close() }
        navigator.navigate(to: .detail)
        settle(0.1)
        try window.pressEscape()
        XCTAssertEqual(navigator.current.pane, .list)

        window.setContentSize(CGSize(width: 1000, height: 600))
        navigator.navigate(to: .detail)
        settle(0.1)
        try window.pressEscape()
        XCTAssertEqual(navigator.current.pane, .detail)
    }

    /// An action that did nothing would keep the scrub from the stack that the scaffold is on.
    func testAScrubIsLeftToThePageWhereThereIsNoBack() {
        let navigator = ExpressivePaneNavigator<Int>(startingAt: .list)
        let window = open(navigator, width: 500)
        defer { window.close() }
        _ = accessibleWords(in: window)
        XCTAssertEqual(panesThatHearAScrub(in: window), 0)
        navigator.navigate(to: .detail)
        settle(0.9)
        XCTAssertEqual(panesThatHearAScrub(in: window), 1)
    }

    private func panesThatHearAScrub(in window: NSWindow) -> Int {
        func children(of element: NSObject) -> [NSObject] {
            let selector = NSSelectorFromString("accessibilityChildren")
            guard element.responds(to: selector) else { return [] }
            return element.perform(selector)?.takeUnretainedValue() as? [NSObject] ?? []
        }
        let ask = NSSelectorFromString("isAccessibilitySelectorAllowed:")
        typealias Ask = @convention(c) (NSObject, Selector, Selector) -> Bool
        // The window's own view says yes to everything.
        return (window.contentView.map(children) ?? []).filter { pane in
            unsafeBitCast(pane.method(for: ask), to: Ask.self)(pane, ask, NSSelectorFromString("accessibilityPerformCancel"))
        }.count
    }

    func testThePanesOnTheScreenAreTheNavigators() {
        let navigator = ExpressivePaneNavigator<Int>(startingAt: .list)
        let window = open(navigator, width: 1000)
        defer { window.close() }
        XCTAssertTrue(navigator.isShown(.list))
        XCTAssertTrue(navigator.isShown(.detail))
        XCTAssertFalse(navigator.isShown(.extra))
        window.setContentSize(CGSize(width: 500, height: 600))
        settle(0.1)
        XCTAssertFalse(navigator.isShown(.detail))
    }

    /// The first of the ten steps is what makes it a drag, and moves nothing.
    private func drag(_ window: NSWindow, from start: CGFloat, by distance: CGFloat) throws {
        window.sendEvent(try mouse(.leftMouseDown, x: start, in: window))
        settle(0.03)
        for step in 1...10 {
            window.sendEvent(try mouse(.leftMouseDragged, x: start + distance * CGFloat(step) / 10, in: window))
            settle(0.01)
        }
        // Held still before it is let go of, so that it is not thrown.
        settle(0.1)
        window.sendEvent(try mouse(.leftMouseUp, x: start + distance, in: window))
        settle(0.05)
    }

    private func mouse(_ type: NSEvent.EventType, x: CGFloat, in window: NSWindow) throws -> NSEvent {
        try XCTUnwrap(
            NSEvent.mouseEvent(
                with: type, location: CGPoint(x: x, y: 300), modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                eventNumber: 0, clickCount: 1, pressure: type == .leftMouseUp ? 0 : 1
            )
        )
    }

    func testDraggingTheHandle() throws {
        let navigator = ExpressivePaneNavigator<Int>(startingAt: .list)
        let window = open(navigator, width: 1000, isResizable: true)
        defer { window.close() }
        try drag(window, from: 372, by: 100)
        guard case let .fromStart(line) = navigator.split else { return XCTFail("\(String(describing: navigator.split))") }
        XCTAssertEqual(line, 462, accuracy: 1)
        check("list", 0...(line - 12))
        check("detail", (line + 12)...1000)
    }

    func testDraggingTheHandleTheOtherWayRound() throws {
        let navigator = ExpressivePaneNavigator<Int>(startingAt: .list)
        let window = open(
            navigator, width: 1000, direction: .rightToLeft, isResizable: true,
            anchors: [.firstPane(360), .fraction(0.5)]
        )
        defer { window.close() }
        // To the left, which makes the list wider.
        try drag(window, from: 628, by: -110)
        settle(0.9)
        XCTAssertEqual(navigator.split, .fraction(0.5))
        check("list", 512...1000)
        check("detail", 0...488)
    }

    func testTheHandleCanStillBeTouchedAtTheEdge() throws {
        let navigator = ExpressivePaneNavigator<Int>(startingAt: .list)
        navigator.setSplit(.fraction(0))
        let window = open(navigator, width: 1000, isResizable: true)
        defer { window.close() }
        check("detail", 0...1000)
        // The handle is 12pt in, and there are 48 to take hold of it by.
        try drag(window, from: 46, by: 300)
        XCTAssertEqual(frames["list"].width, 270 - 12, accuracy: 1)
    }

    func testWhatAScreenReaderFinds() {
        let navigator = ExpressivePaneNavigator<Int>(startingAt: .list)
        func words(in width: CGFloat) -> Set<String> {
            let page = ExpressiveListDetailScaffold(
                navigator: navigator, isResizable: true, handleLabel: "Panes"
            ) {
                VStack {
                    Text(verbatim: "List")
                    Text(verbatim: "Decoration").accessibilityHidden(true)
                }
            } detail: { _ in
                Text(verbatim: "Detail")
            }
            let window = offscreenWindow(page, size: CGSize(width: width, height: 600))
            defer { window.close() }
            return Set(accessibleWords(in: window) + values(in: window.contentView))
        }
        // What a value is in words is not among the words of a Mac's element, but beside them.
        func values(in element: NSObject?) -> [String] {
            func read(_ name: String) -> Any? {
                let selector = NSSelectorFromString(name)
                guard let element, element.responds(to: selector) else { return nil }
                return element.perform(selector)?.takeUnretainedValue()
            }
            let own = (read("accessibilityValueDescription") as? String).map { [$0] } ?? []
            return own + (read("accessibilityChildren") as? [NSObject] ?? []).flatMap(values)
        }
        // The line is in the middle of the gap, 372 from the edge.
        XCTAssertEqual(words(in: 1000), ["List", "Detail", "Panes", "37%"])
        navigator.navigate(to: .detail)
        XCTAssertEqual(words(in: 400), ["Detail"])
    }

    /// The shape that keeps touches in the pane is not the shape of what is in it.
    func testAButtonIsWhereItIsAfterThePaneHasMoved() {
        let navigator = ExpressivePaneNavigator<Int>(startingAt: .list)
        let page = ExpressiveListDetailScaffold(navigator: navigator) {
            VStack { Text(verbatim: "List"); Button("Plain") {} }
        } detail: { _ in
            Text(verbatim: "Detail").frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        let window = offscreenWindow(page, size: CGSize(width: 500, height: 600))
        defer { window.close() }
        XCTAssertLessThan(accessibleWidth(of: "Plain", in: window), 100)
        navigator.navigate(to: .detail)
        settle(0.9)
        XCTAssertLessThan(accessibleWidth(of: "Detail", in: window), 100)
        navigator.goBack()
        settle(0.9)
        XCTAssertLessThan(accessibleWidth(of: "Plain", in: window), 100)
    }

    private func accessibleWidth(of name: String, in window: NSWindow) -> CGFloat {
        _ = accessibleWords(in: window)
        func read(_ selector: String, of element: NSObject) -> Any? {
            let selector = NSSelectorFromString(selector)
            return element.responds(to: selector) ? element.perform(selector)?.takeUnretainedValue() : nil
        }
        func width(in element: NSObject) -> CGFloat? {
            if [read("accessibilityLabel", of: element), read("accessibilityValue", of: element)].contains(where: { $0 as? String == name }) {
                let ask = NSSelectorFromString("accessibilityFrame")
                typealias Ask = @convention(c) (NSObject, Selector) -> NSRect
                return unsafeBitCast(element.method(for: ask), to: Ask.self)(element, ask).width
            }
            return (read("accessibilityChildren", of: element) as? [NSObject] ?? []).lazy.compactMap(width).first
        }
        return window.contentView.flatMap(width) ?? .infinity
    }

    /// The list is 300 wide whatever it is given, and is given 100. The detail has nothing in it to be hit.
    func testWhatIsWiderThanItsPaneEndsAtTheEdge() throws {
        let log = log
        for (direction, inside, beyond) in [
            (LayoutDirection.leftToRight, CGFloat(50), CGFloat(200)), (.rightToLeft, 950, 800),
        ] {
            log.keys = 0
            let navigator = ExpressivePaneNavigator<Int>(startingAt: .list)
            navigator.setSplit(.firstPane(100))
            let page = ExpressiveListDetailScaffold(navigator: navigator) {
                Button { log.keys += 1 } label: { Color.red.frame(width: 300, height: 600) }.buttonStyle(.borderless)
            } detail: { _ in
                Color.clear
            }
            let window = offscreenWindow(page.environment(\.layoutDirection, direction), size: CGSize(width: 1000, height: 600))
            defer { window.close() }
            settle(0.1)

            let view = try XCTUnwrap(window.contentView)
            let image = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
            view.cacheDisplay(in: view.bounds, to: image)
            let isDrawn = { (x: CGFloat) in
                (image.colorAt(x: Int(x / 1000 * CGFloat(image.pixelsWide)), y: image.pixelsHigh / 2)?.alphaComponent ?? 0) > 0.5
            }
            XCTAssertTrue(isDrawn(inside))
            XCTAssertFalse(isDrawn(beyond))

            for (x, count) in [(beyond, 0), (inside, 1)] {
                window.sendEvent(try mouse(.leftMouseDown, x: x, in: window))
                settle(0.03)
                window.sendEvent(try mouse(.leftMouseUp, x: x, in: window))
                settle(0.05)
                XCTAssertEqual(log.keys, count, "\(x)")
            }
        }
    }

    func testTheSupportingPaneGoesUnderInATallWindow() {
        let page = ExpressiveSupportingPaneScaffold(navigator: ExpressivePaneNavigator<Never>(startingAt: .main)) {
            self.pane("main")
        } supporting: { _ in
            self.pane("supporting")
        }
        offscreenWindow(page, size: CGSize(width: 440, height: 956)).close()
        XCTAssertEqual(frames["main"].height, 512, accuracy: 0.5)
        XCTAssertEqual(frames["supporting"].minY, 536, accuracy: 0.5)
        XCTAssertEqual(frames["supporting"].width, 440, accuracy: 0.5)
    }

    /// The page that makes the scaffold need not be watching the navigator, because the scaffold is.
    func testThePanesHearOfTheirItems() {
        var items: [Int?] = []
        let navigator = ExpressivePaneNavigator<Int>(startingAt: .list)
        let page = ExpressiveListDetailScaffold(navigator: navigator) {
            Color.clear
        } detail: { item -> Color in
            items.append(item)
            return .clear
        }
        let window = offscreenWindow(page, size: CGSize(width: 1000, height: 600))
        defer { window.close() }
        XCTAssertEqual(items.last, .some(nil))
        navigator.navigate(to: .detail, item: 4)
        settle(0.1)
        XCTAssertEqual(items.last, 4)
    }

    /// SwiftUI stops the app for a place that is no number.
    func testADirectiveWithLengthsThatAreNone() {
        for odd in [CGFloat.nan, .infinity, -40] {
            let page = ExpressiveListDetailScaffold(
                navigator: ExpressivePaneNavigator<Int>(startingAt: .list),
                directive: { window in
                    ExpressivePaneDirective(
                        columns: window.width >= .medium ? 2 : 1, rows: 2, columnSpacing: odd, rowSpacing: odd,
                        paneWidth: odd, paneHeight: odd
                    )
                },
                reflow: [.detail: .list], isResizable: true, anchors: [.fraction(odd), .fromEnd(odd)]
            ) {
                self.pane("list")
            } detail: { _ in
                self.pane("detail")
            }
            let window = offscreenWindow(page, size: CGSize(width: 700, height: 950))
            defer { window.close() }
            check("detail", 0...700)
            window.setContentSize(CGSize(width: 500, height: 950))
            settle(0.05)
            XCTAssertEqual(frames["list"].height, 950, accuracy: 0.5)
        }
    }

    func testAnOwnDirective() {
        let page = ExpressiveListDetailScaffold(
            navigator: ExpressivePaneNavigator<Int>(startingAt: .list), directive: ExpressivePaneDirective.dense(for:)
        ) {
            self.pane("list")
        } detail: { _ in
            self.pane("detail")
        }
        offscreenWindow(page, size: CGSize(width: 624, height: 600)).close()
        check("list", 0...300)
        check("detail", 324...624)
    }
}

private extension NSView {
    func firstDescendant<V: NSView>(_ type: V.Type) -> V? {
        for view in subviews {
            if let found = view as? V ?? view.firstDescendant(type) { return found }
        }
        return nil
    }
}
#endif
