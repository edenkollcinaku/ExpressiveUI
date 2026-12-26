import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveControlTests: XCTestCase {
    /// A geometry group rounds its size to pixels. Text whose edges both fall half way between two, as
    /// "9:41" does in the middle of 200pt on a 3x screen, is then given a pixel less than it needs,
    /// which can end it in an ellipsis.
    func testMovingAsOneNeverShortensALabel() {
        let shortfall = Shortfall()
        for word in ["9:41", "Tonal", "Filled", "Elevated", "100+", "Outlined", "Meta", "Send"] {
            for step in 0..<50 {
                let offset = CGFloat(step) * 0.0217
                let label = Probe(shortfall: shortfall) {
                    Text(verbatim: word).font(.system(size: 14, weight: .medium))
                }
                let renderer = ImageRenderer(
                    content: label.expressiveMovesAsOne()
                        .frame(width: 200 + offset, height: 40 + offset)
                        .padding(.leading, offset / 3)
                        .frame(width: 330, height: 110, alignment: .topLeading)
                )
                renderer.scale = 3
                XCTAssertNotNil(renderer.cgImage)
            }
        }
        XCTAssertGreaterThan(shortfall.placed, 300)
        XCTAssertEqual(shortfall.worst, 0, accuracy: 0.001)
    }
}

private final class Shortfall: @unchecked Sendable {
    var worst: CGFloat = 0
    var placed = 0
}

/// Notes how much less width its text is offered than it asked for.
private struct Probe: Layout {
    let shortfall: Shortfall

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews[0].sizeThatFits(proposal)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let wanted = subviews[0].sizeThatFits(.unspecified).width
        shortfall.placed += 1
        shortfall.worst = max(shortfall.worst, wanted - bounds.width)
        subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
