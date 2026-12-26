import SwiftUI

/// A page with the app's destinations beside or under it: in a bar on a phone and in a rail in a wider
/// window. Compose's `NavigationSuiteScaffold`.
///
/// ```swift
/// ExpressiveNavigationSuiteScaffold(selection: $tab, items: tabs) {
///     page(for: tab)
/// }
/// ```
///
/// The page is given what the navigation leaves, and nothing covers it.
///
/// Fill the window with it. What is inside knows the window's size class, so an
/// ``ExpressiveListDetailScaffold`` on the page still goes by the window and not by what a rail has left
/// of it.
public struct ExpressiveNavigationSuiteScaffold<Items: View, Content: View, PrimaryAction: View>: View {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.expressiveContentColor) private var surrounding
    @Environment(\.expressiveMeasuredWindow) private var measured
    @StateObject private var ownState = ExpressiveNavigationSuiteState()

    private let type: (ExpressiveWindowSizeClass) -> ExpressiveNavigationSuiteType
    private let givenState: ExpressiveNavigationSuiteState?
    private let options: ExpressiveNavigationSuiteOptions
    private let containerColor: Color?
    private let contentColor: Color?
    private let items: Items
    private let content: Content
    private let primaryAction: (ExpressiveNavigationSuiteType) -> PrimaryAction

    /// - Parameters:
    ///   - type: What the destinations are in, for a window of this class.
    ///   - state: Pass one to put the navigation away.
    ///   - arrangement: Where the destinations of a rail or a drawer are.
    ///   - primaryActionAlignment: Where the primary action is over a bar.
    ///   - navigationContainerColor: The colour of the bar, the rail or the drawer, which otherwise
    ///     have their own.
    ///   - navigationContentColor: Left out, the role that is legible on that.
    ///   - containerColor: The page's colour. Defaults to `background`.
    ///   - contentColor: Defaults to the colour that goes with the page's.
    ///   - items: ``ExpressiveNavigationSuiteItem``s.
    ///   - content: The page.
    ///   - primaryAction: Usually a floating action button. It is 16pt from the edges of the page over
    ///     a bar, and the header of a rail or a drawer. A rail gives its header no padding, so say how
    ///     far in it is for the type that is passed: 20pt puts a 56pt button in the middle of a closed
    ///     wide rail.
    public init(
        type: @escaping (ExpressiveWindowSizeClass) -> ExpressiveNavigationSuiteType = ExpressiveNavigationSuiteType.standard(for:),
        state: ExpressiveNavigationSuiteState? = nil,
        arrangement: ExpressiveWideNavigationRailArrangement = .top,
        primaryActionAlignment: HorizontalAlignment = .trailing,
        navigationContainerColor: Color? = nil,
        navigationContentColor: Color? = nil,
        containerColor: Color? = nil,
        contentColor: Color? = nil,
        @ViewBuilder items: () -> Items,
        @ViewBuilder content: () -> Content,
        @ViewBuilder primaryAction: @escaping (ExpressiveNavigationSuiteType) -> PrimaryAction = { _ in EmptyView() }
    ) {
        self.type = type
        self.givenState = state
        self.options = ExpressiveNavigationSuiteOptions(
            arrangement: arrangement, actionAlignment: primaryActionAlignment, containerColor: navigationContainerColor,
            contentColor: navigationContentColor
        )
        self.containerColor = containerColor
        self.contentColor = contentColor
        self.items = items()
        self.content = content()
        self.primaryAction = primaryAction
    }

    public var body: some View {
        let page = containerColor ?? colors.background
        GeometryReader { proxy in
            let window = measured ?? ExpressiveWindowSizeClass(proxy)
            let type = type(window)
            ExpressiveNavigationSuite(
                state: givenState ?? ownState, type: type, size: proxy.size, insets: proxy.safeAreaInsets,
                options: options, items: items, content: content, primaryAction: primaryAction(type)
            )
            .environment(\.expressiveMeasuredWindow, window)
        }
        .expressiveContentColor(contentColor ?? colors.contentColor(for: page) ?? surrounding)
        .background(page.ignoresSafeArea())
    }
}

