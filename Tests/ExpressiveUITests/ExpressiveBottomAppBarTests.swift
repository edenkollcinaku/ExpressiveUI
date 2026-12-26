#if os(macOS)
import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveBottomAppBarTests: XCTestCase {
    private final class Frames {
        var bar = CGRect.zero, action = CGRect.zero, button = CGRect.zero
    }

    private func reading(_ frame: @escaping (CGRect) -> Void) -> some View {
        GeometryReader { proxy in
            let _ = frame(proxy.frame(in: .global))
            Color.clear
        }
    }

    private func lay(
        _ frames: Frames, direction: LayoutDirection = .leftToRight, behavior: ExpressiveToolbarScrollBehavior? = nil
    ) -> NSWindow {
        let window = offscreenWindow(
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                ExpressiveBottomAppBar(scrollBehavior: behavior) {
                    Button("Check", systemImage: "checkmark") {}
                        .background(reading { frames.action = $0 })
                } floatingActionButton: {
                    Button("Add", systemImage: "plus") {}
                        .background(reading { frames.button = $0 })
                }
                .background(reading { frames.bar = $0 })
            }
            .environment(\.layoutDirection, direction),
            size: CGSize(width: 402, height: 400)
        )
        settle(0.1)
        return window
    }

    func testWhereThePartsAre() {
        let frames = Frames()
        let window = lay(frames)
        defer { window.close() }
        XCTAssertEqual(frames.bar.height, 80)
        XCTAssertEqual(frames.action.midX, 4 + 24, accuracy: 0.5)
        // The content padding is 4 at the top and nothing at the bottom.
        XCTAssertEqual(frames.action.midY - frames.bar.minY, 42, accuracy: 0.5)
        XCTAssertEqual(frames.button.maxX, 402 - 16, accuracy: 0.5)
        XCTAssertEqual(frames.button.minY - frames.bar.minY, 12, accuracy: 0.5)
        XCTAssertEqual(frames.button.height, 56)
    }

    func testRightToLeft() {
        let frames = Frames()
        let window = lay(frames, direction: .rightToLeft)
        defer { window.close() }
        XCTAssertEqual(frames.action.midX, 402 - 28, accuracy: 0.5)
        XCTAssertEqual(frames.button.minX, 16, accuracy: 0.5)
    }

    /// The content gets the room, so it is the layout that becomes less, and what is in the bar goes down
    /// with its upper edge.
    func testABarOnItsWayOutGivesUpItsRoom() {
        let frames = Frames()
        let behavior = ExpressiveToolbarScrollBehavior()
        let window = lay(frames, behavior: behavior)
        defer { window.close() }
        behavior.drag(-30)
        settle(0.1)
        XCTAssertEqual(frames.bar.height, 50, accuracy: 0.5)
        XCTAssertEqual(frames.bar.maxY, 400, accuracy: 0.5)
        XCTAssertEqual(frames.button.minY - frames.bar.minY, 12, accuracy: 0.5)
        XCTAssertEqual(behavior.state.collapsedFraction, 30 / -behavior.state.offsetLimit, accuracy: 0.001)

        behavior.drag(-100)
        settle(0.1)
        XCTAssertEqual(frames.bar.height, 0, accuracy: 0.5)
        XCTAssertEqual(behavior.state.collapsedFraction, 1)
        XCTAssertTrue(behavior.isHidden)
    }
}
#endif
