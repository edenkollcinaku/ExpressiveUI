import SwiftUI

/// What an ``ExpressiveNavigationSuiteScaffold`` shows its destinations in. Compose's
/// `NavigationSuiteType`.
public enum ExpressiveNavigationSuiteType: Hashable, Sendable {
    /// An ``ExpressiveShortNavigationBar`` with the labels under the icons.
    case shortBarCompact
    /// The same bar with the labels beside the icons, and the destinations in the middle.
    case shortBarMedium
    /// An ``ExpressiveWideNavigationRail`` that is closed.
    case wideRailCollapsed
    /// The same rail, open. No window gets it by itself.
    case wideRailExpanded
    /// A bar 80pt high. Material recommends the short one.
    case bar
    /// An ``ExpressiveNavigationRail``. Material recommends the wide one.
    case rail
    /// An ``ExpressiveDrawerSheet`` that is always there. Material recommends the open wide rail.
    case drawer
    /// Nothing, and no primary action either.
    case none

    /// A short bar in a window that is narrow or low, and a closed rail in any other. Compose's
    /// `NavigationSuiteScaffoldDefaults.navigationSuiteType`.
    public static func standard(for window: ExpressiveWindowSizeClass) -> ExpressiveNavigationSuiteType {
        if window.width == .compact { return .shortBarCompact }
        if window.height == .compact { return .shortBarMedium }
        return .wideRailCollapsed
    }

    enum Side {
        case bottom, leading
    }

    /// Where the page makes room for it.
    var side: Side? {
        switch self {
        case .shortBarCompact, .shortBarMedium, .bar: return .bottom
        case .wideRailCollapsed, .wideRailExpanded, .rail, .drawer: return .leading
        case .none: return nil
        }
    }

    /// How high the bar is or how wide the rail, before there is one to measure.
    var usualThickness: CGFloat {
        switch self {
        case .shortBarCompact, .shortBarMedium: return 64
        case .bar, .rail: return 80
        case .wideRailCollapsed: return 96
        case .wideRailExpanded: return ExpressiveWideNavigationRailLayout.expandedWidth
        case .drawer: return ExpressiveDrawerSheet<EmptyView>.maximumWidth
        case .none: return 0
        }
    }
}

/// Whether the navigation of an ``ExpressiveNavigationSuiteScaffold`` is to be seen, and the means of
/// putting it away. Compose's `NavigationSuiteScaffoldState`.
///
/// ```swift
/// @StateObject private var navigation = ExpressiveNavigationSuiteState()
///
/// Button("Read") { Task { await navigation.hide() } }
/// ```
///
/// ``show()``, ``hide()`` and ``toggle()`` wait until it has arrived, and return false if it was sent
/// back on the way.
@MainActor
public final class ExpressiveNavigationSuiteState: ObservableObject {
    public enum Value: Hashable, Sendable {
        case visible, hidden
    }

    /// Where the navigation last came to rest.
    @Published public private(set) var currentValue: Value
    /// Where it is, or is on its way to.
    @Published public private(set) var targetValue: Value
    @Published public private(set) var isAnimating = false

    /// Of the scaffold's own, whatever the theme's motion scheme.
    nonisolated static let spring = ExpressiveSpring(dampingRatio: 0.9, stiffness: 700)

    /// False while whoever is looking has asked for less motion.
    var isAnimated = true
    private var changes = 0

    public init(initialValue: Value = .visible) {
        currentValue = initialValue
        targetValue = initialValue
    }

    @discardableResult
    public func show() async -> Bool { await move(to: .visible) }

    @discardableResult
    public func hide() async -> Bool { await move(to: .hidden) }

    @discardableResult
    public func toggle() async -> Bool { await move(to: targetValue == .visible ? .hidden : .visible) }

    /// Goes there without moving. Compose's `snapTo`.
    public func snap(to value: Value) {
        changes += 1
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            currentValue = value
            targetValue = value
            isAnimating = false
        }
    }

    private func move(to value: Value) async -> Bool {
        guard value != targetValue || isAnimating else { return true }
        guard isAnimated else {
            snap(to: value)
            return true
        }
        changes += 1
        let change = changes
        targetValue = value
        isAnimating = true
        // On its own, so that a caller who goes away does not cut the wait short for everyone else.
        let journey = Task {
            try? await Task.sleep(nanoseconds: UInt64(ExpressiveWideNavigationRailState.duration(of: Self.spring) * 1e9))
        }
        await journey.value
        guard change == changes else { return false }
        currentValue = value
        isAnimating = false
        return true
    }
}

