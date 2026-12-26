import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveSearchBarTests: XCTestCase {
    // MARK: Full screen

    private let bar = CGRect(x: 16, y: 80, width: 360, height: 56)
    private let phone = CGSize(width: 402, height: 874)

    private func fullScreen(
        _ progress: CGFloat, collapsed: CGRect? = nil, contained: Bool = false,
        insets: EdgeInsets = EdgeInsets(top: 62, leading: 0, bottom: 34, trailing: 0)
    ) -> ExpressiveFullScreenSearchGeometry {
        ExpressiveFullScreenSearchGeometry(
            collapsed: collapsed ?? bar, window: phone, insets: insets, isContained: contained, progress: progress
        )
    }

    func testTheViewSetsOutFromTheBar() {
        let geometry = fullScreen(0)
        XCTAssertEqual(geometry.surface, bar)
        XCTAssertEqual(geometry.field, bar)
        XCTAssertEqual(geometry.content.height, 0, "there is no room for results yet")
    }

    /// 8 over the field and 8 under it, clear of the status bar: a 72pt header.
    func testTheViewArrivesAtTheWindow() {
        let geometry = fullScreen(1)
        XCTAssertEqual(geometry.surface, CGRect(origin: .zero, size: phone))
        XCTAssertEqual(geometry.field, CGRect(x: 0, y: 70, width: 402, height: 56))
        XCTAssertEqual(geometry.content.minY, 62 + 72)
        XCTAssertEqual(geometry.content.maxY, 874)
    }

    func testTheFieldIsHalfWayWhenTheSurfaceIs() {
        let geometry = fullScreen(0.5)
        XCTAssertEqual(geometry.surface, CGRect(x: 8, y: 40, width: 381, height: 465))
        // Compose interpolates towards a surface that is itself on its way, so the field lags behind it.
        XCTAssertEqual(geometry.field.width, 370.5)
        XCTAssertEqual(geometry.field.midX, 196 + (198.5 - 196) / 2)
        XCTAssertEqual(geometry.field.minY, 40 + 35)
        XCTAssertEqual(geometry.content.minY, geometry.field.maxY + 4)
    }

    func testOnlyTheFieldOvershoots() {
        let geometry = fullScreen(1.02, contained: true)
        XCTAssertEqual(geometry.surface.size, phone)
        XCTAssertGreaterThan(geometry.field.width, 402 - 16)
        XCTAssertEqual(geometry.field.minY, 66)
        XCTAssertEqual(fullScreen(-0.05).surface, bar)
        XCTAssertLessThan(fullScreen(-0.05, contained: true).field.width, bar.width)
    }

    func testAContainedFieldKeepsTheHeightOfItsAppBar() {
        let inAppBar = CGRect(x: 60, y: 66, width: 282, height: 56)
        XCTAssertEqual(fullScreen(0, collapsed: inAppBar, contained: true).surface.size, phone)
        XCTAssertEqual(fullScreen(0, collapsed: inAppBar, contained: true).field, inAppBar)
        let open = fullScreen(1, collapsed: inAppBar, contained: true)
        XCTAssertEqual(open.field, CGRect(x: 8, y: 66, width: 386, height: 56))
        XCTAssertEqual(open.content.minY, 130)
    }

    /// The notch of a phone on its side. Only the view has to mind it, so the field does not start inset.
    func testTheSidesOfTheWindowAreClearedOnTheWay() {
        let insets = EdgeInsets(top: 0, leading: 59, bottom: 21, trailing: 40)
        XCTAssertEqual(fullScreen(0, insets: insets).field, bar)
        let open = fullScreen(1, insets: insets)
        XCTAssertEqual(open.field.minX, 59)
        XCTAssertEqual(open.field.maxX, 402 - 40)
        XCTAssertEqual(open.content.minX, 59)
        XCTAssertEqual(open.content.width, 402 - 99)
    }

    func testABarThatIsNotOnThePageYetIsMaterials() {
        XCTAssertEqual(fullScreen(0, collapsed: .zero).field.size, CGSize(width: 360, height: 56))
    }

    func testNothingIsNegativeInAWindowWithNoRoom() {
        var geometry = fullScreen(1)
        geometry.window = .zero
        XCTAssertGreaterThanOrEqual(geometry.field.width, 0)
        XCTAssertEqual(geometry.content.height, 0)
    }

    /// A share of a side would leave the view a pill nearly all the way.
    func testTheCornersStraightenByTheirLength() {
        let shape = fullScreen(0.5).shape(from: ExpressiveCornerShape(.full))
        XCTAssertEqual(shape, ExpressiveCornerShape(14))
        XCTAssertEqual(fullScreen(1).shape(from: ExpressiveCornerShape(.full)), ExpressiveCornerShape(.none))
        XCTAssertEqual(
            fullScreen(0.25).shape(from: ExpressiveCornerShape(topLeading: 16, bottomTrailing: 8)),
            ExpressiveCornerShape(topLeading: 12, bottomTrailing: 6)
        )
    }

    // MARK: Docked

    private func docked(
        _ progress: CGFloat, content: CGFloat, gap: CGFloat? = nil, bottom: CGFloat = 874, hasMinHeight: Bool = true
    ) -> ExpressiveDockedSearchGeometry {
        ExpressiveDockedSearchGeometry(
            collapsed: bar, windowHeight: 874, bottom: bottom, contentHeight: content, gap: gap,
            hasMinHeight: hasMinHeight, progress: progress
        )
    }

    func testDockedResultsAreAsTallAsTheyAreWithinLimits() {
        XCTAssertEqual(docked(1, content: 0).height, 240)
        XCTAssertEqual(docked(1, content: 300).height, 356)
        XCTAssertEqual(docked(1, content: 5000).height, 874 * 2 / 3, accuracy: 0.001)
        XCTAssertEqual(docked(1, content: 101, hasMinHeight: false).height, 157, "a height that was asked for is given")
        XCTAssertEqual(docked(1, content: -20, hasMinHeight: false).height, 56)
    }

    func testDockedResultsOpenFromTheBar() {
        XCTAssertEqual(docked(0, content: 800).height, 56)
        XCTAssertEqual(docked(-0.1, content: 800).height, 56)
        XCTAssertEqual(
            docked(0.1, content: 0).height, docked(0.1, content: 800).height, "the least there is comes in too"
        )
        XCTAssertGreaterThan(docked(1.02, content: 5000).height, docked(1, content: 5000).height)
        XCTAssertEqual(docked(1.02, content: 300).height, 356, "with room to spare the spring has nothing to push")
    }

    func testDockedResultsStopAtTheKeyboard() {
        XCTAssertEqual(docked(1, content: 5000, bottom: 500).height, 420)
        XCTAssertEqual(docked(1, content: 5000, bottom: 60).height, 56, "the field is not squeezed")
    }

    /// The dropdown is only as tall as what is in it, and half the window holds it and the field.
    func testADropdownHugsItsResults() {
        XCTAssertEqual(docked(1, content: 100, gap: 2).dropdownHeight, 100)
        XCTAssertEqual(docked(1, content: 800, gap: 2).dropdownHeight, 437 - 58)
        XCTAssertEqual(docked(0, content: 800, gap: 2).dropdownHeight, 0)
    }

    // MARK: The width of a bar

    func testABarFillsWhatItIsOfferedUpToItsWidest() {
        func width(_ offered: CGFloat?, ideal: CGFloat = 200, hugs: Bool = false) -> CGFloat {
            ExpressiveSearchBarWidth.width(offered: offered, ideal: ideal, hugs: hugs)
        }
        XCTAssertEqual(width(300), 300)
        XCTAssertEqual(width(1000), 720)
        XCTAssertEqual(width(nil), 360)
        XCTAssertEqual(width(nil, ideal: 500), 500)
        XCTAssertEqual(width(nil, ideal: 900), 720)
        XCTAssertEqual(width(.infinity), 720)
        XCTAssertEqual(width(-10), 0)
        XCTAssertEqual(width(1000, hugs: true), 360)
        XCTAssertEqual(width(1000, ideal: 500, hugs: true), 500)
        XCTAssertEqual(width(282, hugs: true), 282)
    }

    // MARK: Motion

    /// `rememberSearchBarState` and its two sisters.
    func testEachViewHasItsOwnSprings() {
        let motion = ExpressiveMotionScheme.expressive
        XCTAssertEqual(ExpressiveSearchPresentation.fullScreen.opening(in: motion), motion.slowSpatialSpring)
        XCTAssertEqual(ExpressiveSearchPresentation.fullScreen.closing(in: motion), motion.defaultSpatialSpring)
        XCTAssertEqual(ExpressiveSearchPresentation.docked.opening(in: motion), motion.slowSpatialSpring)
        XCTAssertEqual(ExpressiveSearchPresentation.fullScreenContained.opening(in: motion), motion.fastSpatialSpring)
        XCTAssertEqual(ExpressiveSearchPresentation.fullScreenContained.closing(in: motion), motion.fastSpatialSpring)
        XCTAssertEqual(ExpressiveSearchPresentation.dockedWithGap.opening(in: motion), motion.defaultSpatialSpring)
        XCTAssertEqual(ExpressiveSearchPresentation.dockedWithGap.closing(in: motion), motion.fastSpatialSpring)
    }

    func testWhenASpringHasArrived() {
        let springs = [
            ExpressiveMotionScheme.expressive.fastSpatialSpring,
            ExpressiveMotionScheme.standard.slowSpatialSpring,
        ]
        for spring in springs {
            let time = spring.arrivalTime(tolerance: 0.02)
            XCTAssertLessThanOrEqual(spring.displacement(from: 1, velocity: 0, at: time).value, 0.02)
            XCTAssertGreaterThan(spring.displacement(from: 1, velocity: 0, at: time - 0.005).value, 0.02)
        }
        XCTAssertEqual(ExpressiveSpring(dampingRatio: 1, stiffness: 0).arrivalTime(tolerance: 0.02), 0)
        XCTAssertEqual(ExpressiveSpring(dampingRatio: .nan, stiffness: 100).arrivalTime(tolerance: 0.02), 0)
        XCTAssertLessThanOrEqual(ExpressiveSpring(dampingRatio: 50, stiffness: 1).arrivalTime(tolerance: 0.02), 5.01)
    }

    // MARK: Colours

    func testTheFieldIsPaintedForWhatItIsOn() {
        let scheme = ExpressiveColors.baselineLight
        let colors = ExpressiveSearchBarColors()
        let plain = colors.resolvedInputField(isContained: false, in: scheme)
            .resolved(for: .focused, variant: .filled, in: scheme)
        XCTAssertEqual(plain.container, .clear)
        XCTAssertEqual(plain.indicator, .clear)
        XCTAssertEqual(plain.leadingIcon, scheme.onSurface)
        XCTAssertEqual(plain.trailingIcon, scheme.onSurfaceVariant)
        XCTAssertEqual(plain.placeholder, scheme.onSurfaceVariant)
        let contained = colors.resolvedInputField(isContained: true, in: scheme)
            .resolved(for: .unfocused, variant: .filled, in: scheme)
        XCTAssertEqual(contained.container, scheme.surfaceContainerHigh)
    }

    func testADisabledFieldKeepsMaterialsDisabledColours() {
        let scheme = ExpressiveColors.baselineDark
        let palette = ExpressiveSearchBarColors().resolvedInputField(isContained: false, in: scheme)
            .resolved(for: .disabled, variant: .filled, in: scheme)
        XCTAssertEqual(palette.leadingIcon, scheme.onSurface.opacity(0.38))
        XCTAssertEqual(palette.text, scheme.onSurface.opacity(0.38))
        XCTAssertEqual(palette.prefix, scheme.onSurfaceVariant.opacity(0.38))
        XCTAssertEqual(palette.indicator, .clear)
    }

    func testAnOverrideWins() {
        let scheme = ExpressiveColors.baselineLight
        var colors = ExpressiveSearchBarColors(container: .red, scrim: .clear)
        colors.inputField.leadingIcon.focused = .green
        XCTAssertEqual(colors.resolvedContainer(in: scheme), .red)
        XCTAssertEqual(colors.resolvedScrim(in: scheme), .clear)
        let palette = colors.resolvedInputField(isContained: true, in: scheme)
        XCTAssertEqual(palette.container.unfocused, .red, "a contained field is the bar")
        XCTAssertEqual(palette.leadingIcon.focused, .green)
        XCTAssertEqual(palette.leadingIcon.unfocused, scheme.onSurface)
    }
}

