import SwiftUI

/// Where a destination's icon is. Compose's `NavigationItemIconPosition`.
public enum ExpressiveNavigationIconPosition: Hashable, Sendable {
    /// Above the label, for a narrow window.
    case top
    /// Beside it, in one pill with it, for a wider one.
    case leading
}

/// One destination in a navigation bar or rail.
///
/// ```swift
/// ExpressiveNavigationRail {
///     ForEach(mailboxes) { mailbox in
///         ExpressiveNavigationItem(isSelected: mailbox == current) {
///             current = mailbox
///         } label: {
///             Text(mailbox.name)
///         } icon: {
///             mailbox.icon
///         }
///     }
/// }
/// ```
///
/// It takes its measurements from what it is in, so the same view goes in a bar, a short bar and either
/// rail. For destinations that are a name and an SF Symbol, hand the bar an array of
/// ``ExpressiveNavigationBarItem`` instead. Compose's `NavigationBarItem`, `ShortNavigationBarItem`,
/// `NavigationRailItem` and `WideNavigationRailItem`.
public struct ExpressiveNavigationItem<Label: View, Icon: View, Badge: View>: View {
    private let isSelected: Bool
    private let colors: ExpressiveNavigationItemColors?
    private let action: () -> Void
    private let label: Label?
    private let icon: Icon
    private let badge: Badge
    /// What the item is called where its label is not to be seen.
    private let spoken: Text?

    /// - Parameters:
    ///   - isSelected: Whether this is the destination on screen.
    ///   - colors: In place of the bar's own `itemColors`.
    ///   - action: Runs on every tap, on the current destination too.
    ///   - label: Left empty, the item is an icon in the middle of its pill, and wants an
    ///     `accessibilityLabel`.
    ///   - icon: Drawn in a 24pt box. VoiceOver reads the label and leaves the icon out.
    ///   - badge: On the icon's corner. Usually an ``ExpressiveNavigationBadge``.
    public init(
        isSelected: Bool,
        colors: ExpressiveNavigationItemColors? = nil,
        action: @escaping () -> Void,
        @ViewBuilder label: () -> Label = { EmptyView() },
        @ViewBuilder icon: () -> Icon,
        @ViewBuilder badge: () -> Badge = { EmptyView() }
    ) {
        self.init(
            isSelected: isSelected, colors: colors, action: action,
            label: Label.self == EmptyView.self ? nil : label(), icon: icon(), badge: badge(), spoken: nil
        )
    }

    fileprivate init(
        isSelected: Bool, colors: ExpressiveNavigationItemColors?, action: @escaping () -> Void,
        label: Label?, icon: Icon, badge: Badge, spoken: Text?
    ) {
        self.isSelected = isSelected
        self.colors = colors
        self.action = action
        self.label = label
        self.icon = icon
        self.badge = badge
        self.spoken = spoken
    }

    public var body: some View {
        Button(changingLabel: action) {
            ExpressiveNavigationItemContent(
                isSelected: isSelected, colors: colors, label: label, icon: icon, badge: badge
            )
        }
        .buttonStyle(
            ExpressivePressStyle { label, isPressed in
                label.environment(\.expressiveNavigationItemIsPressed, isPressed)
            }
        )
        .modifier(ExpressiveNavigationItemName(name: spoken, badge: badge as? ExpressiveNavigationBadge?))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        // Where the item is belongs to the bar. A rail that opens moves its items a frame at a time.
        .expressiveMovesAsOne()
    }
}

public extension ExpressiveNavigationItem
where Label == Text, Icon == Image, Badge == ExpressiveNavigationBadge? {
    /// A destination with a name and an SF Symbol.
    ///
    /// - Parameters:
    ///   - selectedSystemImage: The icon while this is the current destination, usually the filled one.
    ///     Leave it out to keep `systemImage` in both states.
    init(
        _ title: LocalizedStringKey,
        systemImage: String,
        selectedSystemImage: String? = nil,
        badge: ExpressiveNavigationBadge? = nil,
        isSelected: Bool,
        colors: ExpressiveNavigationItemColors? = nil,
        action: @escaping () -> Void
    ) {
        self.init(
            isSelected: isSelected, colors: colors, action: action, label: Text(title),
            icon: Image(systemName: isSelected ? selectedSystemImage ?? systemImage : systemImage),
            badge: badge, spoken: Text(title)
        )
    }
}

