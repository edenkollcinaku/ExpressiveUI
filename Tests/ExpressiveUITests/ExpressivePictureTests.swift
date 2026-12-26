#if canImport(AppKit)
import SwiftUI
import XCTest
@testable import ExpressiveUI

/// `ImageRenderer` draws a yellow warning sign where a platform view would be.
@MainActor final class ExpressivePictureTests: XCTestCase {
    private struct Item: Identifiable { let id: Int }

    /// The share of a view's picture that is the yellow of the sign.
    private func warningSign(in view: some View) throws -> Double {
        let picture = try XCTUnwrap(ImageRenderer(content: view.padding(8).frame(width: 360)).cgImage)
        let bitmap = NSBitmapImageRep(cgImage: picture)
        var yellow = 0, all = 0
        for x in stride(from: 0, to: bitmap.pixelsWide, by: 4) {
            for y in stride(from: 0, to: bitmap.pixelsHigh, by: 4) {
                let colour = try XCTUnwrap(bitmap.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB))
                all += 1
                if colour.alphaComponent > 0.5, colour.redComponent > 0.9, colour.greenComponent > 0.6,
                   colour.blueComponent < 0.3 { yellow += 1 }
            }
        }
        return Double(yellow) / Double(all)
    }

    /// The test can see a sign when there is one.
    func testAPlatformViewIsASign() throws {
        struct Platform: NSViewRepresentable {
            func makeNSView(context: Context) -> NSView { NSView() }
            func updateNSView(_ view: NSView, context: Context) {}
        }
        XCTAssertGreaterThan(try warningSign(in: Platform().frame(height: 50)), 0.3)
        XCTAssertEqual(try warningSign(in: ExpressiveOnScreen { Platform() }.frame(height: 50)), 0)
    }

    func testAPictureOfACarouselIsOfItsItems() throws {
        let carousel = ExpressiveCarousel((0..<6).map(Item.init), layout: .multiBrowse()) { _ in Color.blue }
        XCTAssertEqual(try warningSign(in: carousel.frame(height: 100)), 0)
    }

    /// Whatever can open a layer has a platform view behind it that says where it is.
    func testAPictureOfAnAnchorIsOfTheAnchor() throws {
        let block = Color.clear.frame(height: 100)
        XCTAssertEqual(
            try warningSign(in: block.expressivePresentation(isPresented: .constant(false), exitDuration: 0) { Text("") }), 0
        )
        let submenu = ExpressiveMenuGroup(items: [ExpressiveMenuItem("Line spacing") {}])
        let menu = ExpressiveMenu(groups: [.init(items: [ExpressiveMenuItem("Align", submenu: [submenu])])])
        XCTAssertEqual(try warningSign(in: menu), 0)
    }

    func testAPictureOfAControlIsOfTheControl() throws {
        XCTAssertEqual(try warningSign(in: Button("Save") {}.buttonStyle(.expressive)), 0)
        XCTAssertEqual(try warningSign(in: Toggle("On", isOn: .constant(true)).toggleStyle(.expressive)), 0)
        XCTAssertEqual(try warningSign(in: ExpressiveFilterChip("Vegan", isSelected: .constant(true))), 0)
    }

    func testAPictureOfAScrollFieldIsOfTheField() throws {
        XCTAssertEqual(try warningSign(in: ExpressiveScrollField("Hour", selection: .constant(12), in: 0...23)), 0)
    }

    /// Before iOS 18 the bar has a platform view of its own to read the scroll view with.
    func testAScrollbarDoesNotShowInAPicture() throws {
        let content = ScrollView { Text("Row") }.expressiveScrollbar(fades: false)
        XCTAssertEqual(
            try warningSign(in: content.environment(\.expressiveWatchesPlatformScrollView, true).frame(height: 100)), 0
        )
    }
}
#endif
