// The way the items take turns, open and scroll is ported from Compose's FloatingActionButtonMenu.kt.

import SwiftUI

/// One entry in an ``ExpressiveFABMenu``.
///
/// The icon is an SF Symbol name so a call site needs no asset catalogue; the label is a
/// `LocalizedStringKey`, which means a literal at the call site is looked up in the app's
/// `Localizable.strings` for free. For a string that is only known at run time, or an icon that is
/// not a symbol, use the initialiser that takes a `Text` and a view.
///
/// An item is a description of a button, not a piece of data, and a menu's items do not move
/// around: which one this is *is* its position in the list. So there is no `id` here and the menu
/// keys on the index instead. An `id` that was minted per value would change every time a call site
/// rebuilt its array — which a `body` does on any state change — and SwiftUI would replace the
/// items rather than animate the ones it already had, silently losing the staggered unfurl.
public struct ExpressiveFABMenuItem {
    public var systemImage: String
    public var label: LocalizedStringKey
    public var action: () -> Void
    /// The item's own container colour, or nil for `primaryContainer`.
    public var containerColor: Color?
    /// The item's own content colour, or nil for the one that goes with the container.
    public var contentColor: Color?

    /// Set by the initialiser that takes views, and then drawn instead of `label` and `systemImage`.
    fileprivate var text: Text?
    fileprivate var icon: AnyView?

    public init(
        systemImage: String,
        label: LocalizedStringKey,
        containerColor: Color? = nil,
        contentColor: Color? = nil,
        action: @escaping () -> Void
    ) {
        self.systemImage = systemImage
        self.label = label
        self.containerColor = containerColor
        self.contentColor = contentColor
        self.action = action
    }

    /// An item with a text and an icon of your own.
    ///
    /// ```swift
    /// ExpressiveFABMenuItem(label: Text(verbatim: account.name), action: { open(account) }) {
    ///     Image("avatar").resizable()
    /// }
    /// ```
    public init<Icon: View>(
        label: Text,
        containerColor: Color? = nil,
        contentColor: Color? = nil,
        action: @escaping () -> Void,
        @ViewBuilder icon: () -> Icon
    ) {
        self.init(
            systemImage: "", label: "", containerColor: containerColor, contentColor: contentColor, action: action
        )
        text = label
        self.icon = AnyView(icon())
    }
}

/// Material 3's FAB menu: a floating action button that opens into a column of labelled actions.
///
/// It is one view rather than a FAB plus a menu you assemble, because the two halves share the
/// state that makes it a menu — the FAB turns into a close button, the items come out of it one
/// after another, and choosing one closes the menu before it acts.
///
/// ```swift
/// ExpressiveFABMenu(
///     items: [
///         .init(systemImage: "square.and.pencil", label: "Note") { compose(.note) },
///         .init(systemImage: "camera", label: "Photo") { compose(.photo) }
///     ]
/// )
/// ```
///
/// Place it in an overlay pinned to the bottom-trailing corner — it sizes itself to the FAB when
/// closed and grows upward, so it never needs the space its open state occupies.
///
/// Pass `isOpen` when something outside has to close it: a tab change, a sheet, a back gesture.
public struct ExpressiveFABMenu: View {
    @Environment(\.expressiveMotion) private var motion

    private let icon: (Double) -> AnyView
    private let size: ExpressiveFABSize
    private let alignment: HorizontalAlignment
    private let colors: ExpressiveToggleFABColors
    private let openedAccessibilityLabel: LocalizedStringKey
    private let closedAccessibilityLabel: LocalizedStringKey
    private let items: [ExpressiveFABMenuItem]

    /// Used when the call site does not supply a binding.
    @State private var localIsOpen = false
    private let externalIsOpen: Binding<Bool>?

    /// Whether any item can still be seen, which goes on for a moment after the menu closes.
    @State private var hasVisibleItems = false
    /// Whether the items are taller than the room there is for them.
    @State private var scrolls = false
    @FocusState private var focus: FABMenuFocus?

    /// - Parameters:
    ///   - systemImage: The FAB's symbol while the menu is closed.
    ///   - openSystemImage: What the symbol changes to halfway open.
    ///   - size: How big the FAB is while the menu is closed. Open, it is always 56.
    ///   - alignment: Which edge the items and the FAB line up on.
    ///   - colors: What the FAB is painted with. The items carry their own colours.
    ///   - accessibilityLabel: What the FAB is called while the menu is closed.
    ///   - closeAccessibilityLabel: What it is called while the menu is open, and what the last item's
    ///     closing action is called.
    ///   - items: The actions, from the top down.
    public init(
        systemImage: String = "plus",
        openSystemImage: String = "xmark",
        size: ExpressiveFABSize = .baseline,
        alignment: HorizontalAlignment = .trailing,
        colors: ExpressiveToggleFABColors = ExpressiveToggleFABColors(),
        accessibilityLabel: LocalizedStringKey = "Open menu",
        closeAccessibilityLabel: LocalizedStringKey = "Close menu",
        items: [ExpressiveFABMenuItem]
    ) {
        self.init(
            binding: nil, size: size, alignment: alignment, colors: colors,
            accessibilityLabel: accessibilityLabel, closeAccessibilityLabel: closeAccessibilityLabel,
            items: items, icon: Self.symbols(systemImage, openSystemImage)
        )
    }

