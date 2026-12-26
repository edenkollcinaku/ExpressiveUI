import SwiftUI

/// One button in an ``ExpressiveButtonGroup``.
///
/// Compose's `ButtonGroupScope` has three kinds of item: a `clickableItem`, which runs an action, a
/// `toggleableItem`, which owns a checked state, and a `customItem`, which draws itself. Which one you
/// get is decided by the initialiser you call.
///
/// Identity is positional. See ``ExpressiveFABMenuItem`` for why these carry no `id`.
public struct ExpressiveButtonGroupItem {
    public var label: LocalizedStringKey
    public var systemImage: String?
    public var isEnabled: Bool
    /// A share of the space left over once the buttons without one have taken what they need. The
    /// `weight` of Compose's items. `nil` sizes the button to its own label.
    public var weight: CGFloat?

    enum Kind {
        case clickable(() -> Void)
        case toggleable(Binding<Bool>)
        case custom(AnyView, compressionLimit: CGFloat?, menuItem: ExpressiveMenuItem)
    }

    let kind: Kind
    var slots = ExpressiveGroupLabel.Slots()

    /// A button that runs `action`. Compose's `clickableItem`.
    public init(
        label: LocalizedStringKey,
        systemImage: String? = nil,
        weight: CGFloat? = nil,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) {
        self.init(
            kind: .clickable(action), label: label, systemImage: systemImage, weight: weight, isEnabled: isEnabled
        )
    }

    /// A button that carries a checked state. Compose's `toggleableItem`.
    public init(
        label: LocalizedStringKey,
        systemImage: String? = nil,
        weight: CGFloat? = nil,
        isEnabled: Bool = true,
        isOn: Binding<Bool>
    ) {
        self.init(
            kind: .toggleable(isOn), label: label, systemImage: systemImage, weight: weight, isEnabled: isEnabled
        )
    }

    private init(
        kind: Kind, label: LocalizedStringKey = "", systemImage: String? = nil, weight: CGFloat?, isEnabled: Bool = true
    ) {
        self.kind = kind
        self.label = label
        self.systemImage = systemImage
        self.weight = weight
        self.isEnabled = isEnabled
    }

    /// A button of your own. Compose's `customItem`.
    ///
    /// ```swift
    /// .custom(menuItem: .init("Favourite") { favourite() }) {
    ///     Button("Favourite", systemImage: "heart.fill") { favourite() }
    ///         .buttonStyle(.expressiveIcon(.tonal))
    /// }
    /// ```
    ///
    /// Any button of this library widens when it is pressed. A style of your own does so with
    /// ``SwiftUI/View/expressiveAnimatesWidth(isPressed:)``.
    ///
    /// - Parameters:
    ///   - compressionLimit: The most of its width it gives up to a neighbour, which should be the
    ///     padding after its label. Nil for a view that keeps its width whatever is pressed.
    ///   - menuItem: What stands for it in the menu when there is no room for it in the row.
    public static func custom<Content: View>(
        weight: CGFloat? = nil,
        compressionLimit: CGFloat? = 24,
        menuItem: ExpressiveMenuItem,
        @ViewBuilder content: () -> Content
    ) -> ExpressiveButtonGroupItem {
        ExpressiveButtonGroupItem(
            kind: .custom(AnyView(content()), compressionLimit: compressionLimit, menuItem: menuItem), weight: weight
        )
    }

    /// Draws `content` where the label goes, in the row and in the menu. For text that is not a
    /// localised key.
    public func labelContent<Content: View>(@ViewBuilder _ content: () -> Content) -> ExpressiveButtonGroupItem {
        var item = self
        item.slots.label = AnyView(content())
        return item
    }

    /// Draws `content` where the icon goes, in the row and in the menu.
    public func iconContent<Content: View>(@ViewBuilder _ content: () -> Content) -> ExpressiveButtonGroupItem {
        var item = self
        item.slots.icon = AnyView(content())
        return item
    }

    var hasIcon: Bool { systemImage != nil || slots.icon != nil }

    /// `ButtonDefaults.ContentPadding`, or `ButtonWithIconContentPadding`. The two kinds of item share
    /// them, so a toggle button is wider in a group than it is by itself.
    var padding: EdgeInsets { EdgeInsets(top: 8, leading: hasIcon ? 16 : 24, bottom: 8, trailing: 24) }

    /// What the group's layout has to know.
    var traits: ExpressiveButtonGroupCell.Traits {
        if case let .custom(_, limit, _) = kind { return .init(weight: weight, limit: limit) }
        return .init(weight: weight, limit: padding.trailing)
    }

