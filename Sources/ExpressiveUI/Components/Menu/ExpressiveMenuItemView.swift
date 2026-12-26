import SwiftUI

/// How an item asks for its menu to go. The menu's presentation fills this in; a menu drawn in a
/// page inherits the default, which does nothing, since there is nothing to dismiss.
private struct ExpressiveMenuDismissKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

extension EnvironmentValues {
    var expressiveMenuDismiss: () -> Void {
        get { self[ExpressiveMenuDismissKey.self] }
        set { self[ExpressiveMenuDismissKey.self] = newValue }
    }
}

/// One item, drawn in one of Material's two ways.
struct ExpressiveMenuItemView: View {
    enum Look: Equatable {
        /// `DropdownMenuItem` without a shape: a row from edge to edge of the menu, square, with
        /// 24pt icons.
        case row
        /// An item with a shape: a chip inset from the group's sides, with 20pt icons.
        case chip(index: Int, count: Int)
    }

    @Environment(\.expressiveColors) private var colors
    @Environment(\.expressiveCorners) private var corners
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.expressiveMenuDismiss) private var dismiss
    @Environment(\.expressiveMenuHighlight) private var highlight
    @Environment(\.expressiveRipple) private var ripple
    @Environment(\.isEnabled) private var isParentEnabled

    let item: ExpressiveMenuItem
    let look: Look
    /// The group's.
    let palette: ExpressiveMenuColors
    /// The menu's, for a submenu to share.
    let elevation: ExpressiveElevation
    /// Where the item is in its menu.
    let id: ExpressiveSubmenus.ID
    @Binding var submenus: ExpressiveSubmenus

    private var isEnabled: Bool { isParentEnabled && item.isEnabled }
    private var isOn: Bool { item.isChecked }
    private var itemPalette: ExpressiveMenuColors { item.colors ?? palette }
    private var paint: ExpressiveMenuItemPaint {
        var paint = itemPalette.item(in: colors, isEnabled: isEnabled, isOn: isOn)
        // Colours of its own for the text do not take the menu's fill from behind it.
        paint.container = paint.container ?? (isEnabled ? palette.itemContainer : palette.disabledItemContainer)
        return paint
    }

    private var hasSupportingText: Bool { item.supportingText != nil || item.slots.supporting != nil }

    var body: some View {
        placed
            .disabled(!item.isEnabled)
            .onHover { submenus.hover(id, $0, opens: opensSubmenu) }
            .modifier(
                ExpressiveSubmenuModifier(
                    item: item, palette: palette, elevation: elevation, id: id, submenus: $submenus
                )
            )
            .preference(key: ExpressiveMenuRowsKey.self, value: isEnabled ? [id] : [])
            .onChange(of: highlight.activations) { _ in
                if highlight.item == id, isEnabled { activate() }
            }
            .id(id)
    }

    private var opensSubmenu: Bool {
        if case .submenu = item.kind { return isEnabled }
        return false
    }

    @ViewBuilder private var placed: some View {
        switch look {
        case .row:
            ExpressiveMenuPreferredWidth {
                control { label, isPressed in
                    stateLayer(over: label, in: Rectangle(), isPressed).contentShape(Rectangle())
                }
                .expressiveMovesAsOne()
            }
        case let .chip(index, count):
            ExpressiveMenuPreferredWidth {
                control { label, isPressed in chip(label, isPressed, index, count) }
                    .expressiveMovesAsOne()
            }
            // `DropdownMenuSelectableItemPadding` and `…WithSupportTexPadding`. An item with one line
            // gets its two points above and below from the 48 it is centred in.
            .padding(.horizontal, 4)
            .padding(.vertical, hasSupportingText ? 2 : 0)
        }
    }

    // MARK: The chip

    private func chip<Label: View>(_ label: Label, _ isPressed: Bool, _ index: Int, _ count: Int) -> some View {
        let shape = isOn
            ? item.checkedShape ?? ExpressiveMenuShapes.selectedItem(in: corners)
            : item.shape ?? ExpressiveMenuShapes.item(index: index, count: count, in: corners)
        // The corners are a movement and the fill is not, so each keeps to its own spring. The text and
        // the icons are on neither: Compose changes them at once.
        return label
            .background {
                ZStack {
                    if let container = paint.container { container }
                    itemPalette.selectedFill(in: colors)
                        .opacity(isOn && isEnabled ? 1 : 0)
                        .animation(motion.fastEffects, value: isOn && isEnabled)
                }
                .clipShape(shape)
                .animation(motion.fastSpatial, value: isOn)
            }
            .overlay {
                // Something to hover over and press on: a clear view would let both through.
                stateLayer(over: Color.clear.contentShape(Rectangle()), in: shape, isPressed)
                    .animation(motion.fastSpatial, value: isOn)
            }
            .expressiveInteractiveSize()
    }

    /// The item's own state layer, and the hover tint it keeps while the pointer is in its submenu. The
    /// one goes as the other comes, so they take as long: `DefaultTweenSpec`, 15ms.
    private func stateLayer<V: View, S: Shape>(over view: V, in shape: S, _ isPressed: Bool) -> some View {
        let isInSubmenu = submenus.entered == id
        return view
            .expressiveStateLayer(paint.stateLayer, in: shape, isPressed: isPressed, isEnabled: isEnabled)
            .environment(\.expressiveShowsFocus, highlight.item == id)
            .overlay {
                shape.fill(ripple?.color ?? paint.stateLayer)
                    .opacity(isInSubmenu ? ripple?.hovered ?? 0 : 0)
                    .animation(.linear(duration: 0.015), value: isInSubmenu)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }

    // MARK: Activation

    /// Whatever is pressed is a button, and what it says it is depends on the kind: Compose gives
    /// the three `Role.Button`, `Role.Checkbox` and `Role.RadioButton`.
    @ViewBuilder
    private func control<Body: View>(@ViewBuilder _ draw: @escaping (ButtonStyleConfiguration.Label, Bool) -> Body) -> some View {
        let button = Button(changingLabel: activate) { content }.buttonStyle(ExpressivePressStyle(draw))
        switch item.kind {
        case .checkable:
            button.accessibilityRepresentation {
                Toggle(isOn: Binding(get: { isOn }, set: { _ in activate() })) { spoken }
            }
        case .selectable:
            button.accessibilityAddTraits(isOn ? .isSelected : [])
        case .action, .submenu, .divider, .custom:
            button
        }
    }

    private func activate() {
        if case .submenu = item.kind {
            submenus.press(id)
            return
        }
        submenus.close()
        item.activate()
        if item.dismissesMenu { dismiss() }
    }

    /// What a checkable item is called, in the order it is read.
    private var spoken: some View {
        VStack {
            if let leading = isOn ? item.slots.checkedLeading ?? item.slots.leading : item.slots.leading { leading }
            label
            supporting
            if let trailing = item.slots.trailing {
                trailing
            } else if let trailingText = item.trailingText {
                Text(trailingText)
            }
        }
    }

    // MARK: Content

    /// `ItemLeadingIconSize` and its trailing twin: 20 in `SegmentedMenuTokens`, 24 in `ListTokens`,
    /// which is where the plain row takes them from.
    private var iconSize: CGFloat { look == .row ? 24 : 20 }

    private var padding: EdgeInsets {
        // `DropdownMenuItemContentPadding` and `DropdownMenuSelectableItemContentPadding`.
        item.contentPadding ?? EdgeInsets(
            top: look == .row ? 0 : 12, leading: 12, bottom: look == .row ? 0 : 12, trailing: 12
        )
    }

    private var content: some View {
        // `DropdownMenuItemHorizontalPadding`, 12 either side of a row's text, and the 8 of
        // `DropdownMenuItemHorizontalArrangement`.
        HStack(spacing: look == .row ? 12 : 8) {
            if hasLeading { leading.foregroundStyle(paint.leadingIcon) }

            VStack(alignment: .leading, spacing: 0) {
                label
                supporting
            }
            .foregroundStyle(paint.text)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)

            if hasTrailing {
                trailing
                    .foregroundStyle(paint.trailing)
                    .frame(minWidth: iconSize, alignment: look == .row ? .leading : .center)
                    // A label that is too long wraps before it takes the trailing content's room.
                    .layoutPriority(1)
            }
        }
        .padding(padding)
        // `MenuListItemContainerHeight` and `SegmentedMenuTokens.Item`.
        .frame(maxWidth: .infinity, minHeight: look == .row ? 48 : 44)
        // Whatever the page does it in, a colour or an icon that goes with the state is there at once.
        .animation(nil, value: state)
    }

    private struct State: Equatable {
        let isOn: Bool
        let paint: ExpressiveMenuItemPaint
    }

    private var state: State { State(isOn: isOn, paint: paint) }

    @ViewBuilder private var label: some View {
        if let label = item.slots.label {
            label.expressiveFont(\.labelLarge)
        } else {
            Text(item.label).expressiveTextStyle(\.labelLarge)
        }
    }

    @ViewBuilder private var supporting: some View {
        if let supporting = item.slots.supporting {
            supporting.expressiveFont(\.bodyMedium)
        } else if let supportingText = item.supportingText {
            Text(supportingText).expressiveTextStyle(\.bodyMedium)
        }
    }

    // MARK: Leading

    private var restingIcon: AnyView? {
        item.slots.leading.map(slot) ?? item.systemImage.map(symbol)
    }

    private var checkedIcon: AnyView? {
        guard item.isToggle else { return nil }
        if let icon = item.slots.checkedLeading.map(slot) ?? item.checkedSystemImage.map(symbol) { return icon }
        return restingIcon == nil && item.showsCheckmark ? symbol("checkmark") : nil
    }

    private var hasLeading: Bool { restingIcon != nil || checkedIcon != nil }

    /// Two icons change places at once. A checked icon on its own opens and closes, and the space
    /// beside it stays when it is gone, so the label sits 8 further in than on an item that has no
    /// icon to show.
    @ViewBuilder private var leading: some View {
        if let restingIcon {
            isOn ? checkedIcon ?? restingIcon : restingIcon
        } else if let checkedIcon {
            // The icon opens on springs, and its colour is not on them.
            ExpressiveMenuReveal(amount: isOn ? 1 : 0) { checkedIcon.animation(nil, value: state) }
                .clipped()
                .animation(motion.fastSpatial, value: isOn)
                .opacity(isOn ? 1 : 0)
                .animation(motion.fastEffects, value: isOn)
        }
    }

    private func symbol(_ name: String) -> AnyView {
        AnyView(Image(systemName: name).expressiveIconSize(iconSize).accessibilityHidden(true))
    }

    /// A slot is sized as an icon to begin with and may be wider than one.
    private func slot(_ content: AnyView) -> AnyView {
        AnyView(
            content
                .font(.system(size: iconSize * 5 / 6))
                .frame(minWidth: iconSize, minHeight: iconSize)
        )
    }

    // MARK: Trailing

    private var trailingIcon: String? {
        isOn ? item.checkedTrailingSystemImage ?? item.trailingSystemImage : item.trailingSystemImage
    }

    private var isSubmenu: Bool {
        if case .submenu = item.kind { return true }
        return false
    }

    private var hasTrailing: Bool {
        item.slots.trailing != nil || item.trailingText != nil || trailingIcon != nil || isSubmenu
    }

    @ViewBuilder private var trailing: some View {
        if let trailing = item.slots.trailing {
            trailing.expressiveFont(\.labelLarge)
        } else {
            HStack(spacing: 8) {
                if let trailingText = item.trailingText {
                    Text(trailingText).expressiveTextStyle(\.labelLarge)
                }
                if let trailingIcon {
                    symbol(trailingIcon)
                } else if isSubmenu {
                    ExpressiveSubmenuArrow()
                        .frame(width: iconSize, height: iconSize)
                        .accessibilityHidden(true)
                }
            }
        }
    }
}