extension ExpressiveNavigationItem
where Label == Text, Icon == Image, Badge == ExpressiveNavigationBadge? {
    init<Value: Hashable>(
        _ item: ExpressiveNavigationBarItem<Value>, isSelected: Bool, action: @escaping () -> Void
    ) {
        self.init(
            isSelected: isSelected, colors: nil, action: action,
            label: item.label.map { Text($0) },
            icon: Image(systemName: isSelected ? item.selectedSystemImage ?? item.systemImage : item.systemImage),
            badge: item.badge, spoken: (item.accessibilityLabel ?? item.label).map { Text($0) }
        )
    }
}

/// Says the name of an item that shows it only while it is selected, and has the badge read after it.
private struct ExpressiveNavigationItemName: ViewModifier {
    let name: Text?
    let badge: ExpressiveNavigationBadge??

    @ViewBuilder
    func body(content: Content) -> some View {
        if let name {
            content
                .accessibilityLabel(name)
                .accessibilityValue(badge.flatMap { $0 }?.spoken ?? Text(verbatim: ""))
        } else {
            content
        }
    }
}

// MARK: - The badge

/// What a destination has to report: a dot, a number or a word on the corner of its icon.
///
/// ```swift
/// ExpressiveNavigationBarItem(
///     value: .inbox, systemImage: "tray", label: "Inbox",
///     badge: .count(unread, accessibilityLabel: "\(unread) unread")
/// )
/// ```
public struct ExpressiveNavigationBadge: View {
    private enum Content {
        case dot
        case count(Int)
        case text(LocalizedStringKey)
    }

    private let content: Content
    private let label: LocalizedStringKey?

    /// Something is new. Without an `accessibilityLabel` it is not read out.
    public static func dot(accessibilityLabel: LocalizedStringKey? = nil) -> ExpressiveNavigationBadge {
        ExpressiveNavigationBadge(content: .dot, label: accessibilityLabel)
    }

    /// How many are new, and nothing at all when that is 0. Over 999 it is "999+".
    public static func count(
        _ count: Int, accessibilityLabel: LocalizedStringKey? = nil
    ) -> ExpressiveNavigationBadge {
        ExpressiveNavigationBadge(content: .count(count), label: accessibilityLabel)
    }

    public static func text(
        _ text: LocalizedStringKey, accessibilityLabel: LocalizedStringKey? = nil
    ) -> ExpressiveNavigationBadge {
        ExpressiveNavigationBadge(content: .text(text), label: accessibilityLabel)
    }

    @ViewBuilder
    public var body: some View {
        switch content {
        case .dot: ExpressiveBadge()
        case let .count(count): if count > 0 { ExpressiveBadge(count) }
        case let .text(text): ExpressiveBadge(text)
        }
    }

    var spoken: Text? {
        if case .count(...0) = content { return nil }
        if let label { return Text(label) }
        switch content {
        case .dot: return nil
        case let .count(count): return Text(count, format: .number)
        case let .text(text): return Text(text)
        }
    }
}

// MARK: - How a bar tells its items what to be

/// What a bar or a rail decides for the destinations in it.
struct ExpressiveNavigationItemStyle: Equatable {
    enum Place: Equatable {
        case bar
        case shortBar(ExpressiveNavigationIconPosition)
        case rail
        case wideRail(isExpanded: Bool, padding: ExpressiveNavigationRailIndicatorPadding)
    }

    var place = Place.shortBar(.top)
    var alwaysShowsLabel = true
    var colors = ExpressiveNavigationItemColors()

    /// Whether the label is on the pill, or on its way there.
    var isBesideIcon: Bool {
        switch place {
        case .bar, .rail: return false
        case let .shortBar(position): return position == .leading
        case let .wideRail(isExpanded, _): return isExpanded
        }
    }
}

private struct ExpressiveNavigationItemStyleKey: EnvironmentKey {
    static let defaultValue = ExpressiveNavigationItemStyle()
}

private struct ExpressiveNavigationItemIsPressedKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var expressiveNavigationItemStyle: ExpressiveNavigationItemStyle {
        get { self[ExpressiveNavigationItemStyleKey.self] }
        set { self[ExpressiveNavigationItemStyleKey.self] = newValue }
    }

    fileprivate var expressiveNavigationItemIsPressed: Bool {
        get { self[ExpressiveNavigationItemIsPressedKey.self] }
        set { self[ExpressiveNavigationItemIsPressedKey.self] = newValue }
    }
}

