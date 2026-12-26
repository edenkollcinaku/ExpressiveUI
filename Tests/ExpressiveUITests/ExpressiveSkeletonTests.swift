import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveSkeletonTests: XCTestCase {
    func testThePulseCrossesAndRests() throws {
        let start = Date(timeIntervalSinceReferenceDate: 3000)
        XCTAssertEqual(try XCTUnwrap(ExpressiveSkeletonPulse.position(at: start)), -ExpressiveSkeletonPulse.width, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(ExpressiveSkeletonPulse.position(at: start.addingTimeInterval(0.999))), 1, accuracy: 0.01)
        XCTAssertNil(ExpressiveSkeletonPulse.position(at: start.addingTimeInterval(1.2)))
        XCTAssertNotNil(ExpressiveSkeletonPulse.position(at: start.addingTimeInterval(ExpressiveSkeletonPulse.period + 0.01)))
        // Before the reference date time runs the same way.
        XCTAssertNotNil(ExpressiveSkeletonPulse.position(at: Date(timeIntervalSinceReferenceDate: -1.4)))
        XCTAssertNil(ExpressiveSkeletonPulse.position(at: Date(timeIntervalSinceReferenceDate: -0.1)))
    }
}

#if os(macOS)
import AppKit

@MainActor
final class ExpressiveSkeletonLayoutTests: XCTestCase {
    private func height<V: View>(_ view: V) -> CGFloat {
        NSHostingController(rootView: view).sizeThatFits(in: CGSize(width: 188, height: 1000)).height
    }

    /// Redacted text is wider than the text it stands for, and may need a line more.
    func testTheShapesHaveTheRoomTheyNeed() {
        let text = Text(verbatim: "Twelve nights on a rock, and what there was to eat there.").font(.system(size: 14))
        XCTAssertGreaterThanOrEqual(height(text.expressiveSkeleton(true)), height(text.redacted(reason: .placeholder)))
        XCTAssertGreaterThanOrEqual(height(text.expressiveSkeleton(true)), height(text))
        XCTAssertEqual(height(text.expressiveSkeleton(false)), height(text))
    }

    /// From the top left, and from the top right in a right-to-left layout.
    func testThePulseStartsWhereReadingDoes() throws {
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            // The middle of the band, its strongest, is on the first corner.
            let band = ZStack {
                Color.black
                ExpressiveSkeletonBand(position: -ExpressiveSkeletonPulse.width / 2)
            }
            .frame(width: 100, height: 100)
            .environment(\.expressiveColors, .baseline(for: .light))
            .environment(\.layoutDirection, direction)
            let host = NSHostingView(rootView: band)
            host.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
            host.layoutSubtreeIfNeeded()
            let image = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: image)
            func light(_ x: Int, _ y: Int) -> CGFloat { image.colorAt(x: x, y: y)?.brightnessComponent ?? -1 }
            let (last, middle) = (image.pixelsWide - 3, image.pixelsWide / 2)
            let (left, right) = (light(2, 2), light(last, 2))
            if direction == .leftToRight { XCTAssertGreaterThan(left, right + 0.3) } else { XCTAssertGreaterThan(right, left + 0.3) }
            XCTAssertLessThan(light(middle, last), 0.05, "it has not come this far")
        }
    }

    func testItKeepsTheContentsStateFromLoadingToLoaded() {
        final class Model: ObservableObject {
            @Published var isLoading = true
            var identities: Set<UUID> = []
        }
        struct Content: View {
            @State private var id = UUID()
            let model: Model
            var body: some View {
                if !model.isLoading { model.identities.insert(id) }
                return Color.red.onAppear { model.identities.insert(id) }
            }
        }
        struct Harness: View {
            @ObservedObject var model: Model
            var body: some View { Content(model: model).expressiveSkeleton(model.isLoading) }
        }
        let model = Model()
        let host = NSHostingView(rootView: Harness(model: model))
        host.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        let before = model.identities
        XCTAssertLessThanOrEqual(before.count, 2, "itself, and once more as shapes")
        model.isLoading = false
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        XCTAssertEqual(model.identities, before, "nothing is made anew when it has loaded")
    }

    func testItIsOneElementAndThenItsContent() {
        final class Model: ObservableObject { @Published var isLoading = true }
        struct Harness: View {
            @ObservedObject var model: Model
            var body: some View {
                VStack {
                    Text(verbatim: "Title")
                    Text(verbatim: "Ornament").accessibilityHidden(true)
                }
                .expressiveSkeleton(model.isLoading, label: Text(verbatim: "Loading"))
            }
        }
        let model = Model()
        let window = offscreenWindow(Harness(model: model), size: CGSize(width: 300, height: 300))
        defer { window.close() }
        XCTAssertEqual(accessibleWords(in: window), ["Loading"])
        model.isLoading = false
        settle(0.6)
        XCTAssertEqual(accessibleWords(in: window), ["Title"])
    }
}
#endif