public extension ExpressiveNavigationSuiteScaffold {
    /// - Parameters:
    ///   - selection: The destination currently shown.
    ///   - items: Three destinations or more, and no more than five where there can be a bar.
    ///   - type: What the destinations are in, for a window of this class.
    ///   - state: Pass one to put the navigation away.
    ///   - onReselect: Runs when the current destination is tapped again, which is where an app scrolls
    ///     to the top or goes back to the first screen.
    init<Value: Hashable>(
        selection: Binding<Value>,
        items: [ExpressiveNavigationBarItem<Value>],
        type: @escaping (ExpressiveWindowSizeClass) -> ExpressiveNavigationSuiteType = ExpressiveNavigationSuiteType.standard(for:),
        state: ExpressiveNavigationSuiteState? = nil,
        arrangement: ExpressiveWideNavigationRailArrangement = .top,
        primaryActionAlignment: HorizontalAlignment = .trailing,
        navigationContainerColor: Color? = nil,
        navigationContentColor: Color? = nil,
        containerColor: Color? = nil,
        contentColor: Color? = nil,
        onReselect: ((Value) -> Void)? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder primaryAction: @escaping (ExpressiveNavigationSuiteType) -> PrimaryAction = { _ in EmptyView() }
    ) where Items == ExpressiveNavigationSuiteItems<Value> {
        self.init(
            type: type, state: state, arrangement: arrangement, primaryActionAlignment: primaryActionAlignment,
            navigationContainerColor: navigationContainerColor, navigationContentColor: navigationContentColor,
            containerColor: containerColor, contentColor: contentColor,
            items: { ExpressiveNavigationSuiteItems(selection: selection, items: items, onReselect: onReselect) },
            content: content, primaryAction: primaryAction
        )
    }
}

private struct ExpressiveNavigationSuiteOptions {
    let arrangement: ExpressiveWideNavigationRailArrangement
    let actionAlignment: HorizontalAlignment
    let containerColor: Color?
    let contentColor: Color?
}

// MARK: - Layout

/// How much of the scaffold the page has. Compose's `NavigationSuiteScaffoldLayout`.
struct ExpressiveNavigationSuiteGeometry {
    /// Inside the safe area, as the page is to begin with.
    let size: CGSize
    let insets: EdgeInsets
    let side: ExpressiveNavigationSuiteType.Side?
    /// How high the bar is, or how wide the rail, with the safe area it reaches into.
    let thickness: CGFloat
    /// 1 when the navigation is there and 0 when it is gone.
    let progress: CGFloat

    /// The navigation first gives up the part of it that is in the safe area, and there the page does not
    /// have to be made any smaller.
    var taken: EdgeInsets {
        var taken = EdgeInsets()
        switch side {
        case .bottom: taken.bottom = min(max(thickness * progress - insets.bottom, 0), size.height)
        case .leading: taken.leading = min(max(thickness * progress - insets.leading, 0), size.width)
        case nil: break
        }
        return taken
    }

    /// How far out of its place the navigation is.
    var offset: CGFloat { thickness * (1 - progress) }
}