// MARK: - Drawing

private struct ExpressiveNavigationItemContent<Label: View, Icon: View, Badge: View>: View {
    @Environment(\.expressiveNavigationItemStyle) private var style
    @Environment(\.expressiveColors) private var theme
    @Environment(\.expressiveContentColor) private var barContentColor
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.expressiveNavigationItemIsPressed) private var isPressed
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.layoutDirection) private var direction
    @State private var touch = ExpressiveTouchPoint()
    @State private var isHovered = false

    let isSelected: Bool
    let colors: ExpressiveNavigationItemColors?
    let label: Label?
    let icon: Icon
    let badge: Badge

    var body: some View {
        ExpressiveAnimatedNumber(value: isSelected ? 1 : 0, animation: spring) { selection in
            ExpressiveAnimatedNumber(value: isExpanded ? 1 : 0, animation: motion.defaultSpatial) { position in
                parts(selection: selection, position: position)
            }
        }
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
    }

    /// The older bar and rail are quicker than the two that came after them.
    private var spring: Animation { isBaseline ? motion.fastSpatial : motion.defaultSpatial }

    private var isBaseline: Bool { style.place == .bar || style.place == .rail }

    private var isExpanded: Bool {
        if case .wideRail(isExpanded: true, _) = style.place { return true }
        return false
    }

    private func parts(selection: CGFloat, position: CGFloat) -> some View {
        let colors = colors ?? style.colors
        let shape = ExpressiveCornerShape(.full)
        return ExpressiveNavigationItemLayout(
            style: style, hasLabel: label != nil, selection: selection, position: position,
            touch: touch, direction: direction
        ) {
            shape.fill(colors.indicator(theme: theme))
                .opacity(isBaseline ? (isSelected ? 1 : 0) : min(max(selection, 0), 1))
                .animation(isBaseline ? motion.defaultEffects : nil, value: isSelected)

            // One view, whatever is in the slot: the layout counts them.
            ZStack { icon }
                .expressiveIconSize(ExpressiveNavigationItemGeometry.iconSize)
                // The items of the short bar and the wide rail change their icon's colour at once.
                .modifier(
                    TabContentColor(
                        color: colors.icon(isSelected: isSelected, isEnabled: isEnabled, theme: theme),
                        isSelected: isSelected, animation: isBaseline ? motion.defaultEffects : nil
                    )
                )
                .expressiveAccessibilityHidden(label != nil && showsLabel)
                .expressiveBadge { badge }
                // A badge too wide for the gap goes over the label, except in a wide rail.
                .zIndex(isWideRail ? 0 : 1)

            if let label {
                text(label, position: position)
                    .modifier(
                        TabContentColor(
                            color: colors.text(
                                isSelected: isSelected, isEnabled: isEnabled, isBesideIcon: style.isBesideIcon,
                                theme: theme
                            ),
                            isSelected: isSelected, animation: isShortBar ? nil : motion.defaultEffects
                        )
                    )
                    .opacity(showsLabel ? 1 : 0)
                    .animation(motion.defaultEffects, value: showsLabel)
                    .opacity(isWideRail ? ExpressiveNavigationItemGeometry.labelOpacity(at: position) : 1)
            }

            // The bar's content colour, not the icon's, and over everything. Unlike the pill it does not
            // grow, so a press on another destination shows at its full width at once.
            Color.clear.expressiveStateLayer(
                barContentColor, in: shape, isPressed: isPressed, isHovered: isHovered,
                touch: touch, isEnabled: isEnabled
            )
            .zIndex(2)

            ExpressiveOnScreen { ExpressiveTouchProbe(point: touch) }.accessibilityHidden(true).zIndex(2)
        }
        .expressiveBadgeBounds()
    }

    private var isShortBar: Bool {
        if case .shortBar = style.place { return true }
        return false
    }

    private var isWideRail: Bool {
        if case .wideRail = style.place { return true }
        return false
    }

    private var showsLabel: Bool { style.alwaysShowsLabel || isSelected }

    /// `labelMedium` under the icon and `labelLarge` beside it in a rail. A label on its way from one to
    /// the other changes half way, where it is not to be seen.
    private func text(_ label: Label, position: CGFloat) -> some View {
        let role: KeyPath<ExpressiveTypography, ExpressiveTextStyle> =
            isWideRail && position >= 0.5 ? \.labelLarge : \.labelMedium
        return Group {
            if let text = label as? Text {
                text.expressiveTextStyle(role)
            } else {
                label.expressiveSlotTextStyle(role)
            }
        }
        .multilineTextAlignment(.leading)
    }
}

