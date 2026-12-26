import SwiftUI

/// Material 3's navigation rail: the top-level destinations of a wide window, in a narrow column down
/// its leading side. Compose's `NavigationRail`.
///
/// ```swift
/// HStack(spacing: 0) {
///     ExpressiveNavigationRail(selection: $tab, items: tabs) {
///         Button("Menu", systemImage: "line.3.horizontal", action: openMenu)
///             .buttonStyle(.expressiveIcon)
///     }
///     page
/// }
/// ```
///
/// Material asks for three to seven destinations. ``ExpressiveWideNavigationRail`` is the one it
/// recommends for new apps, which can also open and put its labels beside its icons.
///
/// The rail is as high as the space it is given, and its container goes on into the safe area above,
/// below and on the leading side.
public struct ExpressiveNavigationRail<Header: View, Content: View>: View {
    @Environment(\.expressiveColors) private var theme

    private let containerColor: Color?
    private let contentColor: Color?
    private let style: ExpressiveNavigationItemStyle
    private let header: Header
    private let content: Content

    /// - Parameters:
    ///   - alwaysShowLabel: `false` keeps the label for the current destination only.
    ///   - containerColor: `surface` unless you say otherwise.
    ///   - contentColor: What a press is tinted with. Left out, the role that is legible on the
    ///     container.
    ///   - header: Above the destinations: a menu button, a floating action button, a logo.
    ///   - content: Three to seven ``ExpressiveNavigationItem``s.
    public init(
        alwaysShowLabel: Bool = true,
        containerColor: Color? = nil,
        contentColor: Color? = nil,
        itemColors: ExpressiveNavigationItemColors = ExpressiveNavigationItemColors(),
        @ViewBuilder header: () -> Header = { EmptyView() },
        @ViewBuilder content: () -> Content
    ) {
        self.containerColor = containerColor
        self.contentColor = contentColor
        self.style = ExpressiveNavigationItemStyle(place: .rail, alwaysShowsLabel: alwaysShowLabel, colors: itemColors)
        self.header = header()
        self.content = content()
    }

    public var body: some View {
        // `NavigationRailVerticalPadding`, which is also between the items and around the lot.
        VStack(spacing: 4) {
            if Header.self != EmptyView.self {
                header
                // `NavigationRailHeaderPadding`.
                Color.clear.frame(width: 0, height: 8)
            }
            VStack(spacing: 4) { content }.expressiveNavigationTabs()
        }
        .padding(.vertical, 4)
        // `NavigationRailCollapsedTokens.NarrowContainerWidth`.
        .frame(minWidth: 80)
        .frame(maxHeight: .infinity, alignment: .top)
        .environment(\.expressiveNavigationItemStyle, style)
        .expressiveNavigationSurface(
            containerColor ?? theme.surface, contentColor: contentColor, edges: [.vertical, .leading], clips: true
        )
    }
}

public extension ExpressiveNavigationRail {
    /// - Parameters:
    ///   - selection: The destination currently shown.
    ///   - items: Three to seven destinations.
    ///   - onReselect: Runs when the current destination is tapped again, which is where an app scrolls
    ///     to the top or goes back to the first screen.
    init<Value: Hashable>(
        selection: Binding<Value>,
        items: [ExpressiveNavigationBarItem<Value>],
        alwaysShowLabel: Bool = true,
        containerColor: Color? = nil,
        contentColor: Color? = nil,
        itemColors: ExpressiveNavigationItemColors = ExpressiveNavigationItemColors(),
        @ViewBuilder header: () -> Header = { EmptyView() },
        onReselect: ((Value) -> Void)? = nil
    ) where Content == ExpressiveNavigationItems<Value> {
        self.init(
            alwaysShowLabel: alwaysShowLabel, containerColor: containerColor, contentColor: contentColor,
            itemColors: itemColors, header: header
        ) {
            ExpressiveNavigationItems(selection: selection, items: items, onReselect: onReselect)
        }
    }
}