/// The page, and the navigation over the edge of the scaffold that the page leaves free.
private struct ExpressiveNavigationSuite<Items: View, Content: View, PrimaryAction: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection
    @ObservedObject var state: ExpressiveNavigationSuiteState
    /// What the navigation measures inside the safe area, and which one that was.
    @State private var measured: (type: ExpressiveNavigationSuiteType, size: CGSize)?
    /// The safe area at the bottom of the window without the keyboard, which `insets` counts in.
    @State private var bottomInset: CGFloat?

    let type: ExpressiveNavigationSuiteType
    let size: CGSize
    let insets: EdgeInsets
    let options: ExpressiveNavigationSuiteOptions
    let items: Items
    let content: Content
    let primaryAction: PrimaryAction

    var body: some View {
        let _ = state.isAnimated = !reduceMotion
        let isShown = state.targetValue == .visible
        ExpressiveAnimatedNumber(value: isShown ? 1 : 0, animation: ExpressiveNavigationSuiteState.spring.animation) { progress in
            ZStack(alignment: .topLeading) {
                page(progress)
                // A bar does not come up with the keyboard, which goes over it.
                GeometryReader { proxy in
                    navigation(progress, isShown: isShown, in: proxy)
                        .preference(key: ExpressiveSuiteInsetKey.self, value: proxy.safeAreaInsets.bottom)
                }
                .ignoresSafeArea(.keyboard)
                .onPreferenceChange(ExpressiveSuiteInsetKey.self) { bottomInset = $0 }
            }
        }
    }

    private func page(_ progress: CGFloat) -> some View {
        // With the keyboard up the page ends where that begins, and the bar is behind it.
        var window = insets
        window.bottom = min(bottomInset ?? insets.bottom, insets.bottom)
        let taken = ExpressiveNavigationSuiteGeometry(
            size: size, insets: insets, side: type.side, thickness: thickness(in: window), progress: progress
        ).taken
        return content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .frame(width: size.width - taken.leading, height: size.height - taken.bottom)
            .frame(width: size.width, height: size.height, alignment: .topTrailing)
            .expressiveFocusSection()
    }

    /// Without the safe area. The usual one until this one has been measured, so that the page is not
    /// laid out in the whole window first, or beside a rail as wide as the bar that was there before it.
    private var ownThickness: CGFloat {
        guard let measured, measured.type == type else { return type.usualThickness }
        return type.side == .bottom ? measured.size.height : measured.size.width
    }

    private func thickness(in insets: EdgeInsets) -> CGFloat {
        switch type.side {
        case .bottom: return ownThickness + insets.bottom
        case .leading: return ownThickness + insets.leading
        case nil: return 0
        }
    }

    @ViewBuilder
    private func navigation(_ progress: CGFloat, isShown: Bool, in proxy: GeometryProxy) -> some View {
        let insets = proxy.safeAreaInsets
        let offset = ExpressiveNavigationSuiteGeometry(
            size: proxy.size, insets: insets, side: type.side, thickness: thickness(in: insets), progress: progress
        ).offset
        let isBar = type.side == .bottom
        ZStack(alignment: isBar ? .bottom : .topLeading) {
            suite(in: proxy)
                .background(GeometryReader { Color.clear.preference(key: ExpressiveSuiteSizeKey.self, value: $0.size) })
                // A new type is measured even if it is just as large.
                .id(type)
                .onPreferenceChange(ExpressiveSuiteSizeKey.self) { measured = $0.map { (type, $0) } }
                .offset(x: isBar ? 0 : -offset * (layoutDirection == .leftToRight ? 1 : -1), y: isBar ? offset : 0)
                .allowsHitTesting(isShown)
                .expressiveFocusSection()
                .expressiveAccessibilityHidden(!isShown)
                // Nothing in it can be reached with the keyboard once it is out of sight.
                .disabled(!isShown && progress <= 0)
            if isBar {
                primaryAction
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: Alignment(horizontal: options.actionAlignment, vertical: .center))
                    .offset(y: offset - ownThickness)
            }
        }
        .frame(width: proxy.size.width, height: proxy.size.height, alignment: isBar ? .bottom : .topLeading)
    }

    // MARK: The navigation

    @ViewBuilder
    private func suite(in proxy: GeometryProxy) -> some View {
        Group {
            switch type {
            case .shortBarCompact, .shortBarMedium:
                // `ShortNavigationBar` asks for its icons beside the labels and its items in the middle together.
                let isWide = type == .shortBarMedium
                ExpressiveShortNavigationBar(
                    arrangement: isWide ? .centered : .equalWeight, iconPosition: isWide ? .leading : .top,
                    containerColor: options.containerColor, contentColor: options.contentColor
                ) { items }
            case .bar:
                ExpressiveSuiteTallBar(options: options, items: items)
            case .wideRailCollapsed, .wideRailExpanded:
                ExpressiveSuiteWideRail(isExpanded: type == .wideRailExpanded, options: options, header: primaryAction, items: items)
            case .rail:
                ExpressiveNavigationRail(containerColor: options.containerColor, contentColor: options.contentColor) {
                    primaryAction
                } content: {
                    arranged
                }
            case .drawer:
                drawer(in: proxy)
            case .none:
                EmptyView()
            }
        }
        .environment(\.expressiveNavigationSuiteType, type)
    }

    /// The items of a rail or a drawer that has no arrangement of its own.
    @ViewBuilder
    private var arranged: some View {
        if options.arrangement != .top { Spacer(minLength: 0) }
        items
        if options.arrangement == .center { Spacer(minLength: 0) }
    }

    private func drawer(in proxy: GeometryProxy) -> some View {
        let insets = proxy.safeAreaInsets
        return ExpressiveDrawerSheet(containerColor: options.containerColor, contentColor: options.contentColor) {
            primaryAction
            // `NavigationDrawerItemDefaults.ItemPadding`.
            arranged.padding(.horizontal, 12)
        }
        .environment(
            \.expressivePanelInsets,
            EdgeInsets(top: insets.top, leading: insets.leading, bottom: insets.bottom, trailing: 0)
        )
        .frame(height: proxy.size.height + insets.top + insets.bottom)
        .padding(EdgeInsets(top: -insets.top, leading: -insets.leading, bottom: -insets.bottom, trailing: 0))
        .expressiveNamedContainer(ExpressiveDrawerLabels().drawer)
    }
}