#if os(macOS)
import AppKit

/// In real windows, off the screen.
@MainActor
final class ExpressiveSearchBarLiveTests: XCTestCase {
    private final class Model: ObservableObject {
        @Published var query = ""
        @Published var isExpanded = false
        @Published var isDisabled = false
        @Published var progress = 0.0
        var submitted: [String] = []
        var seen: [Double] = [] { didSet { times.append(CACurrentMediaTime()) } }
        var times: [TimeInterval] = []
        var picked = 0
    }

    private struct Page: View {
        @ObservedObject var model: Model
        var presentation = ExpressiveSearchPresentation.fullScreen
        var tableHeight: CGFloat?
        var collapsesOnSubmit = true
        let log: FrameLog

        var body: some View {
            VStack(spacing: 0) {
                ExpressiveSearchBar(
                    text: $model.query, isExpanded: $model.isExpanded, presentation: presentation,
                    tableHeight: tableHeight, collapsesOnSubmit: collapsesOnSubmit,
                    progress: Binding(get: { model.progress }, set: { model.seen.append($0) }),
                    onSubmit: { model.submitted.append($0) }
                ) {
                    ForEach(0..<20, id: \.self) { index in
                        Button { model.picked += 1 } label: { Color.red.frame(width: 50, height: 40) }
                            .buttonStyle(.plain)
                            .logFrame("result \(index)", to: log)
                    }
                }
                .disabled(model.isDisabled)
                .logFrame("bar", to: log)
                Color.blue.frame(height: 30).logFrame("page", to: log)
                Spacer()
            }
            .padding(20)
        }
    }

