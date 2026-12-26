import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveMenuTests: XCTestCase {
    // MARK: Items

    func testAnItemKnowsWhetherItIsOn() {
        var isOn = false
        let binding = Binding(get: { isOn }, set: { isOn = $0 })
        let item = ExpressiveMenuItem("Bold", isOn: binding)
        XCTAssertFalse(item.isChecked)
        item.activate()
        XCTAssertTrue(isOn)
        XCTAssertTrue(item.isChecked)
        XCTAssertTrue(ExpressiveMenuItem("Left", isSelected: true) {}.isChecked)
        XCTAssertFalse(ExpressiveMenuItem("Cut") {}.isChecked)
    }

    /// A decision closes the menu and a tick does not, unless the caller knows better.
    func testWhatClosesAMenu() {
        XCTAssertTrue(ExpressiveMenuItem("Cut") {}.dismissesMenu)
        XCTAssertTrue(ExpressiveMenuItem("Left", isSelected: true) {}.dismissesMenu)
        XCTAssertFalse(ExpressiveMenuItem("Bold", isOn: .constant(true)).dismissesMenu)
        XCTAssertFalse(ExpressiveMenuItem("Cut", dismissesMenu: false) {}.dismissesMenu)
        XCTAssertTrue(ExpressiveMenuItem("Bold", dismissesMenu: true, isOn: .constant(true)).dismissesMenu)
    }

    // MARK: Colours

    private let light = ExpressiveColors.baselineLight

    func testStandardColours() {
        let colors = ExpressiveMenuColors.standard
        XCTAssertEqual(colors.container(in: light, baseline: light.surfaceContainerLow), light.surfaceContainerLow)
        let off = colors.item(in: light, isEnabled: true, isOn: false)
        XCTAssertEqual(off.text, light.onSurface)
        XCTAssertEqual(off.leadingIcon, light.onSurfaceVariant)
        XCTAssertEqual(off.trailing, light.onSurfaceVariant)
        XCTAssertNil(off.container)
        XCTAssertEqual(off.stateLayer, light.onSurface)
        let on = colors.item(in: light, isEnabled: true, isOn: true)
        XCTAssertEqual([on.text, on.leadingIcon, on.trailing, on.stateLayer], Array(repeating: light.onTertiaryContainer, count: 4))
        XCTAssertEqual(colors.selectedFill(in: light), light.tertiaryContainer)
    }

    func testVibrantColours() {
        let colors = ExpressiveMenuColors.vibrant
        XCTAssertEqual(colors.container(in: light, baseline: light.surfaceContainerLow), light.tertiaryContainer)
        XCTAssertEqual(colors.content(in: light), light.onTertiaryContainer)
        let off = colors.item(in: light, isEnabled: true, isOn: false)
        XCTAssertEqual([off.text, off.leadingIcon, off.trailing, off.stateLayer], Array(repeating: light.onTertiaryContainer, count: 4))
        let on = colors.item(in: light, isEnabled: true, isOn: true)
        XCTAssertEqual([on.text, on.leadingIcon, on.trailing, on.stateLayer], Array(repeating: light.onTertiary, count: 4))
        XCTAssertEqual(colors.selectedFill(in: light), light.tertiary)
    }

    /// `SelectableMenuItemColors.containerColor` asks whether the item is enabled first.
    func testADisabledItemLooksTheSameOnOrOff() {
        for colors in [ExpressiveMenuColors.standard, .vibrant] {
            XCTAssertEqual(
                colors.item(in: light, isEnabled: false, isOn: true),
                colors.item(in: light, isEnabled: false, isOn: false)
            )
        }
        let paint = ExpressiveMenuColors.standard.item(in: light, isEnabled: false, isOn: true)
        XCTAssertEqual(paint.text, light.onSurface.opacity(0.38))
    }

    func testAColourOfYourOwnTakesItsPlaceAndNoOther() {
        let colors = ExpressiveMenuColors(leadingIcon: .red, selectedContainer: light.primary, selectedText: .white)
        let off = colors.item(in: light, isEnabled: true, isOn: false)
        XCTAssertEqual(off.leadingIcon, .red)
        XCTAssertEqual(off.text, light.onSurface)
        let on = colors.item(in: light, isEnabled: true, isOn: true)
        XCTAssertEqual(on.text, .white)
        XCTAssertEqual(on.leadingIcon, light.onTertiaryContainer)
        XCTAssertEqual(on.stateLayer, light.onPrimary, "the ripple goes by the container it is on")
        XCTAssertEqual(colors.selectedFill(in: light), light.primary)
    }

    /// A chip in the baseline card has the colour of a segmented group, which is not the card's.
    func testAChipShowsOnTheCard() {
        let card = ExpressiveMenuColors.standard.onCard(in: light)
        for isEnabled in [true, false] {
            XCTAssertEqual(card.item(in: light, isEnabled: isEnabled, isOn: false).container, light.surfaceContainerLow)
        }
        XCTAssertEqual(ExpressiveMenuColors(itemContainer: .red).onCard(in: light).itemContainer, .red)
        // On a card of another colour there is no telling what goes with it.
        XCTAssertNil(ExpressiveMenuColors(container: .red).onCard(in: light).itemContainer)
        XCTAssertNil(ExpressiveMenuColors.vibrant.onCard(in: light).itemContainer)
    }

    // MARK: Submenus

    private let text = ExpressiveSubmenus.ID(item: 0)
    private let align = ExpressiveSubmenus.ID(item: 1)

    func testAPressOpensASubmenuAndAnotherChangesIt() {
        var submenus = ExpressiveSubmenus()
        XCTAssertNil(submenus.open)
        submenus.press(text)
        XCTAssertEqual(submenus.open, text)
        submenus.press(text)
        XCTAssertEqual(submenus.open, text, "a second press leaves it open")
        submenus.press(align)
        XCTAssertEqual(submenus.open, align)
        submenus.close()
        XCTAssertNil(submenus.open)
    }

    func testAPointerCanCrossIntoTheSubmenu() {
        var submenus = ExpressiveSubmenus()
        submenus.hover(text, true, opens: true)
        XCTAssertEqual(submenus.open, text)
        submenus.hover(text, false, opens: true)
        XCTAssertEqual(submenus.open, text, "it may be on its way")
        submenus.hover(text, true, opens: true)
        submenus.settle(text)
        XCTAssertEqual(submenus.open, text, "it arrived")
        submenus.hover(text, false, opens: true)
        submenus.settle(text)
        XCTAssertNil(submenus.open, "it went somewhere else")
    }

    /// The item stays tinted under a pointer that is in its submenu, and only then.
    func testAnItemKnowsThatThePointerIsInItsSubmenu() {
        var submenus = ExpressiveSubmenus()
        submenus.hover(text, true, opens: true)
        XCTAssertNil(submenus.entered)
        submenus.hover(text, false, opens: true)
        submenus.hoverSubmenu(of: text, true)
        XCTAssertEqual(submenus.entered, text)
        XCTAssertEqual(submenus.open, text)
        submenus.hoverSubmenu(of: text, false)
        XCTAssertNil(submenus.entered)
        submenus.settle(text)
        XCTAssertNil(submenus.open)

        submenus.hoverSubmenu(of: text, true)
        submenus.hover(align, true, opens: true)
        XCTAssertNil(submenus.entered, "it went straight on to another item")
    }

    func testAPointerLeavingDoesNotCloseWhatAPressOpened() {
        var submenus = ExpressiveSubmenus()
        submenus.hover(text, true, opens: true)
        submenus.press(text)
        submenus.hover(text, false, opens: true)
        submenus.settle(text)
        XCTAssertEqual(submenus.open, text)
    }

    func testAPointerOnAnotherItemMovesOn() {
        var submenus = ExpressiveSubmenus()
        submenus.hover(text, true, opens: true)
        submenus.hover(align, true, opens: true)
        submenus.hover(text, false, opens: true)
        XCTAssertEqual(submenus.open, align, "events for two items may come in either order")
        submenus.hover(ExpressiveSubmenus.ID(item: 2), true, opens: false)
        XCTAssertNil(submenus.open)
    }

    func testTheSameItemOfTwoGroupsIsTwoItems() {
        XCTAssertNotEqual(ExpressiveSubmenus.ID(group: 0, item: 1), ExpressiveSubmenus.ID(group: 1, item: 1))
    }

    #if os(macOS)
    // MARK: Sizes

    @MainActor
    private func size<V: View>(_ view: V) -> CGSize { NSHostingView(rootView: view.fixedSize()).fittingSize }

    private let endless: LocalizedStringKey = "A label that is much longer than two hundred and eighty points can be"

    /// `sizeIn(112…280)` is about the item, and a segmented item has 4 of padding either side.
    @MainActor
    func testAMenuIsAsWideAsItsItemsWithinLimits() {
        XCTAssertEqual(size(ExpressiveMenu(groups: [.init(items: [.init("X") {}])])).width, 120)
        XCTAssertEqual(size(ExpressiveMenu(groups: [.init(items: [.init(endless) {}])])).width, 288)
        XCTAssertEqual(size(ExpressiveDropdownMenu(items: [.init("X") {}])).width, 112)
        XCTAssertEqual(size(ExpressiveDropdownMenu(items: [.init(endless) {}])).width, 280)
    }

    @MainActor
    func testAMenuCanBeAsWideAsItsAnchor() {
        for width in [90, 345] as [CGFloat] {
            XCTAssertEqual(size(ExpressiveDropdownMenu(items: [.init(endless) {}, .init("X") {}], width: width)).width, width)
            XCTAssertEqual(size(ExpressiveMenu(groups: [.init(items: [.init("X") {}])], width: width)).width, width)
        }
    }

    @MainActor
    func testAWidthThatIsNotOne() {
        for width in [CGFloat.nan, .infinity] {
            XCTAssertEqual(size(ExpressiveDropdownMenu(items: [.init("X") {}], width: width)).width, 112)
        }
        XCTAssertEqual(size(ExpressiveDropdownMenu(items: [.init("X") {}], width: -1)).width, 0)
    }

    @MainActor
    func testHeights() {
        func height(_ items: ExpressiveMenuItem...) -> CGFloat { size(ExpressiveMenu(groups: [.init(items: items)])).height }
        XCTAssertEqual(height(.init("X") {}), 52)
        XCTAssertEqual(height(.init("X", supportingText: "Y") {}), 72)
        XCTAssertEqual(height(.init("X") {}, .init("X") {}), 100)
        XCTAssertEqual(height(.init("X") {}, .divider, .init("X") {}), 105)
        // A label is 32, and the rule under it 1 with 2 either side.
        XCTAssertEqual(size(ExpressiveMenu(groups: [.init("L", items: [.init("X") {}])])).height, 89)
        XCTAssertEqual(size(ExpressiveMenu(groups: [.init("L", items: [.init("X") {}], showsDivider: false)])).height, 84)
        // Groups are 2 apart.
        XCTAssertEqual(size(ExpressiveMenu(groups: [.init(items: [.init("X") {}]), .init(items: [.init("X") {}])])).height, 106)
        XCTAssertEqual(size(ExpressiveDropdownMenu(items: [.init("X") {}, .divider, .init("Y") {}])).height, 113)
    }

    /// The label of an item that can be on but has no icon to show yet stands where it will stand.
    @MainActor
    func testAHiddenCheckLeavesItsGap() {
        let wide: LocalizedStringKey = "Wider than the least"
        func width(_ item: ExpressiveMenuItem) -> CGFloat { size(ExpressiveMenu(groups: [.init(items: [item])])).width }
        let plain = width(.init(wide) {})
        XCTAssertEqual(width(.init(wide, isOn: .constant(false))), plain + 8, accuracy: 0.5)
        XCTAssertEqual(width(.init(wide, isOn: .constant(true))), plain + 28, accuracy: 0.5)
        XCTAssertEqual(width(.init(wide, showsCheckmark: false, isOn: .constant(true))), plain, accuracy: 0.5)
    }

    /// The tick springs open inside the widest item, and the menu goes from one width to the other.
    @MainActor
    func testAMenuDoesNotSpringWithATickInItsWidestItem() {
        final class Model: ObservableObject { @Published var isOn = false }
        struct Host: View {
            @ObservedObject var model: Model
            let log: FrameLog

            var body: some View {
                ExpressiveMenu(groups: [
                    .init(items: [.init("Wider than the least", isOn: $model.isOn), .init("X") {}])
                ])
                .fixedSize()
                .logFrame("menu", to: log)
            }
        }

        let model = Model()
        let log = FrameLog()
        let window = offscreenWindow(Host(model: model, log: log), size: CGSize(width: 400, height: 300))
        defer { window.close() }
        func widths() -> [CGFloat] {
            model.isOn.toggle()
            var widths = [log["menu"].width]
            for _ in 0..<100 {
                settle(0.01)
                if widths.last != log["menu"].width { widths.append(log["menu"].width) }
            }
            return widths
        }
        let off = log["menu"].width
        XCTAssertEqual(widths(), [off, off + 20])
        XCTAssertEqual(widths(), [off + 20, off])
    }

    /// Only the fill, the corners and a tick that opens take time. `MenuDefaults` hands the text and the
    /// icons their colours as they are.
    @MainActor
    func testTextAndIconsChangeAtOnceInAnAnimation() throws {
        final class Model: ObservableObject { @Published var isOn = false }
        struct Host: View {
            @ObservedObject var model: Model
            let log: FrameLog
            private let off = Color(red: 1, green: 0, blue: 0)
            private let on = Color(red: 0, green: 0, blue: 1)

            var body: some View {
                ExpressiveMenu(groups: [.init(items: [
                    // The slots are filled with the colour they are given.
                    ExpressiveMenuItem("", isOn: $model.isOn)
                        .leadingContent { off.logFrame("icon", to: log) }
                        .checkedLeadingContent { on }
                        .labelContent { Rectangle().frame(height: 20).logFrame("label", to: log) }
                        .trailingContent { Rectangle().frame(width: 20, height: 20).logFrame("trailing", to: log) }
                ])], colors: ExpressiveMenuColors(
                    text: off, trailing: off, selectedContainer: .white, selectedText: on, selectedTrailing: on
                ))
                .fixedSize()
                .environment(\.colorScheme, .light)
            }
        }

        let (model, log) = (Model(), FrameLog())
        let window = offscreenWindow(Host(model: model, log: log), size: CGSize(width: 400, height: 200))
        defer { window.close() }
        let parts = ["icon", "label", "trailing"]
        for part in parts { XCTAssertGreaterThan(try colour(at: log[part], in: window).redComponent, 0.9, part) }
        withAnimation(.linear(duration: 2)) { model.isOn = true }
        settle(0.3)
        for part in parts {
            let colour = try colour(at: log[part], in: window)
            XCTAssertGreaterThan(colour.blueComponent, 0.9, part)
            XCTAssertLessThan(colour.redComponent, 0.1, part)
        }
    }

    @MainActor
    func testAMenuWithNothingInIt() {
        XCTAssertEqual(size(ExpressiveMenu(groups: [])).height, 0)
        XCTAssertEqual(size(ExpressiveDropdownMenu(items: [])).height, 16)
    }

    /// Taller than it may be, a menu takes the height it may have and keeps its width.
    @MainActor
    func testATallMenuStopsAtTheHeightItMayHave() {
        let items = (0..<30).map { _ in ExpressiveMenuItem("X") {} }
        XCTAssertEqual(size(ExpressiveDropdownMenu(items: items)).height, 30 * 48 + 16)
        XCTAssertEqual(
            size(ExpressiveDropdownMenu(items: items).environment(\.expressiveMenuMaxHeight, 500)),
            CGSize(width: 112, height: 500)
        )
        XCTAssertEqual(
            size(ExpressiveMenu(groups: [.init(items: items)]).environment(\.expressiveMenuMaxHeight, 500)),
            CGSize(width: 120, height: 500)
        )
        XCTAssertEqual(
            size(ExpressiveDropdownMenu(items: [.init("X") {}]).environment(\.expressiveMenuMaxHeight, 500)),
            CGSize(width: 112, height: 64)
        )
    }

    /// A menu with something under it scrolls as one, or what is under it would be off the window.
    @MainActor
    func testATallMenuWithSomethingUnderItIsNoTaller() {
        let items = (0..<30).map { _ in ExpressiveMenuItem("X") {} }
        let stack = ExpressiveMenuScroll {
            ExpressiveMenuColumn {
                ExpressiveMenu(groups: [.init(items: items)])
                Color.red.frame(height: 48)
            }
        }
        XCTAssertEqual(size(stack.environment(\.expressiveMenuMaxHeight, 500)), CGSize(width: 120, height: 500))
    }
    #endif

    // MARK: The old presenting modifier

    /// The popover this used to be took `.top` to mean under the view on an iPhone, and that was the
    /// default.
    func testAnArrowEdgeStillOpensWhereItDid() {
        let geometry = ExpressivePopupGeometry(
            anchor: CGRect(x: 150, y: 400, width: 60, height: 40), popup: CGSize(width: 120, height: 100),
            window: CGSize(width: 402, height: 874), safeArea: CGRect(x: 0, y: 62, width: 402, height: 778),
            layoutDirection: .leftToRight
        )
        func origin(_ edge: Edge) -> CGPoint {
            ExpressiveMenuAnchorPosition(popoverArrowEdge: edge).placement(in: geometry).origin
        }
        XCTAssertEqual(origin(.top), CGPoint(x: 150, y: 440))
        XCTAssertEqual(origin(.bottom), CGPoint(x: 150, y: 300))
        XCTAssertEqual(origin(.leading), CGPoint(x: 30, y: 400))
        XCTAssertEqual(origin(.trailing), CGPoint(x: 210, y: 400))
    }
}
