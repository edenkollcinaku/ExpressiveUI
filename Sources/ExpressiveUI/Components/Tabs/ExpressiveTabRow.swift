import SwiftUI

/// Which of Material's two rows of tabs this is.
public enum ExpressiveTabRowStyle: Equatable, Sendable {
    /// The main destinations of a screen, under its top app bar. The indicator is as wide as the
    /// selected tab's content. `PrimaryTabRow`.
    case primary
    /// A division of the content beneath primary tabs. The indicator is as wide as the tab.
    /// `SecondaryTabRow`.
    case secondary
}

/// How the tabs share the row out.
public enum ExpressiveTabRowLayout: Equatable, Sendable {
    /// Every tab at once, each as wide as the next.
    case fixed
    /// Each tab as wide as its content, scrolling sideways when they do not fit. Compose's
    /// `PrimaryScrollableTabRow` and `SecondaryScrollableTabRow`.
    ///
    /// - Parameters:
    ///   - edgePadding: The space before the first tab and after the last. It is there to show that
    ///     the row scrolls. `ScrollableTabRowEdgeStartPadding`.
    ///   - minTabWidth: The least a tab is wide, whatever it holds. `ScrollableTabRowMinTabWidth`.
    case scrollable(edgePadding: CGFloat = 52, minTabWidth: CGFloat = 90)
}

/// The colours of an ``ExpressiveTabRow``. One left nil is the theme's.
public struct ExpressiveTabRowColors: Equatable, Sendable {
    /// Behind the tabs. `surface`.
    public var container: Color?
    /// The selected tab's text and icon, and the ripple of every tab. `primary` in a primary row and
    /// `onSurface` in a secondary one.
    public var selectedContent: Color?
    /// The other tabs' text and icons. The same as the selected one's until you say otherwise, as in
    /// Compose. `onSurfaceVariant` is what Material's guidelines draw.
    public var unselectedContent: Color?
    /// `primary`, in both rows.
    public var indicator: Color?
    /// The line under the tabs. `outlineVariant`. Make it clear to have none.
    public var divider: Color?

    public init(
        container: Color? = nil,
        selectedContent: Color? = nil,
        unselectedContent: Color? = nil,
        indicator: Color? = nil,
        divider: Color? = nil
    ) {
        self.container = container
        self.selectedContent = selectedContent
        self.unselectedContent = unselectedContent
        self.indicator = indicator
        self.divider = divider
    }
}

/// A row of Material 3 tabs with an indicator under the selected one.
///
/// ```swift
/// ExpressiveTabRow(selection: $trip) {
///     ExpressiveTab("Flights", systemImage: "airplane", value: Trip.flights)
///     ExpressiveTab("Trips", systemImage: "suitcase", value: Trip.trips)
///     ExpressiveTab("Explore", systemImage: "safari", value: Trip.explore)
/// }
/// ```
///
/// The row draws the tabs and reports the choice. Which page that shows is the caller's business, so
/// it goes with a `switch`, a paged `TabView`, or whatever the screen already has.
///
/// Four of Compose's functions are this one view: `style` picks the primary or the secondary row,
/// and `layout` whether the tabs share the width or scroll.
///
/// ```swift
/// ExpressiveTabRow(selection: $genre, style: .secondary, layout: .scrollable()) {
///     ForEach(genres) { ExpressiveTab(Text($0.name), value: $0.id) }
/// }
/// ```
public struct ExpressiveTabRow<Value: Hashable, Tabs: View>: View {
    @Environment(\.expressiveColors) private var theme
    @Environment(\.expressiveTonalElevation) private var tonalElevation

    private let selection: Binding<Value>
    private let style: ExpressiveTabRowStyle
    private let layout: ExpressiveTabRowLayout
    private let colors: ExpressiveTabRowColors
    private let tabs: Tabs
    private let indicator: ((ExpressiveTabIndicatorContext) -> AnyView)?
    private let divider: AnyView?

    /// - Parameters:
    ///   - selection: The value of the selected tab.
    ///   - style: Primary, or secondary beneath it.
    ///   - layout: Whether the tabs share the width or scroll.
    ///   - colors: What to draw in other than the theme's colours.
    ///   - tabs: The ``ExpressiveTab``s.
    public init(
        selection: Binding<Value>,
        style: ExpressiveTabRowStyle = .primary,
        layout: ExpressiveTabRowLayout = .fixed,
        colors: ExpressiveTabRowColors = .init(),
        @ViewBuilder tabs: () -> Tabs
    ) {
        self.selection = selection
        self.style = style
        self.layout = layout
        self.colors = colors
        self.tabs = tabs()
        indicator = nil
        divider = nil
    }

