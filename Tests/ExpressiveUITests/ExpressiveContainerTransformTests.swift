import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveContainerTransformTests: XCTestCase {
    private typealias Geometry = ExpressiveContainerTransformGeometry

    private let window = CGRect(x: 0, y: 0, width: 402, height: 874)
    private let card = CGRect(x: 16, y: 300, width: 370, height: 220)
    private var geometry: Geometry { Geometry(source: card, page: window) }

    private func assertEqual(_ a: CGRect, _ b: CGRect, accuracy: CGFloat = 0.001, line: UInt = #line) {
        XCTAssertEqual(a.minX, b.minX, accuracy: accuracy, line: line)
        XCTAssertEqual(a.minY, b.minY, accuracy: accuracy, line: line)
        XCTAssertEqual(a.width, b.width, accuracy: accuracy, line: line)
        XCTAssertEqual(a.height, b.height, accuracy: accuracy, line: line)
    }

    // MARK: The two ends

    func testItStartsAsTheCardAndEndsAsThePage() {
        for source in [card, CGRect(x: 330, y: 780, width: 56, height: 56), CGRect(x: 20, y: 200, width: 60, height: 300)] {
            let geometry = Geometry(source: source, page: window)
            for course in [Geometry.Course.entering, .returning] {
                let closed = geometry.frame(openness: 0, course: course)
                assertEqual(closed.container, source)
                XCTAssertEqual(closed.sourceScale, 1)
                XCTAssertEqual(closed.sourceOrigin, source.origin)
                XCTAssertEqual(closed.pageOpacity, 0)
                XCTAssertEqual(closed.cornerProgress, 0)

                let open = geometry.frame(openness: 1, course: course)
                assertEqual(open.container, window)
                XCTAssertEqual(open.pageScale, 1)
                XCTAssertEqual(open.pageOrigin, .zero)
                XCTAssertEqual(open.pageOpacity, 1)
                XCTAssertEqual(open.cornerProgress, 1)
            }
        }
    }

    // MARK: The thresholds

    func testThePageFadesInOverTheFirstQuarter() {
        XCTAssertEqual(geometry.frame(openness: 0.125, course: .entering).pageOpacity, 0.5, accuracy: 1e-9)
        XCTAssertEqual(geometry.frame(openness: 0.25, course: .entering).pageOpacity, 1, accuracy: 1e-9)
    }

    /// Between 60% and 90% of the way back, which is from 0.4 down to 0.1 open.
    func testThePageFadesOutLateOnTheWayBack() {
        XCTAssertEqual(geometry.frame(openness: 0.4, course: .returning).pageOpacity, 1, accuracy: 1e-9)
        XCTAssertEqual(geometry.frame(openness: 0.25, course: .returning).pageOpacity, 0.5, accuracy: 1e-9)
        XCTAssertEqual(geometry.frame(openness: 0.1, course: .returning).pageOpacity, 0, accuracy: 1e-9)
    }

    func testTheCornersFollowTheirOwnThresholds() {
        XCTAssertEqual(geometry.frame(openness: 0.375, course: .entering).cornerProgress, 0.5, accuracy: 1e-9)
        XCTAssertEqual(geometry.frame(openness: 0.75, course: .entering).cornerProgress, 1, accuracy: 1e-9)
        XCTAssertEqual(geometry.frame(openness: 0.7, course: .returning).cornerProgress, 1, accuracy: 1e-9)
        XCTAssertEqual(geometry.frame(openness: 0.4, course: .returning).cornerProgress, 0.5, accuracy: 1e-9)
        XCTAssertEqual(geometry.frame(openness: 0.1, course: .returning).cornerProgress, 0, accuracy: 1e-9)
    }

    /// A corner is a share of the card, so it grows with the card as well as going square.
    func testTheCornersAreAsLargeAsTheCardIsDrawn() {
        let fab = Geometry(source: CGRect(x: 330, y: 780, width: 56, height: 56), page: window)
        func radius(_ corner: ExpressiveCorner, _ openness: Double, _ course: Geometry.Course = .entering) -> CGFloat {
            fab.corners(ExpressiveCornerShape(corner), at: fab.frame(openness: openness, course: course)).topLeading.points
        }
        for course in [Geometry.Course.entering, .returning] {
            XCTAssertEqual(radius(16, 0, course), 16, accuracy: 1e-9)
            XCTAssertEqual(radius(.full, 0, course), 28, accuracy: 1e-9)
            XCTAssertEqual(radius(16, 1, course), 0, accuracy: 1e-9)
        }
        // Drawn (56 + 0.3 x 346) / 56 times its size by then, with 45 of 75% of the squaring still to go.
        XCTAssertEqual(radius(16, 0.3), 16 * (159.8 / 56) * 0.6, accuracy: 1e-9)
        XCTAssertEqual(radius(100, 0.3), radius(.full, 0.3), accuracy: 1e-9)
    }

    /// The first row of a list, or a tab: round at the top alone, and at its own side read either way.
    func testEachCornerIsItsOwn() {
        let shape = ExpressiveCornerShape(topLeading: 16, topTrailing: 8, bottomLeading: 4)
        let frame = geometry.frame(openness: 0, course: .entering)
        XCTAssertEqual(geometry.corners(shape, at: frame), shape)
        XCTAssertEqual(
            geometry.corners(shape, at: frame, isMirrored: true),
            ExpressiveCornerShape(topLeading: 8, topTrailing: 16, bottomTrailing: 4)
        )
    }

    /// `.none` is square, and saying nothing is a card.
    func testNoCornersAreNotTheSameAsNotSaying() {
        func shape<V: View>(of view: V) -> ExpressiveCornerShape? {
            (Mirror(reflecting: view).descendant("container") as? ExpressiveTransformedContainer)?.shape
        }
        let card = Color.clear
        XCTAssertEqual(shape(of: card.expressiveContainerTransform(isPresented: .constant(false), cornerRadius: .none) { card }), ExpressiveCornerShape(.none))
        XCTAssertEqual(shape(of: card.expressiveContainerTransform(isPresented: .constant(false), cornerRadius: 16) { card }), ExpressiveCornerShape(16))
        XCTAssertNil(shape(of: card.expressiveContainerTransform(isPresented: .constant(false)) { card }))
    }

    /// The card's height, scaled with its width, is reached with a tenth of the way still to go.
    func testTheContainerHasTheCardsProportionsBeforeItIsBack() {
        let frame = geometry.frame(openness: 0.1, course: .returning)
        XCTAssertEqual(frame.container.height / frame.container.width, card.height / card.width, accuracy: 1e-9)
        XCTAssertGreaterThan(frame.container.width, card.width)
    }

    // MARK: Fitting

    func testAWideCardIsFittedToItsWidth() {
        XCTAssertTrue(geometry.fitsWidth)
        let frame = geometry.frame(openness: 0.5, course: .entering)
        XCTAssertEqual(frame.container.width, (370 + 402) / 2, accuracy: 1e-9)
        XCTAssertEqual(frame.container.midX, (card.midX + window.midX) / 2, accuracy: 1e-9)
        XCTAssertEqual(frame.container.minY, 150, accuracy: 1e-9)
        // The page fills the container's width and hangs out of the bottom of it.
        XCTAssertEqual(frame.pageScale, frame.container.width / 402, accuracy: 1e-9)
        XCTAssertEqual(frame.pageOrigin.x, frame.container.minX, accuracy: 1e-9)
        XCTAssertGreaterThan(874 * frame.pageScale, frame.container.height)
        XCTAssertEqual(frame.sourceScale, frame.container.width / 370, accuracy: 1e-9)
    }

    func testATallCardIsFittedToItsHeight() {
        let tall = CGRect(x: 20, y: 200, width: 60, height: 300)
        let geometry = Geometry(source: tall, page: window)
        XCTAssertFalse(geometry.fitsWidth)
        let frame = geometry.frame(openness: 0.5, course: .entering)
        XCTAssertEqual(frame.container.height, (300 + 874) / 2, accuracy: 1e-9)
        XCTAssertEqual(frame.pageScale, frame.container.height / 874, accuracy: 1e-9)
        // Cut off at both sides alike.
        XCTAssertEqual(frame.pageOrigin.x + 402 * frame.pageScale / 2, frame.container.midX, accuracy: 1e-9)
        XCTAssertGreaterThan(402 * frame.pageScale, frame.container.width)
    }

    /// Neither content may leave a gap in the container it is meant to fill.
    func testThePageAlwaysCoversTheContainer() {
        for source in [card, CGRect(x: 0, y: 0, width: 402, height: 72), CGRect(x: 20, y: 200, width: 60, height: 300)] {
            let geometry = Geometry(source: source, page: window)
            for step in 0...100 {
                for course in [Geometry.Course.entering, .returning] {
                    let frame = geometry.frame(openness: Double(step) / 100, course: course)
                    let page = CGRect(
                        origin: frame.pageOrigin,
                        size: CGSize(width: 402 * frame.pageScale, height: 874 * frame.pageScale)
                    )
                    XCTAssertTrue(page.insetBy(dx: -0.01, dy: -0.01).contains(frame.container), "\(source) \(step) \(course)")
                }
            }
        }
    }

    func testAnEmptySourceIsStillANumber() {
        for source in [CGRect.zero, CGRect(x: 100, y: 100, width: 0, height: 40), CGRect(x: 100, y: 100, width: 40, height: 0)] {
            let frame = Geometry(source: source, page: window).frame(openness: 0.3, course: .entering)
            XCTAssertTrue(frame.sourceScale.isFinite && frame.pageScale.isFinite)
            XCTAssertTrue(frame.container.width.isFinite && frame.container.height.isFinite)
        }
        let frame = Geometry(source: card, page: .zero).frame(openness: 0.3, course: .entering)
        XCTAssertTrue(frame.pageScale.isFinite)
    }

    // MARK: Turning round

    func testTurnedRoundItGoesBackTheWayItCame() {
        let course = ExpressiveContainerCourse()
        XCTAssertEqual(course.course(at: 0), .entering)
        XCTAssertEqual(course.course(at: 0.6), .entering)
        XCTAssertEqual(course.course(at: 0.3), .entering, "turned round before it was open")
        XCTAssertEqual(course.course(at: 1), .returning)
        XCTAssertEqual(course.course(at: 0.4), .returning)
        XCTAssertEqual(course.course(at: 0.7), .returning, "turned round before it was closed")
        XCTAssertEqual(course.course(at: 0), .entering)
    }

    /// Where the course changes the two journeys have to agree, or it would show.
    func testTheJourneysMeetAtBothEnds() {
        for openness in [0, ExpressiveContainerCourse.slack, 1 - ExpressiveContainerCourse.slack, 1] {
            let there = geometry.frame(openness: openness, course: .entering)
            let back = geometry.frame(openness: openness, course: .returning)
            assertEqual(there.container, back.container, accuracy: 0.5)
            XCTAssertEqual(there.pageOpacity, back.pageOpacity, accuracy: 0.005)
            XCTAssertEqual(there.cornerProgress, back.cornerProgress, accuracy: 0.005)
        }
    }

    // MARK: Time

    func testItIsKeptUntilItIsBack() {
        XCTAssertEqual(ExpressiveContainerTransformMotion.exitDuration, 0.4)
        XCTAssertGreaterThan(ExpressiveContainerTransformMotion.removal, ExpressiveContainerTransformMotion.exitDuration)
    }
}

