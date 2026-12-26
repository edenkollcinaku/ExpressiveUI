import SwiftUI

/// The colours of an ``ExpressiveNavigationDrawerItem``. A nil one comes from the theme. Compose's
/// `NavigationDrawerItemDefaults.colors`.
public struct ExpressiveNavigationDrawerItemColors: Equatable, Sendable {
    /// `secondaryContainer`.
    public var selectedContainer: Color?
    /// Nothing at all.
    public var unselectedContainer: Color?
    /// `onSecondaryContainer`.
    public var selectedIcon: Color?
    /// `onSurfaceVariant`.
    public var unselectedIcon: Color?
    /// `onSecondaryContainer`.
    public var selectedText: Color?
    /// `onSurfaceVariant`.
    public var unselectedText: Color?
    /// The text's colour.
    public var selectedBadge: Color?
    /// The text's colour.
    public var unselectedBadge: Color?

    public init(
        selectedContainer: Color? = nil,
        unselectedContainer: Color? = nil,
        selectedIcon: Color? = nil,
        unselectedIcon: Color? = nil,
        selectedText: Color? = nil,
        unselectedText: Color? = nil,
        selectedBadge: Color? = nil,
        unselectedBadge: Color? = nil
    ) {
        self.selectedContainer = selectedContainer
        self.unselectedContainer = unselectedContainer
        self.selectedIcon = selectedIcon
        self.unselectedIcon = unselectedIcon
        self.selectedText = selectedText
        self.unselectedText = unselectedText
        self.selectedBadge = selectedBadge
        self.unselectedBadge = unselectedBadge
    }

    func container(isSelected: Bool, theme: ExpressiveColors) -> Color {
        isSelected ? selectedContainer ?? theme.secondaryContainer : unselectedContainer ?? .clear
    }

    func icon(isSelected: Bool, theme: ExpressiveColors) -> Color {
        isSelected ? selectedIcon ?? theme.onSecondaryContainer : unselectedIcon ?? theme.onSurfaceVariant
    }

    func text(isSelected: Bool, theme: ExpressiveColors) -> Color {
        isSelected ? selectedText ?? theme.onSecondaryContainer : unselectedText ?? theme.onSurfaceVariant
    }

    func badge(isSelected: Bool, theme: ExpressiveColors) -> Color {
        (isSelected ? selectedBadge : unselectedBadge) ?? text(isSelected: isSelected, theme: theme)
    }
}

/// One destination in a navigation drawer. Compose's `NavigationDrawerItem`.
///
/// ```swift
/// ExpressiveNavigationDrawerItem("Inbox", systemImage: "tray", badge: "24", isSelected: true) {
///     open(.inbox)
/// }
/// .padding(.horizontal, 12)
/// ```
///
/// The 12pt either side are `NavigationDrawerItemDefaults.ItemPadding`, which Compose leaves to the
/// caller too.
public struct ExpressiveNavigationDrawerItem<Label: View, Icon: View, Badge: View>: View {
    @Environment(\.expressiveColors) private var theme
    @Environment(\.expressiveContentColor) private var surrounding
    @Environment(\.isEnabled) private var isEnabled

    /// `NavigationDrawerTokens.ActiveIndicatorHeight`.
    private let minimumHeight: CGFloat = 56

    private let isSelected: Bool
    private let shape: ExpressiveCornerShape
    private let colors: ExpressiveNavigationDrawerItemColors
    private let action: () -> Void
    private let label: Label
    private let icon: Icon
    private let badge: Badge

    /// - Parameters:
    ///   - isSelected: Whether this is the destination on screen.
    ///   - shape: `NavigationDrawerTokens.ActiveIndicatorShape`, a full corner.
    ///   - icon: Drawn in a 24pt box.
    ///   - badge: At the trailing end, in the label's colour. Usually a number.
    public init(
        isSelected: Bool,
        shape: ExpressiveCornerShape = ExpressiveCornerShape(.full),
        colors: ExpressiveNavigationDrawerItemColors = ExpressiveNavigationDrawerItemColors(),
        action: @escaping () -> Void,
        @ViewBuilder label: () -> Label,
        @ViewBuilder icon: () -> Icon = { EmptyView() },
        @ViewBuilder badge: () -> Badge = { EmptyView() }
    ) {
        self.isSelected = isSelected
        self.shape = shape
        self.colors = colors
        self.action = action
        self.label = label()
        self.icon = icon()
        self.badge = badge()
    }

    public var body: some View {
        let container = colors.container(isSelected: isSelected, theme: theme)
        Button(changingLabel: action) {
            HStack(spacing: 12) {
                if Icon.self != EmptyView.self {
                    icon
                        .expressiveIconSize(24)
                        .expressiveContentColor(enabled(colors.icon(isSelected: isSelected, theme: theme)))
                }
                text(label)
                    .expressiveContentColor(enabled(colors.text(isSelected: isSelected, theme: theme)))
                    .frame(maxWidth: .infinity, alignment: .leading)
                if Badge.self != EmptyView.self {
                    text(badge)
                        .expressiveContentColor(enabled(colors.badge(isSelected: isSelected, theme: theme)))
                        // The label has what the badge leaves it.
                        .layoutPriority(1)
                }
            }
            .padding(.leading, 16)
            .padding(.trailing, 24)
            .frame(minHeight: minimumHeight)
            .animation(nil, value: isSelected)
        }
        .buttonStyle(
            ExpressivePressStyle { [shape, isEnabled, isSelected, theme, surrounding] label, isPressed in
                label
                    .background(shape.fill(container).animation(nil, value: isSelected))
                    .contentShape(shape)
                    // The surface's own content colour, which is not the label's: an item without a
                    // container has the drawer's.
                    .expressiveStateLayer(
                        theme.contentColor(for: container) ?? surrounding, in: shape,
                        isPressed: isPressed, isEnabled: isEnabled
                    )
            }
        )
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        // The colours change at once, and so would their place in a drawer that is moving.
        .expressiveMovesAsOne()
    }

    /// A drawer sets no text style of its own on Android, so its items have the theme's default one and
    /// not the `labelLarge` the tokens name.
    @ViewBuilder
    private func text(_ slot: some View) -> some View {
        if let text = slot as? Text {
            text.expressiveTextStyle(\.bodyLarge)
        } else {
            slot.expressiveFont(\.bodyLarge)
        }
    }

    private func enabled(_ color: Color) -> Color {
        isEnabled ? color : theme.onSurface.opacity(0.38)
    }
}

public extension ExpressiveNavigationDrawerItem where Label == Text, Icon == Image?, Badge == Text? {
    /// An item with an SF Symbol and a line of text.
    ///
    /// - Parameters:
    ///   - systemImage: The icon while this is not the current destination.
    ///   - selectedSystemImage: The icon while it is, usually the filled one. Leave it out to keep
    ///     `systemImage` in both states.
    ///   - badge: A short text at the trailing end.
    init(
        _ title: LocalizedStringKey,
        systemImage: String? = nil,
        selectedSystemImage: String? = nil,
        badge: LocalizedStringKey? = nil,
        isSelected: Bool,
        shape: ExpressiveCornerShape = ExpressiveCornerShape(.full),
        colors: ExpressiveNavigationDrawerItemColors = ExpressiveNavigationDrawerItemColors(),
        action: @escaping () -> Void
    ) {
        let symbol = isSelected ? selectedSystemImage ?? systemImage : systemImage
        self.init(
            isSelected: isSelected, shape: shape, colors: colors, action: action,
            label: { Text(title) },
            icon: { symbol.map { Image(systemName: $0) } },
            badge: { badge.map { Text($0) } }
        )
    }
}