/// Lays the parts of a destination out: the pill, the icon, the label if there is one, the state layer
/// and the probe that finds out where a finger lands.
private struct ExpressiveNavigationItemLayout: Layout {
    let style: ExpressiveNavigationItemStyle
    let hasLabel: Bool
    let selection: CGFloat
    let position: CGFloat
    let touch: ExpressiveTouchPoint
    let direction: LayoutDirection

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        geometry(for: proposal, subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        // The width as it was offered. That of the bounds is what came of it, with the label's own in it.
        let geometry = geometry(for: ProposedViewSize(width: proposal.width, height: bounds.height), subviews)
        // An item is given the size it asked for or more, and the older bar's items keep to its middle.
        let top = bounds.minY + (bounds.height - geometry.size.height) / 2
        let left = bounds.minX + (bounds.width - geometry.size.width) / 2
        func place(_ index: Int, _ frame: CGRect) {
            subviews[index].place(
                at: CGPoint(x: left + frame.minX, y: top + frame.minY), proposal: ProposedViewSize(frame.size)
            )
        }
        place(0, geometry.indicator)
        place(1, CGRect(origin: geometry.icon, size: subviews[1].sizeThatFits(.unspecified)))
        if hasLabel, let label = geometry.label {
            place(2, CGRect(origin: label, size: labelSize(for: proposal.width, subviews)))
        }
        place(subviews.count - 2, geometry.stateLayer)
        place(subviews.count - 1, CGRect(origin: CGPoint(x: bounds.minX - left, y: bounds.minY - top), size: bounds.size))

        let layer = geometry.stateLayer.offsetBy(dx: left - bounds.minX, dy: top - bounds.minY)
        touch.origin = CGPoint(
            x: direction == .leftToRight ? layer.minX : bounds.width - layer.maxX, y: layer.minY
        )
    }

    private func labelSize(for width: CGFloat?, _ subviews: Subviews) -> CGSize {
        let icon = ExpressiveNavigationItemGeometry.iconSize
        var available = width
        switch style.place {
        case .bar, .rail, .shortBar(.top): break
        case .shortBar(.leading):
            available = width.map { $0 - icon - ExpressiveNavigationItemGeometry.iconLabelGap }
        case let .wideRail(isExpanded, padding):
            guard isExpanded else { break }
            // Compose leaves the pill out of this, and a label too long for the rail runs out of both. A
            // modal rail that has yet to widen has room for the label under the icon and not beside it.
            available = width.map {
                max(
                    $0 - ExpressiveNavigationItemGeometry.railMargin - padding.expanded.leading - icon
                        - ExpressiveNavigationItemGeometry.railIconLabelGap - padding.expanded.trailing,
                    min($0, ExpressiveNavigationItemGeometry.railWidth)
                )
            }
        }
        return subviews[2].sizeThatFits(ProposedViewSize(width: available.map { max($0, 0) }, height: nil))
    }

    private func geometry(for proposal: ProposedViewSize, _ subviews: Subviews) -> ExpressiveNavigationItemGeometry {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let height = proposal.height.flatMap { $0.isFinite ? $0 : nil }
        let icon = subviews[1].sizeThatFits(.unspecified)
        let label = hasLabel ? labelSize(for: width, subviews) : nil
        switch style.place {
        case .bar:
            return .baseline(
                icon: icon, label: label, width: width, minWidth: 0, minHeight: 80,
                circlesUnlabelledIcon: false, alwaysShowsLabel: style.alwaysShowsLabel, selection: selection
            )
        case .rail:
            return .baseline(
                icon: icon, label: label, width: nil, minWidth: 80, minHeight: 56,
                circlesUnlabelledIcon: true, alwaysShowsLabel: style.alwaysShowsLabel, selection: selection
            )
        case .shortBar(.top):
            return .iconOnTop(icon: icon, label: label, width: width, height: height, selection: selection)
        case .shortBar(.leading):
            return .iconBesideLabel(icon: icon, label: label, width: width, height: height, selection: selection)
        case let .wideRail(isExpanded, padding):
            return .morphing(
                icon: icon, label: label, height: height, padding: padding,
                isExpanded: isExpanded, position: position, selection: selection
            )
        }
    }
}