    /// `MenuContent`: the same thing as a row of a menu.
    var menuItem: ExpressiveMenuItem {
        let action: () -> Void
        switch kind {
        case let .clickable(run): action = run
        case let .toggleable(isOn): action = { isOn.wrappedValue.toggle() }
        case let .custom(_, _, menuItem): return menuItem
        }
        var item = ExpressiveMenuItem(label, systemImage: systemImage, isEnabled: isEnabled, action: action)
        if let label = slots.label { item = item.labelContent { label } }
        if let icon = slots.icon { item = item.leadingContent { icon } }
        return item
    }
}

/// Material 3's standard button group: a row of buttons, 12pt apart, where pressing one widens it
/// and takes the space back from the ones beside it.
///
/// ```swift
/// ExpressiveButtonGroup(items: [
///     .init(label: "Reply") { reply() },
///     .init(label: "Forward") { forward() },
///     .init(label: "Star", isOn: $starred)
/// ])
/// ```
///
/// Buttons size themselves to their labels, and the group to its buttons. Give a button a `weight` and
/// it takes that share of whatever is left over instead, as with Compose's `Modifier.weight`. Buttons
/// that do not fit are in a menu behind a trailing button, which is Compose's `overflowIndicator`.
public struct ExpressiveButtonGroup: View {
    @Environment(\.expressiveMinimumInteractiveSize) private var minimumInteractiveSize
    @StateObject private var presses = ExpressiveButtonGroupPresses()
    /// The buttons there is no room for.
    @State private var hidden: Set<Int> = []
    @State private var showsMenu = false

    private let expandedRatio: CGFloat
    private let spacing: CGFloat
    private let alignment: VerticalAlignment
    private let overflowLabel: LocalizedStringKey
    private let items: [ExpressiveButtonGroupItem]
    private let overflowIndicator: ((Binding<Bool>) -> AnyView)?

    /// - Parameters:
    ///   - expandedRatio: How much of its own width a button gains while it is pressed.
    ///     `ButtonGroupDefaults.ExpandedRatio`.
    ///   - spacing: The gap between two buttons. `ButtonGroupSmallTokens.BetweenSpace`.
    ///   - alignment: Where buttons of different heights line up. A button can have an
    ///     `alignmentGuide` of its own.
    ///   - overflowLabel: What a screen reader calls the button that opens the menu, and what its tooltip
    ///     says.
    public init(
        expandedRatio: CGFloat = 0.15,
        spacing: CGFloat = 12,
        alignment: VerticalAlignment = .top,
        overflowLabel: LocalizedStringKey = "More options",
        items: [ExpressiveButtonGroupItem]
    ) {
        self.expandedRatio = expandedRatio
        self.spacing = spacing
        self.alignment = alignment
        self.overflowLabel = overflowLabel
        self.items = items
        overflowIndicator = nil
    }

    /// - Parameter overflowIndicator: The button that opens the menu, in place of the one with three
    ///   dots. It is given whether the menu is open.
    public init<Indicator: View>(
        expandedRatio: CGFloat = 0.15,
        spacing: CGFloat = 12,
        alignment: VerticalAlignment = .top,
        items: [ExpressiveButtonGroupItem],
        @ViewBuilder overflowIndicator: @escaping (Binding<Bool>) -> Indicator
    ) {
        self.expandedRatio = expandedRatio
        self.spacing = spacing
        self.alignment = alignment
        self.items = items
        overflowLabel = ""
        self.overflowIndicator = { AnyView(overflowIndicator($0)) }
    }

    public var body: some View {
        ExpressiveButtonGroupRow(
            presses: presses,
            count: items.count,
            spacing: spacing,
            ratio: expandedRatio,
            alignment: alignment
        ) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                cell(item)
                    .expressiveButtonGroupCell(
                        ExpressiveButtonGroupCell(presses: presses, index: index, minimumWidth: minimumInteractiveSize)
                    )
                    .disabled(!item.isEnabled || hidden.contains(index))
                    .expressiveAccessibilityHidden(hidden.contains(index))
                    .background { ExpressiveHiddenItemReporter(index: index) }
                    .clipShape(ExpressiveButtonGroupMask())
                    .layoutValue(key: ExpressiveButtonGroupCell.Traits.self, value: item.traits)
            }

