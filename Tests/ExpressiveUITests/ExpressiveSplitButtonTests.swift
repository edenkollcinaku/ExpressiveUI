import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveSplitButtonTests: XCTestCase {
    private typealias Size = ExpressiveSplitButton.Size

    // MARK: Tokens

    /// `SplitButtonXSmallTokens` to `SplitButtonXLargeTokens`.
    func testSizes() {
        let sizes: [Size] = [.extraSmall, .small, .medium, .large, .extraLarge]
        XCTAssertEqual(Size.allCases, sizes)
        XCTAssertEqual(sizes.map(\.height), [32, 40, 56, 96, 136])
        XCTAssertEqual(sizes.map(\.splitLeadingPadding.leading), [12, 16, 24, 48, 64])
        XCTAssertEqual(sizes.map(\.splitLeadingPadding.trailing), [10, 12, 24, 48, 64])
        XCTAssertEqual(sizes.map(\.splitTrailingPadding.leading), [13, 13, 15, 29, 43])
        XCTAssertEqual(sizes.map(\.splitTrailingPadding.trailing), [13, 13, 15, 29, 43])
        XCTAssertEqual(sizes.map(\.splitTrailingIconSize), [22, 22, 26, 38, 50])
    }

    // MARK: Corners

    private func corners(
        _ size: Size, isTrailing: Bool, pressed: Bool = false, expanded: Bool = false
    ) -> [CGFloat] {
        let shape = size.splitShape(isTrailing: isTrailing, isPressed: pressed, isExpanded: expanded)
        let radii = shape.radii(in: CGSize(width: size.height * 2, height: size.height))
        return [radii.topLeading, radii.topTrailing, radii.bottomLeading, radii.bottomTrailing]
    }

    func testTheHalvesAreRoundOutsideAndNearlySquareInside() {
        for (size, inner, pressed) in [
            (Size.extraSmall, 4, 8), (.small, 4, 12), (.medium, 4, 12), (.large, 8, 20), (.extraLarge, 12, 20),
        ] as [(Size, CGFloat, CGFloat)] {
            let outer = size.height / 2
            XCTAssertEqual(corners(size, isTrailing: false), [outer, inner, outer, inner])
            XCTAssertEqual(corners(size, isTrailing: true), [inner, outer, inner, outer])
            XCTAssertEqual(corners(size, isTrailing: false, pressed: true), [outer, pressed, outer, pressed])
            XCTAssertEqual(corners(size, isTrailing: true, pressed: true), [pressed, outer, pressed, outer])
            XCTAssertEqual(corners(size, isTrailing: true, expanded: true), [outer, outer, outer, outer])
        }
    }

    /// `shapeByInteraction` asks about the press first.
    func testAPressWinsOverBeingOpen() {
        XCTAssertEqual(
            corners(.small, isTrailing: true, pressed: true, expanded: true),
            corners(.small, isTrailing: true, pressed: true)
        )
    }

    // MARK: Sizes

    private func button(_ size: Size = .small, icon: String? = nil, label: LocalizedStringKey = "Label") -> ExpressiveSplitButton {
        ExpressiveSplitButton(label, systemImage: icon, size: size, isExpanded: .constant(false)) {}
    }

    func testAButtonReservesRoomForAFingerOnce() {
        XCTAssertEqual(laidOut(button(.extraSmall)).height, 48)
        XCTAssertEqual(laidOut(button(.small)).height, 48)
        XCTAssertEqual(laidOut(button(.medium)).height, 56)
        XCTAssertEqual(laidOut(button(.extraLarge)).height, 136)
        XCTAssertEqual(laidOut(button(.extraSmall).expressiveMinimumInteractiveSize(0)).height, 32)
    }

    /// Both halves have 48 at the least, and there are 2 between them.
    func testAnIconByItself() {
        let button = ExpressiveSplitButton("Edit", systemImage: "pencil", showsLabel: false, isExpanded: .constant(false)) {}
        XCTAssertEqual(laidOut(button).width, 98)
    }

    /// The arrow is there however little room there is. The label wraps, and the button grows.
    func testTheTrailingHalfComesFirst() {
        let size = laidOut(
            button(label: "A label too long for the width that there is for it"), offered: ProposedViewSize(width: 160, height: nil)
        )
        XCTAssertLessThanOrEqual(size.width, 160)
        XCTAssertGreaterThan(size.height, 48)
    }

    #if os(macOS)
    private func frames(
        _ size: Size, _ direction: LayoutDirection = .leftToRight, expanded: Bool = false
    ) -> FrameLog {
        layOut(in: CGSize(width: 500, height: 200), direction: direction) { log in
            ExpressiveSplitButton("", size: size, isExpanded: .constant(expanded)) {}
                .labelContent { Color.red.frame(width: 60, height: 20).logFrame("label", to: log) }
                .trailingContent {
                    Color.blue.frame(width: size.splitTrailingIconSize, height: 20).logFrame("arrow", to: log)
                }
                .logFrame("button", to: log)
        }
    }

    func testWhereThingsAre() {
        let frames = frames(.medium)
        XCTAssertEqual(frames["button"].width, 24 + 60 + 24 + 2 + 56, accuracy: 0.01)
        XCTAssertEqual(frames["label"].minX - frames["button"].minX, 24, accuracy: 0.01)
        // 15 of padding, less 0.11 of the difference between the corners at the two ends.
        XCTAssertEqual(frames["button"].maxX - frames["arrow"].maxX, 15 + 0.11 * 24, accuracy: 0.34)
        XCTAssertEqual(frames["label"].midY, frames["arrow"].midY, accuracy: 0.01)
    }

    func testAnOpenHalfIsSymmetricalAndSoIsItsArrow() {
        let frames = frames(.medium, expanded: true)
        XCTAssertEqual(frames["button"].maxX - frames["arrow"].maxX, 15, accuracy: 0.01)
    }

    func testRightToLeft() {
        let (ltr, rtl) = (frames(.medium), frames(.medium, .rightToLeft))
        XCTAssertEqual(rtl["button"].maxX - rtl["label"].maxX, 24, accuracy: 0.01)
        XCTAssertEqual(
            rtl["arrow"].minX - rtl["button"].minX, ltr["button"].maxX - ltr["arrow"].maxX, accuracy: 0.51
        )
    }

    /// The room around the label and the arrow, and the gap between the halves, in the caller's words.
    func testSpacingAndPaddingOfOnesOwn() {
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let frames = layOut(in: CGSize(width: 500, height: 200), direction: direction) { log in
                ExpressiveSplitButton(
                    "", size: .medium, spacing: 10,
                    leadingContentPadding: EdgeInsets(top: 30, leading: 40, bottom: 30, trailing: 5),
                    trailingContentPadding: EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 50),
                    isExpanded: .constant(true)
                ) {}
                .labelContent { Color.red.frame(width: 60, height: 40).logFrame("label", to: log) }
                .trailingContent { Color.blue.frame(width: 26, height: 20).logFrame("arrow", to: log) }
                .logFrame("button", to: log)
            }
            let (button, label, arrow) = (frames["button"], frames["label"], frames["arrow"])
            XCTAssertEqual(button.width, 40 + 60 + 5 + 10 + 20 + 26 + 50, accuracy: 0.01)
            XCTAssertEqual(button.height, 30 + 40 + 30, accuracy: 0.01)
            let isLeftToRight = direction == .leftToRight
            XCTAssertEqual(isLeftToRight ? label.minX - button.minX : button.maxX - label.maxX, 40, accuracy: 0.01)
            XCTAssertEqual(isLeftToRight ? arrow.minX - label.maxX : label.minX - arrow.maxX, 5 + 10 + 20, accuracy: 0.01)
        }
    }
    #endif
}