// MARK: - Destinations

/// One destination in an ``ExpressiveNavigationSuiteScaffold``, which is an ``ExpressiveNavigationItem``
/// in a bar or a rail and an ``ExpressiveNavigationDrawerItem`` in a drawer. Compose's
/// `NavigationSuiteItem`.
///
/// For destinations that are a name and an SF Symbol, hand the scaffold an array of
/// ``ExpressiveNavigationBarItem`` instead.
public struct ExpressiveNavigationSuiteItem<Label: View, Icon: View, Badge: View>: View {
    @Environment(\.expressiveNavigationSuiteType) private var type

    private let isSelected: Bool
    private let alwaysShowLabel: Bool
    private let colors: ExpressiveNavigationItemColors?
    private let drawerColors: ExpressiveNavigationDrawerItemColors
    private let action: () -> Void
    private let label: Label
    private let icon: Icon
    private let badge: Badge

    /// - Parameters:
    ///   - isSelected: Whether this is the destination on screen.
    ///   - alwaysShowLabel: `false` keeps the label for the current destination only. Of the
    ///     ``ExpressiveNavigationSuiteType/rail``; the others always show it.
    ///   - colors: In a bar or a rail.
    ///   - drawerColors: In a drawer.
    ///   - action: Runs on every tap, on the current destination too.
    ///   - badge: On the icon's corner, or at the end of the line in a drawer. Usually an
    ///     ``ExpressiveNavigationBadge``.
    public init(
        isSelected: Bool,
        alwaysShowLabel: Bool = true,
        colors: ExpressiveNavigationItemColors? = nil,
        drawerColors: ExpressiveNavigationDrawerItemColors = ExpressiveNavigationDrawerItemColors(),
        action: @escaping () -> Void,
        @ViewBuilder label: () -> Label = { EmptyView() },
        @ViewBuilder icon: () -> Icon,
        @ViewBuilder badge: () -> Badge = { EmptyView() }
    ) {
        self.isSelected = isSelected
        self.alwaysShowLabel = alwaysShowLabel
        self.colors = colors
        self.drawerColors = drawerColors
        self.action = action
        self.label = label()
        self.icon = icon()
        self.badge = badge()
    }

    public var body: some View {
        if type == .drawer {
            ExpressiveNavigationDrawerItem(isSelected: isSelected, colors: drawerColors, action: action) {
                label
            } icon: {
                icon
            } badge: {
                badge
            }
        } else {
            ExpressiveNavigationItem(isSelected: isSelected, colors: colors, action: action) {
                label
            } icon: {
                icon
            } badge: {
                badge
            }
            .transformEnvironment(\.expressiveNavigationItemStyle) { style in
                if type == .rail { style.alwaysShowsLabel = alwaysShowLabel }
            }
        }
    }
}

/// The destinations of a scaffold that was given an array of them.
public struct ExpressiveNavigationSuiteItems<Value: Hashable>: View {
    @Environment(\.expressiveNavigationSuiteType) private var type
    let selection: Binding<Value>
    let items: [ExpressiveNavigationBarItem<Value>]
    let onReselect: ((Value) -> Void)?

    public var body: some View {
        if type == .drawer {
            ForEach(items) { item in
                let isSelected = item.value == selection.wrappedValue
                ExpressiveNavigationDrawerItem(isSelected: isSelected) {
                    selection.wrappedValue = item.value
                    if isSelected { onReselect?(item.value) }
                } label: {
                    (item.label ?? item.accessibilityLabel).map { Text($0) }
                } icon: {
                    Image(systemName: isSelected ? item.selectedSystemImage ?? item.systemImage : item.systemImage)
                } badge: {
                    item.badge
                }
                .disabled(!item.isEnabled)
            }
        } else {
            ExpressiveNavigationItems(selection: selection, items: items, onReselect: onReselect)
        }
    }
}

private struct ExpressiveNavigationSuiteTypeKey: EnvironmentKey {
    static let defaultValue = ExpressiveNavigationSuiteType.shortBarCompact
}

extension EnvironmentValues {
    /// What the destinations are in.
    var expressiveNavigationSuiteType: ExpressiveNavigationSuiteType {
        get { self[ExpressiveNavigationSuiteTypeKey.self] }
        set { self[ExpressiveNavigationSuiteTypeKey.self] = newValue }
    }
}
