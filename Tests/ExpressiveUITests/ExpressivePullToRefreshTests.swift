import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressivePullToRefreshTests: XCTestCase {
    private var time: TimeInterval = 100
    private var refreshes = 0

    override func setUp() async throws {
        time = 100
        refreshes = 0
    }

    private func pull(isRefreshing: Bool = false) -> ExpressivePull {
        let pull = ExpressivePull(isRefreshing: isRefreshing) { [unowned self] in time }
        pull.onRefresh = { [unowned self] in refreshes += 1 }
        return pull
    }

    // MARK: - How far it comes

    /// Half the finger's speed as far as the threshold.
    func testTheIndicatorFollowsAtHalfSpeedUpToTheThreshold() {
        XCTAssertEqual(ExpressivePull.fraction(forPull: 0, threshold: 80), 0)
        XCTAssertEqual(ExpressivePull.fraction(forPull: 40, threshold: 80), 0.25)
        XCTAssertEqual(ExpressivePull.fraction(forPull: 160, threshold: 80), 1)
    }

    /// `calculateVerticalOffset` with a threshold of 80: 240 pulled is 1.4375 thresholds, and from
    /// 480 it does not move.
    func testItSlowsBeyondTheThresholdAndStopsAtTwice() {
        XCTAssertEqual(ExpressivePull.fraction(forPull: 240, threshold: 80), 1.4375, accuracy: 0.0001)
        XCTAssertEqual(ExpressivePull.fraction(forPull: 320, threshold: 80), 1.75, accuracy: 0.0001)
        XCTAssertEqual(ExpressivePull.fraction(forPull: 480, threshold: 80), 2, accuracy: 0.0001)
        XCTAssertEqual(ExpressivePull.fraction(forPull: 5000, threshold: 80), 2, accuracy: 0.0001)
        XCTAssertEqual(ExpressivePull.fraction(forPull: 50, threshold: 0), 0, "a threshold of nothing")
    }

    // MARK: - What the pull takes from the scroll view

    func testUpwardMovementIsTakenOffThePullFirst() {
        let pull = pull()
        XCTAssertEqual(pull.drag(by: -30), 0, "nothing pulled: it is the scroll view's")
        XCTAssertEqual(pull.drag(by: 100), 100)
        XCTAssertEqual(pull.fraction, 0.625)
        XCTAssertEqual(pull.drag(by: -60), -60)
        XCTAssertEqual(pull.drag(by: -60), -40, "the last 20 scrolls the content")
        XCTAssertEqual(pull.distance, 0)
        XCTAssertEqual(pull.fraction, 0)
    }

    func testNothingIsPulledWhenDisabledOrRefreshing() {
        let disabled = pull()
        disabled.isEnabled = false
        XCTAssertFalse(disabled.canPull)
        XCTAssertEqual(disabled.drag(by: 100), 0)
        XCTAssertEqual(disabled.fraction, 0)

        let refreshing = pull(isRefreshing: true)
        XCTAssertFalse(refreshing.canPull)
        XCTAssertEqual(refreshing.fraction, 1, "it opens at the threshold")
        XCTAssertEqual(refreshing.drag(by: 100), 0)
        refreshing.release()
        XCTAssertEqual(refreshing.fraction, 1)
        XCTAssertEqual(refreshes, 0)
    }

    // MARK: - Letting go

    func testLettingGoBeforeTheThresholdDoesNotRefresh() {
        let pull = pull()
        pull.drag(by: 160)
        pull.release()
        XCTAssertEqual(refreshes, 0, "exactly at the threshold is not beyond it")
        XCTAssertEqual(pull.fraction, 0)
        XCTAssertEqual(pull.distance, 0)
    }

    func testLettingGoBeyondTheThresholdRefreshesOnce() {
        let pull = pull()
        pull.drag(by: 170)
        pull.release()
        pull.release()
        XCTAssertEqual(refreshes, 1)
        XCTAssertEqual(pull.fraction, 0, "it goes back up unless a refresh begins")

        pull.refreshingChanged(to: true)
        XCTAssertEqual(pull.fraction, 1)
        pull.refreshingChanged(to: false)
        XCTAssertEqual(pull.fraction, 0)
    }

    /// Compose takes no notice of a finger until the indicator has come to rest, so that it does not
    /// jump out of the middle of its animation.
    func testNothingIsPulledWhileTheIndicatorSettles() {
        let pull = pull()
        pull.drag(by: 100)
        pull.release()
        time += 0.1
        XCTAssertEqual(pull.drag(by: 50), 0)
        time += 0.1
        XCTAssertEqual(pull.drag(by: 50), 50)
    }

    /// Left where it was, the indicator would hang over the content for good.
    func testAPullCutShortGoesBackUp() {
        let disabled = pull()
        disabled.drag(by: 100)
        disabled.isEnabled = false
        XCTAssertEqual(disabled.drag(by: 50), 0)
        disabled.release()
        XCTAssertEqual(disabled.fraction, 0)

        let removed = pull()
        removed.drag(by: 300)
        removed.cancel()
        XCTAssertEqual(removed.fraction, 0)
        XCTAssertEqual(removed.distance, 0)
        XCTAssertEqual(refreshes, 0, "nobody let go of it")

        let refreshing = pull(isRefreshing: true)
        refreshing.cancel()
        XCTAssertEqual(refreshing.fraction, 1)
    }

    func testOnRefreshMayStartTheRefreshAtOnce() {
        let pull = pull()
        pull.onRefresh = { pull.refreshingChanged(to: true) }
        pull.drag(by: 200)
        pull.release()
        XCTAssertEqual(pull.fraction, 1)
    }

    // MARK: - From outside

    func testAPositionIsReadAndMovedFromOutside() {
        let position = ExpressivePullToRefreshPosition()
        var changes = 0
        let watching = position.objectWillChange.sink { changes += 1 }
        defer { watching.cancel() }

        position.pull.drag(by: 80)
        XCTAssertEqual(position.distanceFraction, 0.5)
        XCTAssertEqual(changes, 1)

        position.animateToThreshold()
        XCTAssertEqual(position.distanceFraction, 1)
        XCTAssertGreaterThan(changes, 1)

        position.snap(to: 0.4)
        XCTAssertEqual(position.distanceFraction, 0.4)
        XCTAssertFalse(position.isAnimating)
        position.snap(to: .nan)
        XCTAssertEqual(position.distanceFraction, 0.4)
        position.snap(to: -1)
        XCTAssertEqual(position.distanceFraction, 0)

        position.snap(to: 1.5)
        position.animateToHidden()
        XCTAssertEqual(position.distanceFraction, 0)
    }

    #if os(macOS)
    private final class Page: ObservableObject {
        @Published var isRefreshing: Bool
        init(isRefreshing: Bool) { self.isRefreshing = isRefreshing }
    }

    /// A page that is pushed down by the pull, and an indicator that comes down beside it.
    private struct Pushed: View {
        @ObservedObject var page: Page
        @ObservedObject var position: ExpressivePullToRefreshPosition

        var body: some View {
            Color.white
                .expressivePullToRefresh(
                    isRefreshing: page.isRefreshing, position: position, animation: .linear(duration: 1), onRefresh: {}
                ) { state in
                    Color.black.frame(width: 10, height: 10).offset(y: state.distanceFraction * 80)
                }
                .overlay(alignment: .topLeading) {
                    Color.black.frame(width: 10, height: 10).offset(y: position.distanceFraction * 80)
                }
                .ignoresSafeArea()
        }
    }

    private func show(_ page: Page, _ position: ExpressivePullToRefreshPosition) -> NSWindow {
        offscreenWindow(Pushed(page: page, position: position), size: CGSize(width: 200, height: 200))
    }

    /// How far down the black square is that is under `x`.
    private func drop(at x: CGFloat, in window: NSWindow) throws -> CGFloat {
        let ys = try stride(from: CGFloat(0), to: 200, by: 1).filter { y in
            try colour(at: CGRect(x: x, y: y + 0.5, width: 0, height: 0), in: window).redComponent < 0.5
        }
        return try XCTUnwrap(ys.first)
    }

    /// Whatever is worked out from the position moves in the animation that moves the indicator.
    func testThePageMovesWithTheIndicator() throws {
        let page = Page(isRefreshing: false), position = ExpressivePullToRefreshPosition()
        let window = show(page, position)
        defer { window.close() }
        XCTAssertEqual(position.distanceFraction, 0)
        XCTAssertEqual(try drop(at: 5, in: window), 0)

        for start in [{ position.animateToThreshold() }, { page.isRefreshing = true }] {
            start()
            settle(0.3)
            XCTAssertTrue(position.isAnimating)
            XCTAssertEqual(position.distanceFraction, 1, "it is where the indicator is going")
            let page = try drop(at: 5, in: window), indicator = try drop(at: 100, in: window)
            XCTAssertGreaterThan(page, 5)
            XCTAssertLessThan(page, 75)
            XCTAssertEqual(page, indicator, accuracy: 15)
            for _ in 0..<100 where position.isAnimating { settle(0.05) }
            XCTAssertFalse(position.isAnimating)
            XCTAssertEqual(try drop(at: 5, in: window), 80, accuracy: 1)
            XCTAssertEqual(try drop(at: 100, in: window), 80, accuracy: 1)
            position.snap(to: 0)
            settle(0.1)
            XCTAssertEqual(try drop(at: 5, in: window), 0, "it is put there at once")
        }
    }

    /// `onAttach` puts the indicator where it belongs, with no animation.
    func testAPositionFromOutsideStartsAtTheThresholdDuringARefresh() {
        let page = Page(isRefreshing: true), position = ExpressivePullToRefreshPosition()
        let window = show(page, position)
        defer { window.close() }
        XCTAssertEqual(position.distanceFraction, 1)
        XCTAssertFalse(position.isAnimating)
        page.isRefreshing = false
        for _ in 0..<100 where position.distanceFraction > 0 || position.isAnimating { settle(0.05) }
        XCTAssertEqual(position.distanceFraction, 0)
    }
    #endif

    // MARK: - The arrow

    func testTheArrowWindsUpOnlyAfterTwoFifthsOfThePull() {
        let early = ExpressivePullArrow(progress: 0.4)
        XCTAssertEqual(early.start, early.end, accuracy: 0.0001)
        XCTAssertEqual(early.scale, 0, accuracy: 0.0001)
        XCTAssertTrue(ExpressivePullArrow(progress: 0).arc(in: CGSize(width: 16, height: 16)).isEmpty)
        XCTAssertTrue(ExpressivePullArrow(progress: 0).head(in: CGSize(width: 16, height: 16)).isEmpty)
    }

    /// `ArrowValues(1f)` and `ArrowValues(2f)`.
    func testTheArrowIsFourFifthsOfACircleAtTheThresholdAndTurnsBeyondIt() {
        let whole = ExpressivePullArrow(progress: 1)
        XCTAssertEqual(whole.start, 27, accuracy: 0.0001)
        XCTAssertEqual(whole.end, 27 + 288, accuracy: 0.0001)
        XCTAssertEqual(whole.scale, 1)
        let beyond = ExpressivePullArrow(progress: 2)
        XCTAssertEqual(beyond.start, 27 + 0.75 * 180, accuracy: 0.0001)
        XCTAssertEqual(beyond.end - beyond.start, 288, accuracy: 0.0001)
    }

    /// It is drawn in the 16pt the spinner has, stroke included, but for the arrowhead.
    func testTheArcFitsWhereTheSpinnerGoes() {
        for progress in [0.7, 1, 1.5, 2] {
            let bounds = ExpressivePullArrow(progress: progress).arc(in: CGSize(width: 16, height: 16)).boundingRect
            XCTAssertGreaterThanOrEqual(bounds.minX, 1.25 - 0.01)
            XCTAssertLessThanOrEqual(bounds.maxX, 14.75 + 0.01)
        }
    }

    // MARK: - What is drawn

    private func pixels(_ state: ExpressivePullToRefreshState) throws -> (shown: Int, topmost: Int?) {
        let page = Color.white
            .frame(width: 100, height: 220)
            .overlay(alignment: .top) {
                ExpressivePullToRefreshIndicatorBox(state, containerColor: .black, elevation: .level0) { Color.black }
            }
            .padding(.top, 60)
            .background(Color.white)
        let renderer = ImageRenderer(content: page)
        renderer.scale = 1
        let image = try XCTUnwrap(renderer.cgImage)
        var bytes = [UInt8](repeating: 0, count: image.width * image.height)
        let context = try XCTUnwrap(CGContext(
            data: &bytes, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
        ))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let dark = bytes.indices.filter { bytes[$0] < 128 }
        return (dark.count, dark.first.map { $0 / image.width - 60 })
    }

    /// Out of sight at rest, half out from under the edge at a quarter, and with its lower edge at
    /// 80 at the threshold. Nothing is ever drawn above the content.
    func testTheBoxComesOutFromUnderTheTopEdge() throws {
        XCTAssertEqual(try pixels(.init(distanceFraction: 0, isRefreshing: false)).shown, 0)
        let quarter = try pixels(.init(distanceFraction: 0.25, isRefreshing: false))
        XCTAssertEqual(quarter.topmost, 0)
        XCTAssertEqual(Double(quarter.shown), .pi * 200, accuracy: 25)
        let threshold = try pixels(.init(distanceFraction: 1, isRefreshing: false))
        XCTAssertEqual(threshold.topmost, 40)
        XCTAssertEqual(Double(threshold.shown), .pi * 400, accuracy: 40)
    }
}