/// The bar that goes by the name of `NavigationBar` in a navigation suite: a short one that is higher.
private struct ExpressiveSuiteTallBar<Items: View>: View {
    @Environment(\.expressiveColors) private var colors
    let options: ExpressiveNavigationSuiteOptions
    let items: Items

    var body: some View {
        ExpressiveNavigationRow(minHeight: 80, stretchesItems: true) { items.padding(.top, 8) }
            .expressiveNavigationTabs()
            .environment(\.expressiveNavigationItemStyle, ExpressiveNavigationItemStyle(place: .shortBar(.top)))
            .expressiveNavigationSurface(
                options.containerColor ?? colors.surfaceContainer, contentColor: options.contentColor,
                edges: [.horizontal, .bottom]
            )
    }
}

private struct ExpressiveSuiteWideRail<Header: View, Items: View>: View {
    @StateObject private var state: ExpressiveWideNavigationRailState
    let options: ExpressiveNavigationSuiteOptions
    let header: Header
    let items: Items

    init(isExpanded: Bool, options: ExpressiveNavigationSuiteOptions, header: Header, items: Items) {
        _state = StateObject(wrappedValue: ExpressiveWideNavigationRailState(initialValue: isExpanded ? .expanded : .collapsed))
        self.options = options
        self.header = header
        self.items = items
    }

    var body: some View {
        ExpressiveWideNavigationRail(
            state: state,
            colors: ExpressiveWideNavigationRailColors(container: options.containerColor, content: options.contentColor),
            arrangement: options.arrangement, header: { header }, content: { items }
        )
    }
}

private struct ExpressiveSuiteInsetKey: PreferenceKey {
    static let defaultValue: CGFloat? = nil
    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) { value = value ?? nextValue() }
}

private struct ExpressiveSuiteSizeKey: PreferenceKey {
    static let defaultValue: CGSize? = nil
    static func reduce(value: inout CGSize?, nextValue: () -> CGSize?) { value = value ?? nextValue() }
}