    /// The same menu, with its open state owned by the call site.
    public init(
        isOpen: Binding<Bool>,
        systemImage: String = "plus",
        openSystemImage: String = "xmark",
        size: ExpressiveFABSize = .baseline,
        alignment: HorizontalAlignment = .trailing,
        colors: ExpressiveToggleFABColors = ExpressiveToggleFABColors(),
        accessibilityLabel: LocalizedStringKey = "Open menu",
        closeAccessibilityLabel: LocalizedStringKey = "Close menu",
        items: [ExpressiveFABMenuItem]
    ) {
        self.init(
            binding: isOpen, size: size, alignment: alignment, colors: colors,
            accessibilityLabel: accessibilityLabel, closeAccessibilityLabel: closeAccessibilityLabel,
            items: items, icon: Self.symbols(systemImage, openSystemImage)
        )
    }

    /// The same menu with an icon of your own, given how far the FAB is from closed to open: 0 to 1,
    /// and a little past 1 while its spring settles.
    public init<Icon: View>(
        isOpen: Binding<Bool>,
        size: ExpressiveFABSize = .baseline,
        alignment: HorizontalAlignment = .trailing,
        colors: ExpressiveToggleFABColors = ExpressiveToggleFABColors(),
        accessibilityLabel: LocalizedStringKey = "Open menu",
        closeAccessibilityLabel: LocalizedStringKey = "Close menu",
        items: [ExpressiveFABMenuItem],
        @ViewBuilder icon: @escaping (_ progress: Double) -> Icon
    ) {
        self.init(
            binding: isOpen, size: size, alignment: alignment, colors: colors,
            accessibilityLabel: accessibilityLabel, closeAccessibilityLabel: closeAccessibilityLabel,
            items: items, icon: { AnyView(icon($0)) }
        )
    }

    private init(
        binding: Binding<Bool>?,
        size: ExpressiveFABSize,
        alignment: HorizontalAlignment,
        colors: ExpressiveToggleFABColors,
        accessibilityLabel: LocalizedStringKey,
        closeAccessibilityLabel: LocalizedStringKey,
        items: [ExpressiveFABMenuItem],
        icon: @escaping (Double) -> AnyView
    ) {
        externalIsOpen = binding
        self.size = size
        self.alignment = alignment
        self.colors = colors
        closedAccessibilityLabel = accessibilityLabel
        openedAccessibilityLabel = closeAccessibilityLabel
        self.items = items
        self.icon = icon
    }

    private static func symbols(_ closed: String, _ open: String) -> (Double) -> AnyView {
        { AnyView(Image(systemName: $0 > 0.5 ? open : closed)) }
    }

    private var isOpen: Binding<Bool> {
        externalIsOpen ?? $localIsOpen
    }

    public var body: some View {
        // Read before the items although it is drawn last, to lie over them.
        let menu = layout.accessibilityElement(children: .contain).accessibilitySortPriority(0)
        // Closed, the gesture has to go on to whatever is around the menu, which it goes back from.
        return isOpen.wrappedValue ? menu.accessibilityAction(.escape, close) : menu
    }

    private var layout: some View {
        FABMenuLayout(alignment: alignment, isCollapsed: !isOpen.wrappedValue && !hasVisibleItems) {
            scroller
                .allowsHitTesting(isOpen.wrappedValue)
            fab
            // One point tall when the items need to scroll and nothing otherwise, because a layout
            // can only say so in the sizes it hands out.
            GeometryReader { proxy in
                Color.clear.preference(key: FABMenuScrolls.self, value: proxy.size.height > 0.5)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .onPreferenceChange(FABMenuHasVisibleItems.self) { hasVisibleItems = $0 }
        .onPreferenceChange(FABMenuScrolls.self) { scrolls = $0 }
        .background { if isOpen.wrappedValue { FABMenuEscapeKey(action: close) } }
    }

    /// The items, in a scroll view only if they need one, so that a menu that fits lets a touch
    /// between its items through to what is behind it.
    @ViewBuilder private var scroller: some View {
        if scrolls {
            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) { column }
                    .onChange(of: isOpen.wrappedValue) { isOpen in
                        if isOpen { proxy.scrollTo(0, anchor: .top) }
                    }
            }
        } else {
            column
        }
    }