/// `Icons.AutoMirrored.Filled.ArrowRight`, which is what Material's samples put on an item that opens
/// a submenu: `M10,17l5,-5 -5,-5v10z` on a 24 square, pointing the way the menu will open.
private struct ExpressiveSubmenuArrow: View {
    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        GeometryReader { proxy in
            let unit = proxy.size.width / 24
            Path { path in
                path.move(to: CGPoint(x: 10 * unit, y: 17 * unit))
                path.addLine(to: CGPoint(x: 15 * unit, y: 12 * unit))
                path.addLine(to: CGPoint(x: 10 * unit, y: 7 * unit))
                path.closeSubpath()
            }
            .fill()
            .scaleEffect(x: layoutDirection == .rightToLeft ? -1 : 1)
        }
    }
}

/// A run of items: the items themselves, the dividers between them and any view of the caller's.
/// What both menus are made of.
struct ExpressiveMenuItems: View {
    @Namespace private var menu

    let items: [ExpressiveMenuItem]
    let palette: ExpressiveMenuColors
    let elevation: ExpressiveElevation
    /// Which group of the menu this is, so that its items can be told from another group's.
    var group = 0
    /// Whether a plain item is a chip like the rest, as in a group, or a row of its own.
    let drawsActionsAsChips: Bool
    @Binding var submenus: ExpressiveSubmenus