    private func open(_ page: Page, direction: LayoutDirection = .leftToRight) -> NSWindow {
        offscreenWindow(page.environment(\.layoutDirection, direction), size: CGSize(width: 500, height: 600))
    }

    private func wait(until isDone: () -> Bool) {
        let limit = Date().addingTimeInterval(5)
        while !isDone(), Date() < limit { settle(0.002) }
    }

    private func fields(in window: NSWindow?) -> [NSTextField] {
        func search(_ view: NSView) -> [NSTextField] {
            (view as? NSTextField).map { $0.isEditable ? [$0] : [] } ?? view.subviews.flatMap(search)
        }
        return window?.contentView.map(search) ?? []
    }

    func testTheViewOpensOverThePageAndNothingMoves() throws {
        for presentation in [ExpressiveSearchPresentation.docked, .fullScreen, .fullScreenContained, .dockedWithGap] {
            let (model, log) = (Model(), FrameLog())
            let window = open(Page(model: model, presentation: presentation, log: log))
            defer { window.close() }
            let (bar, page) = (log["bar"], log["page"])
            XCTAssertEqual(bar.size, CGSize(width: 460, height: 56))
            XCTAssertTrue(window.childWindows?.isEmpty ?? true)
            XCTAssertTrue(fields(in: window).isEmpty, "a closed bar takes no typing")

            model.isExpanded = true
            settle(1)
            XCTAssertEqual(log["page"], page, "\(presentation)")
            let view = try XCTUnwrap(window.childWindows?.first)
            XCTAssertEqual(fields(in: view).count, 1)
            XCTAssertEqual(try XCTUnwrap(model.seen.last), 1, accuracy: 0.01)

            let result = log["result 0"]
            switch presentation {
            case .docked:
                XCTAssertEqual(result.minX, bar.minX, accuracy: 0.5)
                XCTAssertEqual(result.minY, bar.maxY + 1, accuracy: 0.5)
            case .dockedWithGap:
                XCTAssertEqual(result.minX, bar.minX, accuracy: 0.5)
                XCTAssertEqual(result.minY, bar.maxY + 2, accuracy: 0.5)
            case .fullScreen:
                XCTAssertEqual(result.minX, 0, accuracy: 0.5)
                XCTAssertEqual(result.minY, 73, accuracy: 0.5)
            case .fullScreenContained:
                XCTAssertEqual(result.minY, 68, accuracy: 0.5)
            }
            XCTAssertEqual(log["result 1"].minY, result.maxY, accuracy: 0.5, "nothing goes between the results")

            model.isExpanded = false
            settle(0.6)
            XCTAssertTrue(window.childWindows?.isEmpty ?? true)
            XCTAssertEqual(model.seen.last, 0)
        }
    }