            indicator
                .expressiveAccessibilityHidden(hidden.isEmpty)
                .disabled(hidden.isEmpty)
                .expressiveDropdownMenu(isPresented: $showsMenu, items: menuItems)
                .clipShape(ExpressiveButtonGroupMask())
        }
        .onPreferenceChange(ExpressiveHiddenItemsKey.self) { [$hidden, $showsMenu] items in
            $hidden.wrappedValue = items
            if items.isEmpty { $showsMenu.wrappedValue = false }
        }
        // A group inside a button of this one has its own.
        .transformPreference(ExpressiveHiddenItemsKey.self) { $0 = [] }
    }

    @ViewBuilder
    private func cell(_ item: ExpressiveButtonGroupItem) -> some View {
        let label = ExpressiveGroupLabel(label: item.label, systemImage: item.systemImage, slots: item.slots)
            // One line, whatever happens: what does not fit is in the menu.
            .lineLimit(1)
        switch item.kind {
        case let .clickable(action):
            // `Button` as it is without a set of shapes, which stays a pill when it is pressed.
            Button(changingLabel: action) { label }
                .buttonStyle(.expressive(.filled, shape: .pill, contentPadding: item.padding))
        case let .toggleable(isOn):
            Toggle(isOn: isOn) { label }
                .toggleStyle(.expressiveButton(.filled, contentPadding: item.padding))
        case let .custom(content, _, _):
            ExpressiveButtonGroupCustomCell { content }
        }
    }

    /// `ButtonGroupDefaults.OverflowIndicator`.
    private var indicator: some View {
        ExpressiveButtonGroupCustomCell {
            if let overflowIndicator {
                overflowIndicator($showsMenu)
            } else {
                Button {
                    showsMenu.toggle()
                } label: {
                    // `MoreVert`.
                    Label { Text(overflowLabel) } icon: { Image(systemName: "ellipsis").rotationEffect(.degrees(90)) }
                }
                .buttonStyle(.expressiveIcon(.filled, shape: .pill))
                .expressiveTooltip(overflowLabel)
            }
        }
        .environment(\.expressiveIconButtonGivesWay, true)
    }

    private var menuItems: [ExpressiveMenuItem] {
        items.enumerated().filter { hidden.contains($0.offset) }.map(\.element.menuItem)
    }
}

extension ExpressiveButtonShape {
    /// Round, and round when it is pressed: Compose's buttons without a set of shapes.
    static let pill = ExpressiveButtonShape.custom(
        ExpressiveCornerShape(.full), pressed: ExpressiveCornerShape(.full)
    )
}

// MARK: - Parts

/// The row of a group: the layout, the presses and the spring between them. The last view in `cells` is
/// the overflow indicator.
struct ExpressiveButtonGroupRow<Cells: View>: View {
    @Environment(\.displayScale) private var displayScale
    @Environment(\.expressiveMotion) private var motion

    @ObservedObject var presses: ExpressiveButtonGroupPresses
    let count: Int
    let spacing: CGFloat
    let ratio: CGFloat
    let alignment: VerticalAlignment
    @ViewBuilder let cells: Cells

    var body: some View {
        let progress = ExpressivePressProgress(values: (0..<count).map { presses.widened.contains($0) ? 1 : 0 })
        ExpressiveButtonGroupLayout(
            progress: progress,
            spacing: spacing,
            ratio: ratio,
            alignment: alignment,
            pixel: 1 / max(displayScale, 1),
            widths: presses.widths
        ) { cells }
            .modifier(ExpressivePressProgressReader(progress: progress, presses: presses))
            // `MotionSchemeKeyTokens.FastSpatial`.
            .animation(motion.fastSpatial, value: progress)
            .expressiveMovesAsOne()
    }
}

/// An icon and a label, or either of them. What a group's buttons have in them.
struct ExpressiveGroupLabel: View {
    /// Views standing in for the parameter of the same name.
    struct Slots {
        var label: AnyView?
        var icon: AnyView?
    }

    let label: LocalizedStringKey
    let systemImage: String?
    var slots = Slots()
    var showsLabel = true
    /// The box of an icon that is by itself. With a label beside it the button's label style sees to it.
    var iconSize = ExpressiveButtonStyle.Size.small.iconSize

    var body: some View {
        if systemImage == nil && slots.icon == nil {
            text
        } else if showsLabel {
            Label { text } icon: { icon }
        } else {
            icon
                .expressiveIconSize(iconSize)
                .accessibilityLabel(Text(label))
        }
    }

    @ViewBuilder
    private var text: some View {
        if let label = slots.label { label } else { Text(label) }
    }

    @ViewBuilder
    private var icon: some View {
        if let icon = slots.icon { icon } else if let systemImage { Image(systemName: systemImage) }
    }
}

/// Says so when its button has been given no room.
private struct ExpressiveHiddenItemReporter: View {
    let index: Int

    var body: some View {
        GeometryReader { proxy in
            Color.clear.preference(key: ExpressiveHiddenItemsKey.self, value: proxy.size.width > 0 ? [] : [index])
        }
    }
}

private struct ExpressiveHiddenItemsKey: PreferenceKey {
    static let defaultValue: Set<Int> = []

    static func reduce(value: inout Set<Int>, nextValue: () -> Set<Int>) {
        value.formUnion(nextValue())
    }
}
