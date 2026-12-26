#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import ExpressiveUI

/// What the switch, the checkbox and the radio button have to do alike.
@MainActor
final class ExpressiveSelectionTests: XCTestCase {
    private final class Model: ObservableObject {
        @Published var isEnabled = true
    }

    /// 100pt apart, each drawn at the leading edge of its own hundred.
    private struct Page: View {
        @ObservedObject var model: Model

        var body: some View {
            HStack(spacing: 0) {
                Group {
                    Toggle(isOn: .constant(false)) { EmptyView() }.toggleStyle(.expressive).fixedSize()
                    Toggle(isOn: .constant(false)) { EmptyView() }.toggleStyle(.expressiveCheckbox)
                    ExpressiveRadioButton(isSelected: false) {}
                }
                .frame(width: 100, alignment: .leading)
            }
            .frame(width: 300, height: 48)
            .background(Color.white)
            .expressiveColors(.baselineLight)
            .disabled(!model.isEnabled)
        }
    }

    /// The outline of each control, halfway up.
    private func outlines(in window: NSWindow) throws -> [CGFloat] {
        let view = try XCTUnwrap(window.contentView)
        let picture = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: picture)
        let scale = CGFloat(picture.pixelsWide) / view.bounds.width
        return try [1, 115, 215].map { x in
            try XCTUnwrap(picture.colorAt(x: Int(x * scale), y: Int(24 * scale))).redComponent
        }
    }

    /// Compose snaps: "there should be no animations between enabled / disabled". That goes for a
    /// `withAnimation` around the whole form too.
    func testNothingFadesBetweenEnabledAndDisabled() throws {
        let model = Model()
        let window = offscreenWindow(Page(model: model), size: CGSize(width: 300, height: 48))
        defer { window.close() }
        let enabled = try outlines(in: window)

        withAnimation(.linear(duration: 20)) { model.isEnabled = false }
        settle(0.1)
        let early = try outlines(in: window)
        for (before, after) in zip(enabled, early) {
            XCTAssertGreaterThan(after, before + 0.2, "still on its way from \(before)")
        }
    }
}
#endif