    /// A row with an indicator of your own. It is laid out over the whole row, on top of the tabs,
    /// and is told where every tab is. ``SwiftUI/View/expressiveTabIndicatorOffset(_:matchesContentWidth:)``
    /// puts it on the selected tab and moves it as the built-in ones move.
    public init<Indicator: View>(
        selection: Binding<Value>,
        style: ExpressiveTabRowStyle = .primary,
        layout: ExpressiveTabRowLayout = .fixed,
        colors: ExpressiveTabRowColors = .init(),
        @ViewBuilder tabs: () -> Tabs,
        @ViewBuilder indicator: @escaping (ExpressiveTabIndicatorContext) -> Indicator
    ) {
        self.selection = selection
        self.style = style
        self.layout = layout
        self.colors = colors
        self.tabs = tabs()
        self.indicator = { AnyView(indicator($0)) }
        divider = nil
    }

    /// A row with a divider of your own along its bottom edge as well.
    public init<Indicator: View, Divider: View>(
        selection: Binding<Value>,
        style: ExpressiveTabRowStyle = .primary,
        layout: ExpressiveTabRowLayout = .fixed,
        colors: ExpressiveTabRowColors = .init(),
        @ViewBuilder tabs: () -> Tabs,
        @ViewBuilder indicator: @escaping (ExpressiveTabIndicatorContext) -> Indicator,
        @ViewBuilder divider: () -> Divider
    ) {
        self.selection = selection
        self.style = style
        self.layout = layout
        self.colors = colors
        self.tabs = tabs()
        self.indicator = { AnyView(indicator($0)) }
        self.divider = AnyView(divider())
    }

    public var body: some View {
        row
            .environment(\.expressiveTabRow, context)
            .background(theme.tinted(colors.container ?? theme.surface, at: tonalElevation))
            .expressiveMovesAsOne()
            .accessibilityElement(children: .contain)
            .modifier(TabBarTrait())
    }

    @ViewBuilder private var row: some View {
        switch layout {
        case .fixed:
            ExpressiveFixedTabsLayout { tabs }
                .overlay(alignment: .bottom) { line }
                .modifier(indicatorOverlay)
        case let .scrollable(edgePadding, minTabWidth):
            ScrollView(.horizontal, showsIndicators: false) {
                ExpressiveScrollingTabsLayout(edgePadding: edgePadding, minTabWidth: minTabWidth) { tabs }
                    .modifier(indicatorOverlay)
            }
            .modifier(BounceOnlyWhenScrollable())
            // Behind the tabs here and in front of them in a fixed row, which is where Compose draws
            // it. It shows only while a tab is pressed.
            .background(alignment: .bottom) { line }
        }
    }

    private var context: ExpressiveTabRowContext {
        let selected = colors.selectedContent ?? (style == .primary ? theme.primary : theme.onSurface)
        return ExpressiveTabRowContext(
            selectedContent: selected,
            unselectedContent: colors.unselectedContent,
            isSelected: { ($0.base as? Value) == selection.wrappedValue },
            select: { if let value = $0.base as? Value { selection.wrappedValue = value } }
        )
    }

    @ViewBuilder private var line: some View {
        if let divider {
            divider
        } else {
            // `DividerTokens.Thickness`.
            Rectangle()
                .fill(colors.divider ?? theme.outlineVariant)
                .frame(height: 1)
                .accessibilityHidden(true)
        }
    }

    private var indicatorOverlay: some ViewModifier {
        TabIndicatorOverlay(
            scrolls: layout != .fixed, isSelected: { ($0.base as? Value) == selection.wrappedValue }
        ) { context in
            if let indicator {
                indicator(context)
            } else if style == .primary {
                ExpressivePrimaryTabIndicator(color: colors.indicator)
                    .expressiveTabIndicatorOffset(context, matchesContentWidth: true)
            } else {
                ExpressiveSecondaryTabIndicator(color: colors.indicator)
                    .expressiveTabIndicatorOffset(context)
            }
        }
    }
}

/// VoiceOver reads the buttons in a tab bar as tabs, and says which of how many each one is.
/// Compose's `selectableGroup()`. Before iOS 17 there is no such trait, and they are buttons that
/// say whether they are selected.
struct TabBarTrait: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 17, macOS 14, *) {
            content.accessibilityAddTraits(.isTabBar)
        } else {
            content
        }
    }
}

private struct BounceOnlyWhenScrollable: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 16.4, macOS 13.3, *) {
            content.scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        } else {
            content
        }
    }
}

// MARK: - What the row tells its tabs

struct ExpressiveTabRowContext {
    let selectedContent: Color
    let unselectedContent: Color?
    let isSelected: (AnyHashable) -> Bool
    let select: (AnyHashable) -> Void
}

private struct ExpressiveTabRowContextKey: EnvironmentKey {
    static let defaultValue: ExpressiveTabRowContext? = nil
}

extension EnvironmentValues {
    var expressiveTabRow: ExpressiveTabRowContext? {
        get { self[ExpressiveTabRowContextKey.self] }
        set { self[ExpressiveTabRowContextKey.self] = newValue }
    }
}
