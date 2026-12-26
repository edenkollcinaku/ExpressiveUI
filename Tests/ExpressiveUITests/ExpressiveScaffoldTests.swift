import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveScaffoldGeometryTests: XCTestCase {
    /// The screen of the Android demo without its status bar and its navigation bar.
    private func screen(
        _ position: ExpressiveFABPosition = .end, bar: CGFloat = 80, button: CGFloat = 56, snackbar: CGFloat = 0
    ) -> ExpressiveScaffoldGeometry {
        ExpressiveScaffoldGeometry(
            size: CGSize(width: 402, height: 826), position: position, bottomBar: CGSize(width: 402, height: bar),
            floatingActionButton: CGSize(width: button, height: button), snackbar: CGSize(width: 402, height: snackbar)
        )
    }

    func testTheButtonIsSixteenFromTheBarAndTheEdge() {
        XCTAssertEqual(screen().floatingActionButtonOrigin, CGPoint(x: 330, y: 674))
        XCTAssertEqual(screen(.start).floatingActionButtonOrigin, CGPoint(x: 16, y: 674))
        XCTAssertEqual(screen(.center).floatingActionButtonOrigin, CGPoint(x: 173, y: 674))
        XCTAssertEqual(screen(bar: 0).floatingActionButtonOrigin.y, 754)
    }

    func testAnOverlaidButtonTakesNoNoticeOfTheBar() {
        XCTAssertEqual(screen(.endOverlay).floatingActionButtonOrigin, CGPoint(x: 330, y: 754))
    }

    func testTheSnackbarIsAboveWhateverIsThere() {
        XCTAssertEqual(screen(snackbar: 72).snackbarOrigin.y, 674 - 72)
        XCTAssertEqual(screen(button: 0, snackbar: 72).snackbarOrigin.y, 746 - 72)
        XCTAssertEqual(screen(bar: 0, button: 0, snackbar: 72).snackbarOrigin.y, 826 - 72)
        XCTAssertEqual(screen(.endOverlay, snackbar: 72).snackbarOrigin.y, 754 - 72)
    }

    func testTheBarIsAtTheBottom() {
        XCTAssertEqual(screen().bottomBarOrigin, CGPoint(x: 0, y: 746))
    }
}

#if os(macOS)
@MainActor
final class ExpressiveScaffoldScreenTests: XCTestCase {
    private final class Bars: ObservableObject {
        @Published var bottom: CGFloat = 80
    }

    private struct Screen: View {
        @ObservedObject var bars: Bars
        let laidOut: (EdgeInsets, CGSize) -> Void

        var body: some View {
            ExpressiveScaffold { insets in
                GeometryReader { proxy in
                    let _ = laidOut(insets, proxy.size)
                    Color.clear
                }
            } topBar: {
                if bars.bottom > 0 { Color.red.frame(height: 64) }
            } bottomBar: {
                if bars.bottom > 0 { Color.red.frame(height: bars.bottom) }
            }
        }
    }

    func testTheContentIsToldWhatIsCovered() {
        let bars = Bars()
        var insets = EdgeInsets(), size = CGSize.zero
        let window = offscreenWindow(Screen(bars: bars) { (insets, size) = ($0, $1) }, size: CGSize(width: 300, height: 500))
        defer { window.close() }
        settle(0.1)
        XCTAssertEqual(size, CGSize(width: 300, height: 500), "behind the bars")
        XCTAssertEqual(insets, EdgeInsets(top: 64, leading: 0, bottom: 80, trailing: 0))

        bars.bottom = 20
        settle(0.1)
        XCTAssertEqual(insets.bottom, 20, "a bar on its way out gives its room up")

        bars.bottom = 0
        settle(0.1)
        XCTAssertEqual(insets, EdgeInsets())
    }
}
#endif
