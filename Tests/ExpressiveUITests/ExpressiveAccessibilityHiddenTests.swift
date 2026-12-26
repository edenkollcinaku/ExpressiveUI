#if os(macOS)
import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveAccessibilityHiddenTests: XCTestCase {
    private final class Model: ObservableObject {
        @Published var isHidden = false
        var identities: Set<UUID> = []
    }

    private struct Card: View {
        @ObservedObject var model: Model
        @State private var id = UUID()

        var body: some View {
            VStack {
                Text(verbatim: "Title")
                Text(verbatim: "Ornament").accessibilityHidden(true)
            }
            .onAppear { model.identities.insert(id) }
        }
    }

    private struct Harness: View {
        @ObservedObject var model: Model
        var body: some View { Card(model: model).expressiveAccessibilityHidden(model.isHidden) }
    }

    func testWhatIsHiddenInsideStaysHidden() {
        let model = Model()
        let window = offscreenWindow(Harness(model: model), size: CGSize(width: 300, height: 300))
        defer { window.close() }
        XCTAssertEqual(accessibleWords(in: window), ["Title"])
        model.isHidden = true
        XCTAssertEqual(accessibleWords(in: window), [])
        model.isHidden = false
        XCTAssertEqual(accessibleWords(in: window), ["Title"])
        XCTAssertEqual(model.identities.count, 1, "it is the same view throughout")
    }
}
#endif