    private var column: some View {
        ExpressiveAnimatedNumber(
            value: isOpen.wrappedValue ? CGFloat(items.count) : 0, animation: motion.slowEffects
        ) { shown in
            FABMenuColumn(
                shown: ExpressiveFABMenuStagger.shown(shown, of: items.count, isOpen: isOpen.wrappedValue),
                alignment: alignment,
                items: items,
                closeLabel: openedAccessibilityLabel,
                focus: $focus,
                close: close
            )
        }
        // `FabMenuPaddingBottom` above the FAB. Part of what scrolls, so the last item can be brought
        // clear of the button.
        .padding(.bottom, size.container + ExpressiveToggleFABGeometry.overhang(for: size) + 8)
    }

    private var fab: some View {
        ToggleFABButton(
            isOn: isOpen.wrappedValue, size: size, colors: colors,
            alignment: Alignment(horizontal: alignment, vertical: .top), icon: icon
        ) {
            isOpen.wrappedValue.toggle()
        }
        .focused($focus, equals: .fab)
        .modifier(
            FABMenuKeys(forward: true) {
                guard isOpen.wrappedValue, !items.isEmpty else { return false }
                focus = .item(0)
                return true
            }
        )
        .accessibilityLabel(isOpen.wrappedValue ? openedAccessibilityLabel : closedAccessibilityLabel)
        .accessibilitySortPriority(1)
    }

    private func close() {
        isOpen.wrappedValue = false
    }
}

// MARK: - The items

/// How many items show, counted from the FAB, while the number of them is on its way to `count`.
///
/// Compose animates that number as an `Int` on `slowEffects`, so that the whole menu takes about as
/// long to come out however many items it has. An integer's spring is finished once it is within one
/// of the end, and the last item comes with the one before it.
struct ExpressiveFABMenuStagger {
    static func shown(_ value: CGFloat, of count: Int, isOpen: Bool) -> Int {
        guard count > 0, value.isFinite else { return isOpen ? max(count, 0) : 0 }
        if isOpen, value >= CGFloat(count - 1) { return count }
        if !isOpen, value <= 1 { return 0 }
        return min(max(Int(value), 0), count)
    }
}

private struct FABMenuColumn: View {
    /// How many show, counted from the bottom.
    let shown: Int
    let alignment: HorizontalAlignment
    let items: [ExpressiveFABMenuItem]
    let closeLabel: LocalizedStringKey
    let focus: FocusState<FABMenuFocus?>.Binding
    let close: () -> Void

    var body: some View {
        // `ListItemBetweenSpace`.
        VStack(alignment: alignment, spacing: 4) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                FABMenuRow(item: item, alignment: alignment, isVisible: index >= items.count - shown) {
                    close()
                    item.action()
                }
                .modifier(CloseAction(isOn: index == items.count - 1, label: closeLabel, action: close))
                .focused(focus, equals: .item(index))
                .modifier(
                    FABMenuKeys(forward: false) {
                        guard index == 0 else { return false }
                        focus.wrappedValue = .fab
                        return true
                    }
                )
                .id(index)
            }
        }
    }

    /// The last item can close the menu, because by then the button that does is as far away as it
    /// gets: it is read before the first.
    private struct CloseAction: ViewModifier {
        let isOn: Bool
        let label: LocalizedStringKey
        let action: () -> Void

        func body(content: Content) -> some View {
            if isOn {
                content.accessibilityAction(named: Text(label), action)
            } else {
                content
            }
        }
    }
}

private struct FABMenuRow: View {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.expressiveContentColor) private var surroundingContentColor
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.isEnabled) private var isEnabled

    let item: ExpressiveFABMenuItem
    let alignment: HorizontalAlignment
    let isVisible: Bool
    let action: () -> Void

    var body: some View {
        // `ListItemContainerShape`.
        let shape = ExpressiveCornerShape(.full)
        ExpressiveAnimatedNumber(value: isVisible ? 1 : 0, animation: motion.fastEffects) { opacity in
            // Compose's threshold for an opacity, below which its spring counts as finished.
            let isGone = opacity < 0.01
            Button(changingLabel: action) {
                label
            }
            .buttonStyle(
                ExpressivePressStyle { label, isPressed in
                    ExpressiveAnimatedNumber(value: isVisible ? 1 : 0, animation: motion.fastSpatial) { progress in
                        ExpressiveRevealLayout(progress: progress, from: alignment) { label }
                            .expressiveContentColor(contentColor)
                            .background(containerColor)
                            .clipShape(shape)
                            .expressiveStateLayer(contentColor, in: shape, isPressed: isPressed)
                            .contentShape(shape)
                    }
                }
            )
            // Being invisible does not keep the keyboard from landing on it.
            .disabled(!isVisible)
            .opacity(isGone ? 0 : opacity)
            .preference(key: FABMenuHasVisibleItems.self, value: !isGone)
        }
        .expressiveAccessibilityHidden(!isVisible)
    }

    private var label: some View {
        // `ListItemIconLabelSpace`.
        HStack(spacing: 8) {
            (item.icon ?? AnyView(Image(systemName: item.systemImage)))
                .expressiveIconSize(24)
                .accessibilityHidden(true)
            (item.text ?? Text(item.label)).expressiveTextStyle(\.titleMedium)
        }
        // `ListItemLeadingSpace`, `ListItemTrailingSpace` and `ListItemContainerHeight`, which is the
        // least it is wide as well.
        .padding(.horizontal, 24)
        .frame(minWidth: 56, minHeight: 56)
    }

    private var containerColor: Color {
        isEnabled
            ? item.containerColor ?? colors.primaryContainer
            : colors.onSurface.opacity(ExpressiveStateOpacity.disabledContainer)
    }

    private var contentColor: Color {
        isEnabled
            ? item.contentColor ?? colors.contentColor(for: containerColor) ?? surroundingContentColor
            : colors.onSurface.opacity(ExpressiveStateOpacity.disabledContent)
    }
}