#if os(macOS)
import AppKit

/// In a real window, off the screen.
@MainActor
final class ExpressiveContainerTransformWindowTests: XCTestCase {
    private final class Model: ObservableObject {
        @Published var isPresented = false
        @Published var leading: CGFloat = 30
        @Published var height: CGFloat = 60
        /// Every size the page was laid out at, in turn.
        var pageSizes: [CGSize] = []
        var pageFrame = CGRect.zero
    }

    private struct Harness: View {
        @ObservedObject var model: Model

        var body: some View {
            VStack {
                Color.red
                    .frame(width: 100, height: model.height)
                    .expressiveContainerTransform(isPresented: $model.isPresented, cornerRadius: 8) {
                        Page(model: model)
                    }
                    .padding(.top, 50)
                    .padding(.leading, model.leading)
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(Color.white)
        }
    }

    private struct Page: View {
        @ObservedObject var model: Model

        var body: some View {
            GeometryReader { proxy -> Color in
                if model.pageSizes.last != proxy.size { model.pageSizes.append(proxy.size) }
                model.pageFrame = proxy.frame(in: .global)
                return Color.blue
            }
        }
    }

    private func window(_ model: Model, reducesMotion: Bool = false) -> NSWindow {
        let window = NSWindow(
            contentRect: CGRect(x: -3000, y: -3000, width: 400, height: 300),
            styleMask: [.borderless], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(
            rootView: Harness(model: model).environment(\._accessibilityReduceMotion, reducesMotion)
        )
        window.orderFrontRegardless()
        wait(0.1)
        return window
    }

    private func wait(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    private func picture(of window: NSWindow) throws -> NSBitmapImageRep {
        let view = try XCTUnwrap(window.contentView)
        let image = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: image)
        return image
    }

    /// What the view under `window` draws at a point, from the top left.
    private func colour(in window: NSWindow, at point: CGPoint) throws -> NSColor {
        let image = try picture(of: window)
        let scale = CGFloat(image.pixelsWide) / image.size.width
        return try XCTUnwrap(image.colorAt(x: Int(point.x * scale), y: Int(point.y * scale))?.usingColorSpace(.sRGB))
    }

    func testItOpensAndCloses() throws {
        let model = Model()
        let window = window(model)
        defer { window.close() }
        XCTAssertGreaterThan(try colour(in: window, at: CGPoint(x: 50, y: 80)).redComponent, 0.8)
        XCTAssertLessThan(try colour(in: window, at: CGPoint(x: 50, y: 80)).greenComponent, 0.5)

        model.isPresented = true
        wait(0.7)
        XCTAssertEqual(window.childWindows?.count, 1)
        XCTAssertEqual(model.pageSizes, [CGSize(width: 400, height: 300)], "the page is laid out once, at its final size")
        XCTAssertGreaterThan(try colour(in: window, at: CGPoint(x: 50, y: 80)).greenComponent, 0.9, "the card has left its place")

        model.isPresented = false
        wait(0.7)
        XCTAssertTrue(window.childWindows?.isEmpty ?? true)
        XCTAssertLessThan(try colour(in: window, at: CGPoint(x: 50, y: 80)).greenComponent, 0.5, "the card is back")
        XCTAssertEqual(model.pageSizes.count, 1)
    }

    /// Not the picture of the card it came out of, and not what the page has hidden itself.
    func testAnOpenPageIsAllThereIsToRead() throws {
        struct Harness: View {
            @ObservedObject var model: Model
            var body: some View {
                Text(verbatim: "Card").expressiveContainerTransform(isPresented: $model.isPresented) {
                    VStack {
                        Text(verbatim: "Page")
                        Text(verbatim: "Ornament").accessibilityHidden(true)
                    }
                }
            }
        }
        let model = Model()
        let window = offscreenWindow(Harness(model: model), size: CGSize(width: 400, height: 300))
        defer { window.close() }
        XCTAssertEqual(accessibleWords(in: window), ["Card"])
        model.isPresented = true
        settle(0.8)
        XCTAssertEqual(accessibleWords(in: try XCTUnwrap(window.childWindows?.first)), ["Page"])
        model.isPresented = false
        settle(0.8)
        XCTAssertEqual(accessibleWords(in: window), ["Card"])
    }

    /// The layer plays along with whatever the page animates, but this has a curve and a time of its own.
    func testTheCallersAnimationIsNotTheOneItRunsOn() throws {
        let model = Model()
        let window = window(model)
        defer { window.close() }
        withAnimation(.linear(duration: 5)) { model.isPresented = true }
        wait(0.8)
        let panel = try XCTUnwrap(window.childWindows?.first)
        for corner in [CGPoint(x: 2, y: 2), CGPoint(x: 397, y: 297)] {
            XCTAssertGreaterThan(try colour(in: panel, at: corner).blueComponent, 0.8)
            XCTAssertLessThan(try colour(in: panel, at: corner).redComponent, 0.5)
        }
        withAnimation(.linear(duration: 5)) { model.isPresented = false }
        wait(0.8)
        XCTAssertTrue(window.childWindows?.isEmpty ?? true)
        XCTAssertLessThan(try colour(in: window, at: CGPoint(x: 50, y: 80)).greenComponent, 0.5)
    }

    func testTurnedRoundOnTheWayItStillComesHome() throws {
        let model = Model()
        let window = window(model)
        defer { window.close() }
        for delay in [0.02, 0.1, 0.3] {
            model.isPresented = true
            wait(delay)
            model.isPresented = false
            wait(0.8)
            XCTAssertTrue(window.childWindows?.isEmpty ?? true)
            XCTAssertLessThan(try colour(in: window, at: CGPoint(x: 50, y: 80)).greenComponent, 0.5)
        }
    }

    /// Sent back before the container had left, and when the app was too busy to draw it coming home:
    /// it has nothing to say then, and the card must not stay hidden for that.
    func testTheCardComesBackWhateverBecomesOfTheContainer() throws {
        let model = Model()
        let window = window(model)
        defer { window.close() }
        for delay in [0, 0.001, 0.008] {
            model.isPresented = true
            if delay > 0 { wait(delay) }
            model.isPresented = false
            wait(0.7)
            XCTAssertLessThan(try colour(in: window, at: CGPoint(x: 50, y: 80)).greenComponent, 0.5, "after \(delay)")
        }
        model.isPresented = true
        wait(0.7)
        model.isPresented = false
        wait(0.03)
        Thread.sleep(forTimeInterval: 0.6)
        wait(0.6)
        XCTAssertLessThan(try colour(in: window, at: CGPoint(x: 50, y: 80)).greenComponent, 0.5, "after a stall")
    }

    /// Closing a page and moving what it came from are often one change: something new above it in a list.
    func testItGoesToWhereTheCardIsByNow() throws {
        let model = Model()
        let window = window(model)
        defer { window.close() }
        model.isPresented = true
        wait(0.7)
        let panel = try XCTUnwrap(window.childWindows?.first)
        model.isPresented = false
        model.leading = 250
        var last: CGFloat?
        while window.childWindows?.isEmpty == false {
            wait(0.01)
            let image = try picture(of: panel)
            let row = Int(80 * CGFloat(image.pixelsHigh) / image.size.height)
            let left = stride(from: 0, to: image.pixelsWide, by: 4).first { image.colorAt(x: $0, y: row)?.alphaComponent ?? 0 > 0.9 }
            if let left { last = CGFloat(left) * image.size.width / CGFloat(image.pixelsWide) }
        }
        XCTAssertGreaterThan(try XCTUnwrap(last), 200, "it was heading for 30")
    }

    /// The screen under it can be used from the moment the page is closed.
    func testOnItsWayHomeItLetsClicksThrough() throws {
        let model = Model()
        let window = window(model)
        defer { window.close() }
        model.isPresented = true
        wait(0.3)
        let panel = try XCTUnwrap(window.childWindows?.first)
        XCTAssertFalse(panel.ignoresMouseEvents)
        model.isPresented = false
        wait(0.1)
        XCTAssertTrue(panel.ignoresMouseEvents)
    }

    func testReopenedOnTheWayBackItStays() throws {
        let model = Model()
        let window = window(model)
        defer { window.close() }
        // The last of these is after the container is home and before its window has gone.
        for delay in [0.1, 0.44] {
            model.isPresented = true
            wait(0.7)
            model.isPresented = false
            wait(delay)
            model.isPresented = true
            wait(0.9)
            XCTAssertEqual(window.childWindows?.count, 1)
            let panel = try XCTUnwrap(window.childWindows?.first)
            XCTAssertGreaterThan(try colour(in: panel, at: CGPoint(x: 200, y: 200)).blueComponent, 0.8, "the page is showing")
            XCTAssertGreaterThan(try colour(in: window, at: CGPoint(x: 50, y: 80)).greenComponent, 0.9)
            model.isPresented = false
            wait(0.7)
        }
    }

    func testTheCardMayChangeWhileThePageIsOpen() throws {
        let model = Model()
        let window = window(model)
        defer { window.close() }
        model.isPresented = true
        wait(0.7)
        model.leading = 200
        model.height = 120
        wait(0.2)
        model.isPresented = false
        wait(0.7)
        XCTAssertTrue(window.childWindows?.isEmpty ?? true)
        XCTAssertLessThan(try colour(in: window, at: CGPoint(x: 220, y: 150)).greenComponent, 0.5)
    }

    func testEscapeClosesIt() throws {
        let model = Model()
        let window = window(model)
        defer { window.close() }
        model.isPresented = true
        wait(0.3)
        try XCTUnwrap(window.childWindows?.first).cancelOperation(nil)
        XCTAssertFalse(model.isPresented)
    }

    /// A page that a button on a coloured card opens is not on that card.
    func testThePageHasItsOwnContentColour() {
        final class Report { var colours: [Color] = [] }
        struct Reader: View {
            @Environment(\.expressiveContentColor) private var colour
            let report: Report
            var body: some View {
                report.colours.append(colour)
                return Color.clear
            }
        }
        let report = Report()
        let stage = ExpressiveContainerTransformStage(
            openness: 1, fixedCourse: .entering, anchor: CGRect(x: 0, y: 0, width: 50, height: 50),
            container: ExpressiveTransformedContainer(), source: Color.clear, page: Reader(report: report)
        )
        let colors = ExpressiveColors.baseline(for: .light)
        let host = NSHostingView(rootView: stage.environment(\.expressiveColors, colors).expressiveContentColor(.red))
        host.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        host.layoutSubtreeIfNeeded()
        XCTAssertEqual(report.colours.last, colors.onSurface)
    }

    /// Something on the screen under it that is drawn again and again, as a clock or a download is.
    func testAScreenThatKeepsChangingDoesNotHoldItUp() throws {
        let model = Model()
        let window = window(model)
        defer { window.close() }
        for isPresented in [true, false] {
            model.isPresented = isPresented
            for _ in 0..<70 {
                model.objectWillChange.send()
                wait(0.01)
            }
            if isPresented {
                let panel = try XCTUnwrap(window.childWindows?.first)
                XCTAssertGreaterThan(try colour(in: panel, at: CGPoint(x: 397, y: 297)).blueComponent, 0.8)
                XCTAssertEqual(model.pageSizes, [CGSize(width: 400, height: 300)])
            } else {
                XCTAssertTrue(window.childWindows?.isEmpty ?? true)
                XCTAssertLessThan(try colour(in: window, at: CGPoint(x: 50, y: 80)).greenComponent, 0.5)
            }
        }
    }

    func testWithReducedMotionTheCardStaysWhereItIs() throws {
        let model = Model()
        let window = window(model, reducesMotion: true)
        defer { window.close() }
        model.isPresented = true
        wait(0.7)
        XCTAssertLessThan(try colour(in: window, at: CGPoint(x: 50, y: 80)).greenComponent, 0.5)
        XCTAssertEqual(model.pageFrame, CGRect(x: 0, y: 0, width: 400, height: 300))
        model.isPresented = false
        wait(0.7)
        XCTAssertTrue(window.childWindows?.isEmpty ?? true)
    }
}
#endif
