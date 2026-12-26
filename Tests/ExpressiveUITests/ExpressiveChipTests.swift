import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveChipTests: XCTestCase {
    private let theme = ExpressiveColors.baselineLight

    // MARK: The row

    private func row(
        leading: CGFloat, trailing: CGFloat, arrangement: ExpressiveChipArrangement, padding: EdgeInsets = ExpressiveChipMetrics.padding
    ) -> ExpressiveChipRow {
        ExpressiveChipRow(
            leadingShown: leading, trailingShown: trailing,
            leadingWidth: 18, trailingWidth: 18,
            arrangement: arrangement, padding: padding, maximumWidth: 1000
        )
    }

    /// 8 of padding and 8 of arrangement at both ends, whether or not there is an icon.
    func testABareLabelHasSixteenAtEachEnd() {
        XCTAssertEqual(row(leading: 0, trailing: 0, arrangement: .regular).fixedWidth, 32)
        XCTAssertEqual(row(leading: 1, trailing: 0, arrangement: .regular).fixedWidth, 50)
        XCTAssertEqual(row(leading: 1, trailing: 1, arrangement: .regular).fixedWidth, 68)
    }

    /// The arrangement a morphing chip gets for the icons it has, and where its label starts.
    func testTheCompactArrangement() {
        let none = ExpressiveChipArrangement(hasLeading: false, hasTrailing: false)
        XCTAssertEqual(none, .regular)
        let leading = ExpressiveChipArrangement(hasLeading: true, hasTrailing: false)
        XCTAssertEqual(leading.labelOffset(after: 18), 22)
        XCTAssertEqual(leading.total, 12)
        let both = ExpressiveChipArrangement(hasLeading: true, hasTrailing: true)
        XCTAssertEqual(both.labelOffset(after: 18), 22)
        XCTAssertEqual(both.total, 8)
        // The gaps are the wrong way round behind an empty slot, on Android too.
        let trailing = ExpressiveChipArrangement(hasLeading: false, hasTrailing: true)
        XCTAssertEqual(trailing.labelOffset(after: 0), 4)
        XCTAssertEqual(trailing.total, 12)
    }

    /// A bouncing spring takes the slot past open, which widens it, and past shut, which does not
    /// turn it inside out.
    func testASlotOvershoots() {
        let shut = row(leading: 0, trailing: 0, arrangement: .regular).fixedWidth
        XCTAssertEqual(row(leading: 1.1, trailing: 0, arrangement: .regular).fixedWidth, shut + 19.8, accuracy: 0.001)
        XCTAssertEqual(row(leading: -0.1, trailing: -0.1, arrangement: .regular).fixedWidth, shut)
    }

    func testInputPadding() {
        func ends(_ avatar: Bool, _ leading: Bool, _ trailing: Bool) -> [CGFloat] {
            let padding = ExpressiveChipMetrics.inputPadding(
                hasAvatar: avatar, hasLeadingIcon: leading, hasTrailingIcon: trailing
            )
            return [padding.leading, padding.trailing]
        }
        XCTAssertEqual(ends(false, false, false), [4, 4])
        XCTAssertEqual(ends(false, true, false), [8, 4])
        XCTAssertEqual(ends(true, false, true), [4, 8])
        // The avatar is the one that is drawn.
        XCTAssertEqual(ends(true, true, true), [4, 8])
    }

    // MARK: Whole chips

    private func size<V: View>(_ view: V) throws -> CGSize {
        let shot = try Shot(view)
        return CGSize(width: CGFloat(shot.width) / 3, height: CGFloat(shot.height) / 3)
    }

    private var block: some View { Color.black.frame(width: 60, height: 20) }

    func testSizes() throws {
        // 32 drawn in 48.
        XCTAssertEqual(
            try size(ExpressiveAssistChip(action: {}, label: { block })), CGSize(width: 92, height: 48)
        )
        XCTAssertEqual(
            try size(ExpressiveAssistChip(action: {}, label: { block }).expressiveMinimumInteractiveSize(0)),
            CGSize(width: 92, height: 32)
        )
        // 4 + 24 + 8 + 60 + 8 + 18 + 8
        let person = ExpressiveInputChip(onRemove: {}, label: { block }, avatar: { Color.red })
        XCTAssertEqual(try size(person).width, 130)
        // 8 + 18 + 4 + 60 + 8 + 8
        let morphing = ExpressiveFilterChip(
            isSelected: .constant(true), shapes: .morphing, label: { block }, leadingIcon: { Color.red }
        )
        XCTAssertEqual(try size(morphing).width, 106)
    }

    func testSpacingAndPaddingOfYourOwn() throws {
        let chip = ExpressiveFilterChip(
            isSelected: .constant(true), spacing: 4,
            contentPadding: EdgeInsets(top: 10, leading: 1, bottom: 10, trailing: 2), label: { block }
        )
        XCTAssertEqual(try size(chip.expressiveMinimumInteractiveSize(0)), CGSize(width: 71, height: 40))
    }

    /// Material's 20pt a line, not the platform's 17.
    func testALabelThatWrapsMakesTheChipTaller() throws {
        func height(_ title: LocalizedStringKey) throws -> CGFloat {
            try size(
                ExpressiveAssistChip(title) {}.expressiveMinimumInteractiveSize(0)
                    .frame(width: 150).fixedSize(horizontal: false, vertical: true)
            ).height
        }
        XCTAssertEqual(try height("Short"), 32)
        XCTAssertEqual(try height("Long enough for two lines"), 40)
    }

    /// A chip in a line of text stands on the text's baseline, whatever is wrapped around the chip.
    func testTheLabelsBaselineIsTheChips() throws {
        let line = HStack(alignment: .firstTextBaseline, spacing: 0) {
            Color.red.frame(width: 10, height: 4).alignmentGuide(.firstTextBaseline) { $0.height }
            ExpressiveAssistChip("Date") {}
        }
        let red = try XCTUnwrap(try Shot(line).extent(alongX: false) { Int($0 >> 16) - Int($0 & 0xFF) > 128 })
        // The middle of the 48pt target is 24, and a 14pt font on a 20pt line stands about 5 below it.
        // Without a baseline of its own the chip would stand on its bottom edge, 48.
        XCTAssertEqual(red.1, 29, accuracy: 1)
    }

    /// An `if` that is not true is an empty slot, and takes up what an `EmptyView` does.
    func testEmptySlots() throws {
        let never = false
        let chip = ExpressiveFilterChip(isSelected: .constant(false), label: { block }, leadingIcon: {
            if never { Color.red }
        })
        XCTAssertEqual(try size(chip).width, 92)

        XCTAssertTrue(EmptyView().isEmptySlot)
        XCTAssertTrue((nil as Color?).isEmptySlot)
        XCTAssertTrue(Optional<EmptyView?>.some(nil).isEmptySlot)
        XCTAssertFalse(Optional(Color.red).isEmptySlot)
        XCTAssertFalse(Color.red.isEmptySlot)
    }

    /// The layout counts on one label. A slot may hold none, or several, which Compose puts in a row.
    func testALabelThatIsNotOneView() throws {
        let never = false
        XCTAssertEqual(
            try size(ExpressiveAssistChip(action: {}, label: { if never { block } }).expressiveMinimumInteractiveSize(0)),
            CGSize(width: 32, height: 32)
        )
        XCTAssertEqual(try size(ExpressiveAssistChip(action: {}, label: { block; block })).width, 152)
    }

    // MARK: States

    private func look(
        _ kind: ExpressiveChipKind, _ variant: ExpressiveChipVariant = .flat, _ colors: ExpressiveChipColors = .init(),
        selected: Bool = false, morphing: Bool = false, enabled: Bool = true
    ) -> ExpressiveChipLook {
        ExpressiveChipLook(
            kind: kind, variant: variant, colors: colors, theme: theme, surrounding: .orange,
            isSelected: selected, isMorphing: morphing, isEnabled: enabled
        )
    }

    /// The icons are where the four chips differ, and where two token files disagree.
    func testIconColours() {
        XCTAssertEqual(look(.filter).leadingIcon, theme.primary)
        XCTAssertEqual(look(.filter, morphing: true).leadingIcon, theme.onSurfaceVariant)
        XCTAssertEqual(look(.filter, selected: true).leadingIcon, theme.onSecondaryContainer)
        XCTAssertEqual(look(.input).leadingIcon, theme.onSurfaceVariant)
        XCTAssertEqual(look(.input, selected: true).leadingIcon, theme.primary)
        XCTAssertEqual(look(.assist).trailingIcon, theme.primary)
        XCTAssertEqual(look(.filter).trailingIcon, theme.onSurfaceVariant)
    }

    func testOnlyAFlatUnselectedChipIsOutlined() {
        XCTAssertEqual(look(.filter).surface.outline, [theme.outlineVariant])
        XCTAssertEqual(look(.filter, selected: true).surface.outline, [])
        XCTAssertEqual(look(.filter, .elevated).surface.outline, [])
        XCTAssertEqual(look(.filter, enabled: false).surface.outline, [theme.onSurface.opacity(0.12)])
        XCTAssertEqual(look(.filter, selected: true, enabled: false).surface.outline, [])
        XCTAssertEqual(look(.assist, .elevated, .init(outline: .red)).surface.outline, [.red])
    }

    func testDisabledContainers() {
        let faint = theme.onSurface.opacity(0.12)
        XCTAssertEqual(look(.input, enabled: false).surface.container, [.clear])
        XCTAssertEqual(look(.input, selected: true, enabled: false).surface.container, [faint])
        XCTAssertEqual(look(.assist, .elevated, enabled: false).surface.container, [faint])
    }

    /// `Surface` tints its ripple with what is legible on the container, and only the label is given
    /// the chip's own colour.
    func testTheRippleIsNotTheLabelsColour() {
        // A flat chip has no container to look up, so it is whatever is around the chip.
        XCTAssertEqual(look(.filter).surface.content, .orange)
        XCTAssertEqual(look(.filter, .elevated).surface.content, theme.onSurface)
        XCTAssertEqual(look(.filter).label, theme.onSurfaceVariant)
        XCTAssertEqual(look(.filter, selected: true).surface.content, theme.onSecondaryContainer)
        XCTAssertEqual(look(.assist, .flat, .init(container: theme.primary)).surface.content, theme.onPrimary)
    }

    func testCorners() {
        let corners = ExpressiveCornerScale(small: 3, medium: 7)
        func shape(_ shapes: ExpressiveChipShapes, _ selected: Bool, _ pressed: Bool) -> ExpressiveCornerShape {
            shapes.shape(isSelected: selected, isPressed: pressed, corners: corners)
        }
        for selected in [false, true] {
            for pressed in [false, true] {
                XCTAssertEqual(shape(.fixed(), selected, pressed), ExpressiveCornerShape(3))
            }
        }
        XCTAssertEqual(shape(.morphing, false, false), ExpressiveCornerShape(7))
        XCTAssertEqual(shape(.morphing, true, false), ExpressiveCornerShape(.full))
        // A finger on a selected chip squares it off too.
        XCTAssertEqual(shape(.morphing, true, true), ExpressiveCornerShape(3))
        XCTAssertEqual(shape(.morphing(pressed: ExpressiveCornerShape(1)), true, true), ExpressiveCornerShape(1))
    }

    func testElevation() {
        let flat = ExpressiveChipVariant.flat, elevated = ExpressiveChipVariant.elevated
        XCTAssertEqual(flat.elevation(of: .filter).hovered, .level1)
        XCTAssertEqual(flat.elevation(of: .input).hovered, .level0)
        XCTAssertEqual(flat.elevation(of: .assist).dragged, .level4)
        XCTAssertEqual(elevated.elevation(of: .filter).disabled, .level0)
        XCTAssertEqual(elevated.elevation(of: .filter).pressed, .level1)
    }
}
