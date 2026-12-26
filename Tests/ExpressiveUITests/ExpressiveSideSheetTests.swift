import SwiftUI
import XCTest

@testable import ExpressiveUI

/// Hosts a view in a window that is never shown, which is enough for it to be laid out.
@MainActor
final class SideSheetLayoutTests: XCTestCase {
    #if canImport(AppKit)
    private final class Widths { var page: CGFloat = 0 }

    private func pageWidth(
        isPresented: Bool, width: CGFloat = 256, isDetached: Bool = false, direction: LayoutDirection = .leftToRight
    ) -> CGFloat {
        let widths = Widths()
        let page = GeometryReader { proxy -> Color in
            widths.page = proxy.size.width
            return .clear
        }
        .expressiveSideSheet(
            "Details", isPresented: .constant(isPresented), kind: .standard, width: width, isDetached: isDetached
        ) { Text("Content") }
        .environment(\.layoutDirection, direction)
        .frame(width: 1000, height: 600)
        let host = NSHostingView(rootView: page)
        host.frame = CGRect(x: 0, y: 0, width: 1000, height: 600)
        for _ in 0..<5 {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
        return widths.page
    }

    func testThePageMakesRoom() {
        XCTAssertEqual(pageWidth(isPresented: true), 744, accuracy: 0.5)
        XCTAssertEqual(pageWidth(isPresented: true, direction: .rightToLeft), 744, accuracy: 0.5)
        XCTAssertEqual(pageWidth(isPresented: false), 1000, accuracy: 0.5)
    }

    func testActionsThatDoNotFitGoUnderEachOther() {
        for (width, isInARow) in [(CGFloat(80), true), (140, false)] {
            let log = layOut(in: CGSize(width: 1000, height: 600)) { log in
                Color.clear.expressiveSideSheet("Details", isPresented: .constant(true), kind: .standard) {
                    Color.clear
                } actions: {
                    Color.red.frame(width: width, height: 40).logFrame("first", to: log)
                    Color.red.frame(width: width, height: 40).logFrame("second", to: log)
                }
            }
            XCTAssertEqual(log["first"].minX, 744 + 24, accuracy: 0.5)
            XCTAssertEqual(log["second"].minX, isInARow ? 744 + 24 + width + 8 : 744 + 24, accuracy: 0.5)
            XCTAssertEqual(abs(log["second"].minY - log["first"].minY), isInARow ? 0 : 48, accuracy: 0.5)
        }
    }

    func testNoWiderThan400() {
        XCTAssertEqual(pageWidth(isPresented: true, width: 900), 600, accuracy: 0.5)
        XCTAssertEqual(pageWidth(isPresented: true, width: -20), 1000, accuracy: 0.5)
    }

    func testADetachedSheetHasMarginsAsWell() {
        XCTAssertEqual(pageWidth(isPresented: true, isDetached: true), 1000 - 256 - 32, accuracy: 0.5)
    }
    #endif
}

#if canImport(AppKit)
/// A modal side sheet over a page in a window off the edge of the screen.
@MainActor
final class PresentedSideSheetTests: XCTestCase {
    private final class Model: ObservableObject {
        @Published var isPresented = false
        var frame = CGRect.zero
    }

    private struct Page: View {
        @ObservedObject var model: Model

        var body: some View {
            Color.clear.expressiveSideSheet("Filters", isPresented: $model.isPresented) {
                GeometryReader { proxy -> Color in
                    model.frame = proxy.frame(in: .global)
                    return .clear
                }
            }
        }
    }

    private func wait(_ seconds: TimeInterval, until isDone: () -> Bool) {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end, !isDone() { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
    }

    private func check(_ direction: LayoutDirection, x: CGFloat) {
        let model = Model()
        let window = NSWindow(
            contentRect: CGRect(x: -5000, y: -5000, width: 600, height: 500),
            styleMask: [.borderless], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(
            rootView: Page(model: model).environment(\.layoutDirection, direction).frame(width: 600, height: 500)
        )
        window.orderFrontRegardless()
        defer { window.close() }

        for _ in 0..<2 {
            model.isPresented = true
            wait(4) { abs(model.frame.minX - x) < 0.5 && model.frame.width > 0 }
            XCTAssertEqual(model.frame.minX, x, accuracy: 0.5)
            XCTAssertEqual(model.frame.width, 256, accuracy: 0.5)
            model.isPresented = false
            wait(4) { window.childWindows?.isEmpty != false }
            XCTAssertTrue(window.childWindows?.isEmpty != false)
            model.frame = .zero
        }
    }

    func testItComesInFromTheTrailingEdge() { check(.leftToRight, x: 344) }
    func testWhichIsTheLeftInRightToLeft() { check(.rightToLeft, x: 0) }
}
#endif
