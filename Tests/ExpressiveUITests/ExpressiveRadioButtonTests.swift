import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveRadioButtonTests: XCTestCase {
    private let rect = CGRect(x: 0, y: 0, width: 20, height: 20)

    // MARK: The dot

    /// `RadioButtonDotSize` is 12, and Compose takes half a stroke off what it draws.
    func testTheDotIsTenAcross() {
        let dot = ExpressiveRadioDot(radius: ExpressiveRadioDot.selectedRadius).path(in: rect)
        XCTAssertEqual(dot.boundingRect, CGRect(x: 5, y: 5, width: 10, height: 10))
    }

    /// The spring that takes it away goes below nothing.
    func testThereIsNoDotUntilItIsWiderThanTheStroke() {
        for radius in [-0.4, 0, 0.5, 1] as [CGFloat] {
            XCTAssertTrue(ExpressiveRadioDot(radius: radius).path(in: rect).isEmpty, "\(radius)")
        }
        XCTAssertFalse(ExpressiveRadioDot(radius: 1.1).path(in: rect).isEmpty)
    }

    func testTheDotStaysInTheMiddleOfWhereverItIs() {
        let dot = ExpressiveRadioDot(radius: 6).path(in: rect.offsetBy(dx: 7, dy: 3)).boundingRect
        XCTAssertEqual(dot.midX, 17)
        XCTAssertEqual(dot.midY, 13)
    }

    // MARK: Colours

    private let theme = ExpressiveColors.baselineLight

    func testColoursAreTheTokens() {
        let colors = ExpressiveRadioButtonColors()
        XCTAssertEqual(colors.color(isSelected: true, isEnabled: true, theme: theme), theme.primary)
        XCTAssertEqual(colors.color(isSelected: false, isEnabled: true, theme: theme), theme.onSurfaceVariant)
        for isSelected in [true, false] {
            XCTAssertEqual(
                colors.color(isSelected: isSelected, isEnabled: false, theme: theme),
                theme.onSurface.opacity(0.38)
            )
        }
    }

    func testAnOverrideKeepsToItsState() {
        let colors = ExpressiveRadioButtonColors(selected: .red, disabledUnselected: .blue)
        XCTAssertEqual(colors.color(isSelected: true, isEnabled: true, theme: theme), .red)
        XCTAssertEqual(colors.color(isSelected: true, isEnabled: false, theme: theme), theme.onSurface.opacity(0.38))
        XCTAssertEqual(colors.color(isSelected: false, isEnabled: false, theme: theme), .blue)
        XCTAssertEqual(colors.color(isSelected: false, isEnabled: true, theme: theme), theme.onSurfaceVariant)
    }

    // MARK: Layout

    @MainActor
    private func size(_ view: some View) -> CGSize? {
        ImageRenderer(content: view).cgImage.map { CGSize(width: $0.width, height: $0.height) }
    }

    @MainActor
    func testTheTouchTargetIsPartOfTheLayoutAndADisplayHasNone() {
        XCTAssertEqual(size(ExpressiveRadioButton(isSelected: true, action: {})), CGSize(width: 48, height: 48))
        XCTAssertEqual(size(ExpressiveRadioButton(isSelected: true, action: nil)), CGSize(width: 24, height: 24))
    }

    @MainActor
    func testAGroupIsRowsOfFiftySix() {
        func group(_ count: Int) -> some View {
            ExpressiveRadioGroup(selection: .constant(0), values: Array(0..<count)) { Text(verbatim: "\($0)") }
                .frame(width: 300)
        }
        XCTAssertEqual(size(group(1)), CGSize(width: 300, height: 56))
        XCTAssertEqual(size(group(3)), CGSize(width: 300, height: 168))
        // Nothing to draw is no image at all.
        XCTAssertNil(size(group(0)))
    }
}