    var body: some View {
        let places = Self.places(in: items, where: isChip)
        ForEach(Array(items.enumerated()), id: \.offset) { offset, item in
            switch item.kind {
            case .divider:
                ExpressiveMenuDivider(isInset: drawsActionsAsChips)
            case let .custom(content):
                content.frame(maxWidth: .infinity)
            case .action, .submenu, .checkable, .selectable:
                ExpressiveMenuItemView(
                    item: item,
                    look: places.indices[offset].map { .chip(index: $0, count: places.count) } ?? .row,
                    palette: palette,
                    elevation: elevation,
                    id: ExpressiveSubmenus.ID(menu: menu, group: group, item: offset),
                    submenus: $submenus
                )
            }
        }
    }

    private func isChip(_ item: ExpressiveMenuItem) -> Bool { item.isToggle || drawsActionsAsChips && item.isRow }

    /// Where each chip stands in the run of them, leaving out everything else.
    static func places(
        in items: [ExpressiveMenuItem], where isChip: (ExpressiveMenuItem) -> Bool
    ) -> (indices: [Int: Int], count: Int) {
        let chips = items.indices.filter { isChip(items[$0]) }
        return (Dictionary(uniqueKeysWithValues: chips.enumerated().map { ($1, $0) }), chips.count)
    }
}

/// `HorizontalDivider`, 1 high in `outlineVariant`. Inset by `HorizontalDividerPadding` in a group.
struct ExpressiveMenuDivider: View {
    @Environment(\.expressiveColors) private var colors

    let isInset: Bool

    var body: some View {
        colors.outlineVariant
            .frame(height: 1)
            .padding(.horizontal, isInset ? 12 : 0)
            .padding(.vertical, isInset ? 2 : 0)
            .accessibilityHidden(true)
    }
}
