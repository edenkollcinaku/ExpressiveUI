import SwiftUI

/// A search bar as the app bar of a page. Compose's `AppBarWithSearch`.
///
/// ```swift
/// ScrollView { … }
///     .expressiveSearchAppBar {
///         ExpressiveSearchAppBar {
///             ExpressiveSearchBar(text: $query, isExpanded: $isSearching, presentation: .fullScreenContained) { … }
///         } navigationIcon: {
///             Button { openMenu() } label: { Label("Menu", systemImage: "line.3.horizontal") }
///         } actions: {
///             Button { openAccount() } label: { Label("Account", systemImage: "person.crop.circle") }
///         }
///     }
/// ```
///
/// The search bar is as wide as it needs, from 360 to 720, in the middle of the room the icons leave.
/// On a phone that is all of it. A button in either slot is an icon button.
///
/// ``SwiftUI/View/expressiveSearchAppBar(scrollsAway:bar:)`` puts it over a page that scrolls, takes
/// it out of the way with the content and changes its colours once the content is under it. The bar can
/// also be used without, and then it stays as it is.
public struct ExpressiveSearchAppBar<SearchBar: View, NavigationIcon: View, Actions: View>: View {
    @Environment(\.expressiveColors) private var scheme
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.expressiveSearchAppBarIsOverlapping) private var isOverlapping

    private let colors: ExpressiveSearchAppBarColors
    private let elevation: ExpressiveElevation
    private let contentPadding: EdgeInsets
    private let searchBar: SearchBar
    private let navigationIcon: NavigationIcon
    private let actions: Actions

    /// - Parameters:
    ///   - elevation: How far the app bar stands off the page. Material has it flat.
    ///   - contentPadding: `AppBarContentPadding`, around everything in the bar.
    ///   - searchBar: An ``ExpressiveSearchBar``.
    ///   - navigationIcon: In front of the search bar.
    ///   - actions: After it, from the leading edge, with nothing between.
    public init(
        colors: ExpressiveSearchAppBarColors = ExpressiveSearchAppBarColors(),
        elevation: ExpressiveElevation = .level0,
        contentPadding: EdgeInsets = EdgeInsets(),
        @ViewBuilder searchBar: () -> SearchBar,
        @ViewBuilder navigationIcon: () -> NavigationIcon = { EmptyView() },
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) {
        self.colors = colors
        self.elevation = elevation
        self.contentPadding = contentPadding
        self.searchBar = searchBar()
        self.navigationIcon = navigationIcon()
        self.actions = actions()
    }

    public var body: some View {
        // `AppBarTokens.ContainerColor` and `OnScrollContainerColor`.
        let container = isOverlapping
            ? colors.scrolledContainer ?? scheme.surfaceContainer
            : colors.container ?? scheme.surface

        HStack(spacing: 0) {
            if !expressiveIsEmpty(navigationIcon) {
                navigationIcon
                    .expressiveContentColor(colors.navigationIcon ?? scheme.onSurface)
                    .padding(.leading, ExpressiveSearchMetrics.appBarPadding)
            }
            searchBar
                .environment(\.expressiveSearchAppBar, context)
                .padding(.horizontal, ExpressiveSearchMetrics.appBarBarPadding)
                .padding(.vertical, ExpressiveSearchMetrics.appBarPadding)
                .frame(maxWidth: .infinity)
            if !expressiveIsEmpty(actions) {
                HStack(spacing: 0) { actions }
                    .expressiveContentColor(colors.actions ?? scheme.onSurfaceVariant)
                    .padding(.trailing, ExpressiveSearchMetrics.appBarPadding)
            }
        }
        .buttonStyle(.expressiveSearchIcon())
        .padding(contentPadding)
        .background {
            Rectangle()
                .fill(container)
                .expressiveElevation(elevation)
                .animation(motion.defaultEffects, value: container)
        }
        .accessibilityElement(children: .contain)
    }

    private var context: ExpressiveSearchAppBarContext {
        ExpressiveSearchAppBarContext(
            barContainer: isOverlapping ? colors.scrolledSearchBarContainer ?? scheme.surfaceContainerHighest : nil
        )
    }
}

private struct ExpressiveSearchAppBarIsOverlappingKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Whether the page is under the app bar.
    var expressiveSearchAppBarIsOverlapping: Bool {
        get { self[ExpressiveSearchAppBarIsOverlappingKey.self] }
        set { self[ExpressiveSearchAppBarIsOverlappingKey.self] = newValue }
    }
}

public extension View {
    /// Puts `bar` over the top of this page, which is a `ScrollView`, a `List` or a view with one in
    /// it. Compose's `enterAlwaysSearchBarScrollBehavior`.
    ///
    /// The bar goes off the top with the content, and comes back as soon as the content is scrolled
    /// down again, from anywhere. Let go of half way it goes to the nearer end. It can be dragged by
    /// itself as well.
    ///
    /// - Parameters:
    ///   - scrollsAway: Compose's `canScroll`. False for a bar that stays where it is, and stays the
    ///     colour it is.
    ///   - bar: An ``ExpressiveSearchAppBar``.
    func expressiveSearchAppBar<Bar: View>(
        scrollsAway: Bool = true, @ViewBuilder bar: () -> Bar
    ) -> some View {
        modifier(ExpressiveSearchAppBarModifier(scrollsAway: scrollsAway, bar: bar()))
    }
}