/// Whether any item can still be seen.
private struct FABMenuHasVisibleItems: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// Whether the items are taller than the room for them.
private struct FABMenuScrolls: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

// MARK: - Layout

/// The FAB, with the items over it in one box, both against the bottom. Compose's
/// `FloatingActionButtonMenu`, less the 16dp it adds outside itself.
///
/// While nothing shows the box is the FAB's own size: items that are closed and invisible still
/// measure what they would open to, and a menu in a row of a list would push the row that far down.
private struct FABMenuLayout: Layout {
    let alignment: HorizontalAlignment
    let isCollapsed: Bool

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let fab = subviews[1].sizeThatFits(.unspecified)
        guard !isCollapsed else { return fab }
        let items = itemsSize(proposal, subviews)
        return CGSize(
            width: max(fab.width, items.width),
            height: max(fab.height, min(items.height, proposal.height ?? .infinity))
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let room = proposal.height ?? .infinity
        let items = itemsSize(proposal, subviews)
        subviews[0].place(
            at: point(for: items.width, in: bounds),
            anchor: .bottomLeading,
            proposal: ProposedViewSize(width: proposal.width, height: min(items.height, room))
        )
        let fab = subviews[1].sizeThatFits(.unspecified)
        subviews[1].place(at: point(for: fab.width, in: bounds), anchor: .bottomLeading, proposal: .unspecified)
        subviews[2].place(
            at: CGPoint(x: bounds.minX, y: bounds.maxY),
            anchor: .bottomLeading,
            proposal: ProposedViewSize(width: 0, height: items.height > room + 0.5 ? 1 : 0)
        )
    }

    /// As tall as they are, however little room there is: that they do not fit is for the caller to
    /// find out.
    private func itemsSize(_ proposal: ProposedViewSize, _ subviews: Subviews) -> CGSize {
        subviews[0].sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
    }

    private func point(for width: CGFloat, in bounds: CGRect) -> CGPoint {
        CGPoint(x: bounds.minX + (bounds.width - width) * alignment.fraction, y: bounds.maxY)
    }
}

// MARK: - The keyboard

private enum FABMenuFocus: Hashable {
    case fab
    case item(Int)
}

/// Moves the focus between the FAB and the top item, which are at opposite ends of the menu: Tab or
/// the down arrow going in, Shift-Tab or the up arrow coming back. In between, the system's own order
/// is the right one.
private struct FABMenuKeys: ViewModifier {
    let forward: Bool
    /// Moves the focus, and says whether it did.
    let move: () -> Bool

    func body(content: Content) -> some View {
        if #available(iOS 17, macOS 14, *) {
            content.onKeyPress(keys: [.tab, "\u{19}", .downArrow, .upArrow], phases: .down) { press in
                // A Mac sends a character of its own for Shift-Tab.
                let isTab = press.key == .tab || press.key == "\u{19}"
                let isBack = press.key == "\u{19}" || press.modifiers.contains(.shift)
                let matches = isTab ? isBack != forward : press.key == (forward ? .downArrow : .upArrow)
                return matches && move() ? .handled : .ignored
            }
        } else {
            #if os(macOS)
            content.onMoveCommand { direction in
                if direction == (forward ? .down : .up) { _ = move() }
            }
            #else
            content
            #endif
        }
    }
}

/// Closes the menu on Escape, as Android's back does. A shortcut rather than a key press, because it
/// has to work wherever the focus is.
private struct FABMenuEscapeKey: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) { Color.clear }
            .buttonStyle(ExpressivePressStyle { label, _ in label })
            .keyboardShortcut(.cancelAction)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