    /// The results fade in on a clock of their own, and must not take the view along with them. A slow
    /// machine may be behind the spring but never ahead of it.
    func testTheViewIsNeverAheadOfItsSpring() {
        let motion = ExpressiveMotionScheme.expressive
        for presentation in [ExpressiveSearchPresentation.docked, .fullScreen, .fullScreenContained, .dockedWithGap] {
            let (model, log) = (Model(), FrameLog())
            let window = open(Page(model: model, presentation: presentation, log: log))
            defer { window.close() }
            for opens in [true, false] {
                (model.seen, model.times) = ([], [])
                let start = CACurrentMediaTime()
                model.isExpanded = opens
                settle(0.8)
                let spring = opens ? presentation.opening(in: motion) : presentation.closing(in: motion)
                XCTAssertFalse(model.seen.isEmpty)
                let ahead = zip(model.seen, model.times.suffix(model.seen.count)).map { value, time in
                    let left = opens ? 1 - value : value
                    return spring.displacement(from: 1, velocity: 0, at: time - start).value - left
                }
                XCTAssertLessThan(ahead.max() ?? 0, 0.05, "\(presentation), \(opens ? "opening" : "closing")")
            }
        }
    }

    func testResultsStartAtTheRightInARightToLeftLayout() {
        for presentation in [ExpressiveSearchPresentation.fullScreen, .docked, .dockedWithGap] {
            let (model, log) = (Model(), FrameLog())
            let window = open(Page(model: model, presentation: presentation, log: log), direction: .rightToLeft)
            defer { window.close() }
            model.isExpanded = true
            settle(0.8)
            // A Mac that always shows its scroll bars has one beside the results.
            let bar = NSScroller.preferredScrollerStyle == .legacy
                ? NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy) : 0
            let trailing: CGFloat = presentation == .fullScreen ? 500 : 480
            XCTAssertEqual(log["result 0"].maxX, trailing - bar, accuracy: 0.5, "\(presentation)")
        }
    }

    func testABarThatIsMadeOpenIsOpen() {
        let (model, log) = (Model(), FrameLog())
        model.isExpanded = true
        let window = open(Page(model: model, log: log))
        defer { window.close() }
        wait { model.seen.last == 1 }
        settle(0.05)
        XCTAssertEqual(window.childWindows?.count, 1)
        XCTAssertEqual(model.seen.filter { $0 > 0 && $0 < 1 }, [], "without the way there")
        XCTAssertEqual(log["result 0"].minY, 73, accuracy: 0.5)
    }

    func testAViewCanBeSnappedOpen() {
        let (model, log) = (Model(), FrameLog())
        let window = open(Page(model: model, log: log))
        defer { window.close() }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { model.isExpanded = true }
        wait { model.seen.last == 1 }
        settle(0.05)
        XCTAssertEqual(model.seen.filter { $0 > 0 && $0 < 1 }, [])
        XCTAssertEqual(log["result 0"].minY, 73, accuracy: 0.5)
        model.isExpanded = false
        settle(0.6)
        XCTAssertFalse(model.seen.filter { $0 > 0 && $0 < 1 }.isEmpty, "and closes as it always does")
    }

    func testTheFieldHasTheKeyboardAndReturnSubmits() throws {
        for collapses in [true, false] {
            let (model, log) = (Model(), FrameLog())
            let window = open(Page(model: model, collapsesOnSubmit: collapses, log: log))
            defer { window.close() }
            model.isExpanded = true
            settle(0.8)
            let view = try XCTUnwrap(window.childWindows?.first)
            // SwiftUI gives nothing the focus in an app that is in the background, as this one is.
            view.makeFirstResponder(try XCTUnwrap(fields(in: view).first))
            let editor = try XCTUnwrap(view.firstResponder as? NSTextView)
            editor.insertText("jazz", replacementRange: editor.selectedRange())
            settle(0.05)
            XCTAssertEqual(model.query, "jazz")
            editor.doCommand(by: #selector(NSResponder.insertNewline(_:)))
            settle(0.05)
            XCTAssertEqual(model.submitted, ["jazz"])
            XCTAssertEqual(model.isExpanded, !collapses)
        }
    }

    func testEscapeClosesTheView() throws {
        let (model, log) = (Model(), FrameLog())
        let window = open(Page(model: model, log: log))
        defer { window.close() }
        model.isExpanded = true
        settle(0.8)
        let view = try XCTUnwrap(window.childWindows?.first)
        view.firstResponder?.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
        settle(0.05)
        XCTAssertFalse(model.isExpanded)
    }

    private func click(_ point: CGPoint, in window: NSWindow) {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = NSEvent.mouseEvent(
                with: type, location: CGPoint(x: point.x, y: window.frame.height - point.y), modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1
            )
            if let event { window.sendEvent(event) }
            settle(0.05)
        }
    }

    func testAClickOutsideClosesADockedView() throws {
        for presentation in [ExpressiveSearchPresentation.docked, .dockedWithGap] {
            let (model, log) = (Model(), FrameLog())
            let window = open(Page(model: model, presentation: presentation, tableHeight: 200, log: log))
            defer { window.close() }
            model.isExpanded = true
            settle(0.8)
            let view = try XCTUnwrap(window.childWindows?.first)
            click(CGPoint(x: 250, y: 150), in: view)
            XCTAssertTrue(model.isExpanded, "\(presentation)")
            click(CGPoint(x: 250, y: 500), in: view)
            XCTAssertFalse(model.isExpanded, "\(presentation)")
        }
    }

    /// Compose's `enabled` is the input field's alone. A view that covers the window has to have a way out.
    func testAViewThatIsDisabledWhileItIsOpenCanBeClosed() throws {
        let ways: [(ExpressiveSearchPresentation, CGPoint, String)] = [
            (.fullScreen, CGPoint(x: 28, y: 36), "the back button"),
            (.docked, CGPoint(x: 250, y: 500), "outside"),
            (.dockedWithGap, CGPoint(x: 250, y: 500), "the scrim"),
        ]
        for (presentation, point, way) in ways {
            let (model, log) = (Model(), FrameLog())
            let window = open(Page(model: model, presentation: presentation, tableHeight: 200, log: log))
            defer { window.close() }
            model.isExpanded = true
            settle(0.8)
            model.isDisabled = true
            settle(0.1)
            let view = try XCTUnwrap(window.childWindows?.first)
            XCTAssertTrue(fields(in: view).allSatisfy { !$0.isEnabled }, way)
            let result = CGPoint(x: log["result 1"].midX, y: log["result 1"].midY)
            click(result, in: view)
            XCTAssertEqual(model.picked, 0, way)
            model.isDisabled = false
            settle(0.1)
            click(result, in: view)
            XCTAssertEqual(model.picked, 1, way)
            model.isDisabled = true
            settle(0.1)
            click(point, in: view)
            XCTAssertFalse(model.isExpanded, way)
        }
    }

    /// A dropdown is there from a tenth of the way on. Closed before that, none is to be seen.
    func testAViewThatClosesEarlyHasNoDropdown() throws {
        let (model, log) = (Model(), FrameLog())
        let window = open(Page(model: model, presentation: .dockedWithGap, log: log))
        defer { window.close() }
        model.isExpanded = true
        wait { !model.seen.isEmpty }
        model.isExpanded = false
        var opacities: [CGFloat] = []
        while let view = window.childWindows?.first?.contentView {
            let image = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
            view.cacheDisplay(in: view.bounds, to: image)
            let scale = CGFloat(image.pixelsWide) / view.bounds.width
            let color = image.colorAt(x: Int(250 * scale), y: Int((log["bar"].maxY + 6) * scale))
            opacities.append(try XCTUnwrap(color).alphaComponent)
            settle(0.01)
        }
        try XCTSkipIf(model.seen.max() ?? 1 > 0.1, "Too slow a machine to be early on.")
        // The scrim is there, and faint.
        XCTAssertLessThan(try XCTUnwrap(opacities.max()), 0.1)
    }

    /// The page's animation is the page's. The view has its own.
    func testAnAnimationOfTheCallersDoesNotCarryTheView() {
        for presentation in [ExpressiveSearchPresentation.fullScreen, .dockedWithGap] {
            let (model, log) = (Model(), FrameLog())
            let window = open(Page(model: model, presentation: presentation, log: log))
            defer { window.close() }
            withAnimation(.linear(duration: 4)) { model.isExpanded = true }
            settle(1)
            XCTAssertEqual(try XCTUnwrap(model.seen.last), 1, accuracy: 0.01)
            XCTAssertEqual(log["result 0"].minX, presentation == .fullScreen ? 0 : 20, accuracy: 0.5)
            withAnimation(.linear(duration: 4)) { model.isExpanded = false }
            settle(0.8)
            XCTAssertTrue(window.childWindows?.isEmpty ?? true)
        }
    }

    func testAClickOnTheBarOpensIt() {
        let (model, log) = (Model(), FrameLog())
        let window = open(Page(model: model, log: log))
        defer { window.close() }
        for x in [CGFloat(40), 250, 470] {
            model.isExpanded = false
            settle(0.5)
            click(CGPoint(x: x, y: 48), in: window)
            XCTAssertTrue(model.isExpanded, "at \(x)")
        }
    }

    /// The view ends where a click begins to close it.
    func testAnAskedForTableHeightIsGiven() throws {
        let (model, log) = (Model(), FrameLog())
        let window = open(Page(model: model, presentation: .docked, tableHeight: 100, log: log))
        defer { window.close() }
        model.isExpanded = true
        settle(0.8)
        XCTAssertEqual(log["result 0"].minY, log["bar"].maxY + 1, accuracy: 0.5)
        let view = try XCTUnwrap(window.childWindows?.first)
        let end = log["bar"].maxY + 1 + 100
        click(CGPoint(x: 400, y: end - 4), in: view)
        XCTAssertTrue(model.isExpanded)
        click(CGPoint(x: 400, y: end + 4), in: view)
        XCTAssertFalse(model.isExpanded)
    }

    /// Every way of making one that shipped before still does.
    func testTheOlderInitialisersCompile() {
        let text = Binding.constant("")
        let isExpanded = Binding.constant(false)
        _ = ExpressiveSearchBar(text: text, isExpanded: isExpanded) { Text(verbatim: "") }
        _ = ExpressiveSearchBar(
            text: text, isExpanded: isExpanded, placeholder: "Search songs", presentation: .docked, tableHeight: 300,
            onSubmit: { _ in }, trailing: { Text(verbatim: "") }, results: { Text(verbatim: "") }
        )
        _ = ExpressiveSearchBar(text: text, placeholder: "Filter", onSubmit: { _ in }) { Text(verbatim: "") }
        _ = ExpressiveSearchBar(text: text)
    }
}
#endif
