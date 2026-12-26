import SwiftUI

/// Material 3's navigation bar: the row of top-level destinations across the bottom of a screen,
/// with a pill that settles behind the current one. Compose's `NavigationBar`.
///
/// ```swift
/// ExpressiveNavigationBar(selection: $tab, items: [
///     .init(value: .songs, systemImage: "house", selectedSystemImage: "house.fill", label: "Songs"),
///     .init(value: .artists, systemImage: "heart", selectedSystemImage: "heart.fill", label: "Artists"),
///     .init(value: .playlists, systemImage: "star", selectedSystemImage: "star.fill", label: "Playlists")
/// ])
/// ```
///
/// Material asks for three to five destinations. ``ExpressiveShortNavigationBar`` is the one it
/// recommends for new apps: 64pt high instead of 80, with a layout for wider windows.
///
/// Place it as the bottom inset of the screen it belongs to, which leaves the content above it
/// scrolling under nothing:
///
/// ```swift
/// content
///     .safeAreaInset(edge: .bottom, spacing: 0) {
///         ExpressiveNavigationBar(selection: $tab, items: items)
///     }
/// ```
///
/// The bar is 80pt of destinations, and its container paints on past that into the bottom safe area
/// so the home indicator sits on the bar rather than on the page behind it. That is what Compose's
/// `windowInsets` parameter does there; here it is the bar's own doing and needs nothing at the call
/// site.
///
/// This is not a `TabView`. It draws the bar and reports the choice; which view that choice shows is
/// the call site's business, so it composes with `NavigationStack`, a `switch` on an enum, or
/// whatever routing the app already has.
public struct ExpressiveNavigationBar<Content: View>: View {
    @Environment(\.expressiveColors) private var theme

    private let containerColor: Color?
    private let contentColor: Color?
    private let style: ExpressiveNavigationItemStyle
    private let content: Content

    /// - Parameters:
    ///   - alwaysShowLabel: `false` keeps the label for the current destination only. The icon then
    ///     slides down to the middle of the bar as its label leaves.
    ///   - containerColor: `surfaceContainer` unless you say otherwise.
    ///   - contentColor: What a press is tinted with. Left out, the role that is legible on the
    ///     container.
    ///   - content: Three to five ``ExpressiveNavigationItem``s.
    public init(
        alwaysShowLabel: Bool = true,
        containerColor: Color? = nil,
        contentColor: Color? = nil,
        itemColors: ExpressiveNavigationItemColors = ExpressiveNavigationItemColors(),
        @ViewBuilder content: () -> Content
    ) {
        self.containerColor = containerColor
        self.contentColor = contentColor
        self.style = ExpressiveNavigationItemStyle(place: .bar, alwaysShowsLabel: alwaysShowLabel, colors: itemColors)
        self.content = content()
    }

    public var body: some View {
        // `NavigationBarTokens.TallContainerHeight` and `NavigationBarItemHorizontalPadding`.
        ExpressiveNavigationRow(spacing: 8, minHeight: 80, stretchesItems: false) { content }
            .expressiveNavigationTabs()
            .environment(\.expressiveNavigationItemStyle, style)
            // No shadow: `NavigationBarDefaults.Elevation` is level 0.
            .expressiveNavigationSurface(
                containerColor ?? theme.surfaceContainer, contentColor: contentColor, edges: [.horizontal, .bottom]
            )
    }
}

public extension ExpressiveNavigationBar {
    /// - Parameters:
    ///   - selection: The destination currently shown.
    ///   - items: Three to five destinations.
    ///   - alwaysShowLabel: `false` keeps the label for the current destination only, which is
    ///     Compose's `alwaysShowLabel = false`. The icon then slides down to the middle of the bar
    ///     as its label leaves.
    ///   - onReselect: Runs when the current destination is tapped again, which is where an app scrolls
    ///     to the top or goes back to the first screen.
    init<Value: Hashable>(
        selection: Binding<Value>,
        items: [ExpressiveNavigationBarItem<Value>],
        alwaysShowLabel: Bool = true,
        containerColor: Color? = nil,
        contentColor: Color? = nil,
        itemColors: ExpressiveNavigationItemColors = ExpressiveNavigationItemColors(),
        onReselect: ((Value) -> Void)? = nil
    ) where Content == ExpressiveNavigationItems<Value> {
        self.init(
            alwaysShowLabel: alwaysShowLabel, containerColor: containerColor, contentColor: contentColor,
            itemColors: itemColors
        ) {
            ExpressiveNavigationItems(selection: selection, items: items, onReselect: onReselect)
        }
    }
}