#if os(macOS)
/// What is really drawn, a frame or two after a change.
@MainActor
final class ExpressivePullToRefreshDrawingTests: XCTestCase {
    private final class Pulled: ObservableObject {
        @Published var fraction = 0.9
    }

    private struct Page: View {
        @ObservedObject var pulled: Pulled

        var body: some View {
            ExpressivePullToRefreshIndicator(
                ExpressivePullToRefreshState(distanceFraction: pulled.fraction, isRefreshing: false),
                color: .black, containerColor: .white
            )
            .frame(width: 100, height: 200, alignment: .top)
            .background(Color.blue)
        }
    }

    /// At the threshold the arrow darkens, and what darkens it must not be what moves it as well: it
    /// would come trailing after its circle.
    func testTheArrowStaysInItsCircleAtTheThreshold() throws {
        let pulled = Pulled()
        let window = offscreenWindow(Page(pulled: pulled), size: CGSize(width: 100, height: 200))
        defer { window.close() }
        settle(0.3)

        pulled.fraction = 1.6
        settle(0.02)
        let early = try XCTUnwrap(arrow(in: window))
        settle(0.6)
        let late = try XCTUnwrap(arrow(in: window))
        XCTAssertEqual(early.midY, late.midY, accuracy: 1)
        XCTAssertEqual(early.height, late.height, accuracy: 1.5)
    }

    /// The box around everything grey or black: the page is blue and the circle is white.
    private func arrow(in window: NSWindow) -> CGRect? {
        guard let bitmap = drawing(of: window) else { return nil }
        let scale = CGFloat(bitmap.pixelsHigh) / bitmap.size.height
        var box = CGRect.null
        for y in 0..<bitmap.pixelsHigh {
            for x in 0..<bitmap.pixelsWide {
                guard let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                let isGrey = abs(color.redComponent - color.blueComponent) < 0.1
                if isGrey, color.redComponent < 0.75 {
                    box = box.union(CGRect(x: CGFloat(x), y: CGFloat(y), width: 1, height: 1))
                }
            }
        }
        return box.isNull ? nil : box.applying(CGAffineTransform(scaleX: 1 / scale, y: 1 / scale))
    }
}
#endif
