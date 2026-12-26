import SwiftUI

// Ported from the top app bars in AppBar.kt of `androidx.compose.material3`.

/// The top app bars of Material 3. They differ in height, in the title's text, and in whether the title
/// has a row of its own that collapses.
public enum ExpressiveTopAppBarSize: Sendable, Hashable, CaseIterable {
    /// One row, 64 high. Compose's `TopAppBar`, and with a title in the middle its
    /// `CenterAlignedTopAppBar`.
    case small
    /// 112 high, with the title at 24 in a row below the icons. `MediumTopAppBar`.
    case medium
    /// 152 high, with the title at 28. `LargeTopAppBar`.
    case large
    /// The title at 28, and 136 high with a subtitle. `MediumFlexibleTopAppBar`, which the Expressive
    /// update puts in the place of the medium one.
    case mediumFlexible
    /// The title at 36, 120 high or 152 with a subtitle. `LargeFlexibleTopAppBar`, in the place of the
    /// large one.
    case largeFlexible
    /// As the medium flexible one, with the title right at the bottom: for a title of your own in a
    /// height of your own. `TwoRowsTopAppBar`.
    case twoRows

    var hasTwoRows: Bool { self != .small }

    /// `TopAppBarDefaults`' expanded heights.
    func expandedHeight(hasSubtitle: Bool) -> CGFloat {
        switch self {
        case .small: return ExpressiveTopAppBarMetrics.smallHeight
        case .medium: return 112
        case .large: return 152
        case .mediumFlexible, .twoRows: return hasSubtitle ? 136 : 112
        case .largeFlexible: return hasSubtitle ? 152 : 120
        }
    }

    /// The title's role while the bar is whole: the `TitleFont` tokens.
    var titleStyle: KeyPath<ExpressiveTypography, ExpressiveTextStyle> {
        switch self {
        case .small: return \.titleLarge
        case .medium: return \.headlineSmall
        case .large, .mediumFlexible, .twoRows: return \.headlineMedium
        case .largeFlexible: return \.displaySmall
        }
    }

    /// The `SubtitleFont` tokens. The medium and the large bar have no subtitle in Compose, and take the
    /// flexible ones'.
    var subtitleStyle: KeyPath<ExpressiveTypography, ExpressiveTextStyle> {
        switch self {
        case .small: return \.labelMedium
        case .medium, .mediumFlexible, .twoRows: return \.labelLarge
        case .large, .largeFlexible: return \.titleMedium
        }
    }

    /// `MediumTitleBottomPadding` and `LargeTitleBottomPadding`, from the last baseline.
    var titleBottomPadding: CGFloat {
        switch self {
        case .small, .twoRows: return 0
        case .medium, .mediumFlexible: return 24
        case .large, .largeFlexible: return 28
        }
    }
}

/// What a top app bar is painted with. Compose's `TopAppBarColors`. A colour left out is the theme's.
public struct ExpressiveTopAppBarColors: Equatable, Sendable {
    /// `surface`.
    public var container: Color?
    /// The container with content under it: `surfaceContainer`.
    public var scrolledContainer: Color?
    /// `onSurface`.
    public var navigationIcon: Color?
    /// `onSurface`.
    public var title: Color?
    /// `onSurfaceVariant`.
    public var actions: Color?
    /// `onSurfaceVariant`.
    public var subtitle: Color?

    public init(
        container: Color? = nil, scrolledContainer: Color? = nil, navigationIcon: Color? = nil,
        title: Color? = nil, actions: Color? = nil, subtitle: Color? = nil
    ) {
        self.container = container
        self.scrolledContainer = scrolledContainer
        self.navigationIcon = navigationIcon
        self.title = title
        self.actions = actions
        self.subtitle = subtitle
    }
}

/// Material 3's top app bar: the title of a screen, a way back, and what can be done with it.
///
/// ```swift
/// ExpressiveTopAppBar("Inbox", scrollBehavior: .pinned(appBar)) {
///     Button("Back", systemImage: "arrow.backward") { dismiss() }
/// } actions: {
///     Button("Search", systemImage: "magnifyingglass") { search() }
///     Button("More", systemImage: "ellipsis") { showMenu() }
/// }
/// ```
///
/// Its buttons are standard icon buttons that stay round, unless they have a style of their own. The icon
/// is what is drawn, and the title is for VoiceOver.
///
/// Put it in an ``ExpressiveScaffold``, or in a `safeAreaInset(edge: .top)` of the content. The bar paints
/// on over the safe area above it and to its sides, so the status bar lies on it.
///
/// With a scroll behaviour a bar changes colour once there is content under it, and can collapse. See
/// ``ExpressiveTopAppBarScrollBehavior``. It always takes up as much room as it does when it is whole. It
/// only looks shorter, and lets touches through where it no longer is, so the content below does not
/// jump.
public struct ExpressiveTopAppBar<Title: View, Subtitle: View, NavigationIcon: View, Actions: View>: View {
    @Environment(\.expressiveColors) private var theme
    @Environment(\.expressiveMotion) private var motion
    @ObservedObject private var state: ExpressiveTopAppBarState
    @State private var rules = ExpressiveTopAppBarRules()

    private let size: ExpressiveTopAppBarSize
    private let titleAlignment: HorizontalAlignment
    private let collapsedHeight: CGFloat
    private let expandedHeight: CGFloat
    private let contentPadding: EdgeInsets
    private let colors: ExpressiveTopAppBarColors
    private let behavior: ExpressiveTopAppBarScrollBehavior?
    private let title: (_ isExpanded: Bool) -> Title
    private let subtitle: ((_ isExpanded: Bool) -> Subtitle)?
    private let navigationIcon: NavigationIcon
    private let actions: Actions

    private init(
        size: ExpressiveTopAppBarSize, titleAlignment: HorizontalAlignment, collapsedHeight: CGFloat?,
        expandedHeight: CGFloat?, contentPadding: EdgeInsets, colors: ExpressiveTopAppBarColors,
        behavior: ExpressiveTopAppBarScrollBehavior?, titles: @escaping (Bool) -> Title,
        subtitles: ((Bool) -> Subtitle)?, navigationIcon: NavigationIcon, actions: Actions
    ) {
        func usable(_ height: CGFloat?) -> CGFloat? { height.flatMap { $0.isFinite && $0 >= 0 ? $0 : nil } }
        self.size = size
        self.titleAlignment = titleAlignment
        let collapsed = usable(collapsedHeight) ?? ExpressiveTopAppBarMetrics.smallHeight
        self.collapsedHeight = collapsed
        self.expandedHeight = max(
            usable(expandedHeight) ?? size.expandedHeight(hasSubtitle: subtitles != nil),
            size.hasTwoRows ? collapsed : 0
        )
        self.contentPadding = contentPadding
        self.colors = colors
        self.behavior = behavior
        title = titles
        subtitle = subtitles
        self.navigationIcon = navigationIcon
        self.actions = actions
        state = behavior?.state ?? .still
    }

    /// - Parameters:
    ///   - size: Which of the bars it is.
    ///   - titleAlignment: `.center` puts the title in the middle of the bar, and not of what the icons
    ///     leave, unless one of them is in the way.
    ///   - collapsedHeight: What a bar of two rows collapses to. Nil is 64.
    ///   - expandedHeight: How high the bar is when it is whole. Nil is the size's own. Larger text makes
    ///     it taller than either.
    ///   - contentPadding: Around the row of a small bar.
    ///   - colors: Replaces some or all of the colours.
    ///   - scrollBehavior: What it does as the content scrolls. The scroll view needs its state too, in
    ///     `expressiveScrollBehavior`.
    ///   - title: Set in the size's own text. A bar of two rows draws it in both.
    ///   - subtitle: The line under the title.
    ///   - navigationIcon: The button before the title.
    ///   - actions: The buttons at the end, laid out in a row.
    public init(
        size: ExpressiveTopAppBarSize = .small,
        titleAlignment: HorizontalAlignment = .leading,
        collapsedHeight: CGFloat? = nil,
        expandedHeight: CGFloat? = nil,
        contentPadding: EdgeInsets = EdgeInsets(),
        colors: ExpressiveTopAppBarColors = ExpressiveTopAppBarColors(),
        scrollBehavior: ExpressiveTopAppBarScrollBehavior? = nil,
        @ViewBuilder title: @escaping () -> Title,
        @ViewBuilder subtitle: @escaping () -> Subtitle,
        @ViewBuilder navigationIcon: () -> NavigationIcon = { EmptyView() },
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) {
        self.init(
            size: size, titleAlignment: titleAlignment, collapsedHeight: collapsedHeight,
            expandedHeight: expandedHeight, contentPadding: contentPadding, colors: colors, behavior: scrollBehavior,
            titles: { _ in title() }, subtitles: { _ in subtitle() },
            navigationIcon: navigationIcon(), actions: actions()
        )
    }

    /// The same without a subtitle.
    public init(
        size: ExpressiveTopAppBarSize = .small,
        titleAlignment: HorizontalAlignment = .leading,
        collapsedHeight: CGFloat? = nil,
        expandedHeight: CGFloat? = nil,
        contentPadding: EdgeInsets = EdgeInsets(),
        colors: ExpressiveTopAppBarColors = ExpressiveTopAppBarColors(),
        scrollBehavior: ExpressiveTopAppBarScrollBehavior? = nil,
        @ViewBuilder title: @escaping () -> Title,
        @ViewBuilder navigationIcon: () -> NavigationIcon = { EmptyView() },
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) where Subtitle == EmptyView {
        self.init(
            size: size, titleAlignment: titleAlignment, collapsedHeight: collapsedHeight,
            expandedHeight: expandedHeight, contentPadding: contentPadding, colors: colors, behavior: scrollBehavior,
            titles: { _ in title() }, subtitles: nil, navigationIcon: navigationIcon(), actions: actions()
        )
    }

    /// A bar of two rows with a title for each: `title` is asked for the one of the whole bar with `true`,
    /// and for the one of the collapsed bar with `false`. Compose's `TwoRowsTopAppBar`.
    public init(
        size: ExpressiveTopAppBarSize = .twoRows,
        titleAlignment: HorizontalAlignment = .leading,
        collapsedHeight: CGFloat? = nil,
        expandedHeight: CGFloat? = nil,
        colors: ExpressiveTopAppBarColors = ExpressiveTopAppBarColors(),
        scrollBehavior: ExpressiveTopAppBarScrollBehavior? = nil,
        @ViewBuilder title: @escaping (_ isExpanded: Bool) -> Title,
        @ViewBuilder subtitle: @escaping (_ isExpanded: Bool) -> Subtitle,
        @ViewBuilder navigationIcon: () -> NavigationIcon = { EmptyView() },
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) {
        self.init(
            size: size, titleAlignment: titleAlignment, collapsedHeight: collapsedHeight,
            expandedHeight: expandedHeight, contentPadding: EdgeInsets(), colors: colors, behavior: scrollBehavior,
            titles: title, subtitles: subtitle, navigationIcon: navigationIcon(), actions: actions()
        )
    }

    /// The same without a subtitle.
    public init(
        size: ExpressiveTopAppBarSize = .twoRows,
        titleAlignment: HorizontalAlignment = .leading,
        collapsedHeight: CGFloat? = nil,
        expandedHeight: CGFloat? = nil,
        colors: ExpressiveTopAppBarColors = ExpressiveTopAppBarColors(),
        scrollBehavior: ExpressiveTopAppBarScrollBehavior? = nil,
        @ViewBuilder title: @escaping (_ isExpanded: Bool) -> Title,
        @ViewBuilder navigationIcon: () -> NavigationIcon = { EmptyView() },
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) where Subtitle == EmptyView {
        self.init(
            size: size, titleAlignment: titleAlignment, collapsedHeight: collapsedHeight,
            expandedHeight: expandedHeight, contentPadding: EdgeInsets(), colors: colors, behavior: scrollBehavior,
            titles: title, subtitles: nil, navigationIcon: navigationIcon(), actions: actions()
        )
    }

    /// A bar with a text for a title.
    public init(
        _ title: LocalizedStringKey,
        subtitle: LocalizedStringKey? = nil,
        size: ExpressiveTopAppBarSize = .small,
        titleAlignment: HorizontalAlignment = .leading,
        collapsedHeight: CGFloat? = nil,
        expandedHeight: CGFloat? = nil,
        contentPadding: EdgeInsets = EdgeInsets(),
        colors: ExpressiveTopAppBarColors = ExpressiveTopAppBarColors(),
        scrollBehavior: ExpressiveTopAppBarScrollBehavior? = nil,
        @ViewBuilder navigationIcon: () -> NavigationIcon,
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) where Title == Text, Subtitle == Text {
        self.init(
            size: size, titleAlignment: titleAlignment, collapsedHeight: collapsedHeight,
            expandedHeight: expandedHeight, contentPadding: contentPadding, colors: colors, behavior: scrollBehavior,
            titles: { _ in Text(title) }, subtitles: subtitle.map { subtitle in { _ in Text(subtitle) } },
            navigationIcon: navigationIcon(), actions: actions()
        )
    }

    /// The same without a navigation icon.
    // Next to the one above, so that a closure with no label is the navigation icon. With a default there,
    // Swift 5 gives it to `actions`.
    @_disfavoredOverload
    public init(
        _ title: LocalizedStringKey,
        subtitle: LocalizedStringKey? = nil,
        size: ExpressiveTopAppBarSize = .small,
        titleAlignment: HorizontalAlignment = .leading,
        collapsedHeight: CGFloat? = nil,
        expandedHeight: CGFloat? = nil,
        contentPadding: EdgeInsets = EdgeInsets(),
        colors: ExpressiveTopAppBarColors = ExpressiveTopAppBarColors(),
        scrollBehavior: ExpressiveTopAppBarScrollBehavior? = nil,
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) where Title == Text, Subtitle == Text, NavigationIcon == EmptyView {
        self.init(
            size: size, titleAlignment: titleAlignment, collapsedHeight: collapsedHeight,
            expandedHeight: expandedHeight, contentPadding: contentPadding, colors: colors, behavior: scrollBehavior,
            titles: { _ in Text(title) }, subtitles: subtitle.map { subtitle in { _ in Text(subtitle) } },
            navigationIcon: EmptyView(), actions: actions()
        )
    }

    // MARK: Drawing it

    public var body: some View {
        // The state follows the content before anybody draws the bar again, so it has to know by what
        // rules. This publishes nothing.
        let _ = adopt()
        let collapsed = size.hasTwoRows ? state.collapsedFraction : 0

        VStack(spacing: 0) {
            if size.hasTwoRows {
                // From half way on the bar is the small one to VoiceOver as well.
                row(
                    isExpanded: false, height: collapsedHeight, arrangement: .center,
                    titleOpacity: collapsedTitleEasing(collapsed), isTitleHidden: collapsed < 0.5
                )
                row(
                    isExpanded: true, height: expandedHeight - collapsedHeight,
                    arrangement: .bottom(size.titleBottomPadding),
                    titleOpacity: 1 - collapsed, isTitleHidden: collapsed >= 0.5
                )
            } else {
                row(
                    isExpanded: true, height: expandedHeight, arrangement: .center,
                    titleOpacity: 1, isTitleHidden: false
                )
            }
        }
        .frame(maxWidth: .infinity)
        .background { container(collapsed: collapsed) }
        .expressiveDrag(.vertical, ExpressiveDragTarget(
            isEnabled: { behavior.map { $0.kind != .pinned } ?? false },
            catchesTouches: { false },
            hold: state.dragBegan,
            move: state.drag,
            release: state.settle,
            hasRoom: { (false, false) }
        ))
        .accessibilityElement(children: .contain)
        // Where one bar takes the place of another, the one on its way out is still drawn.
        .onAppear { if behavior != nil { state.rules = rules } }
        // The rest of the room it had stays, and stays empty.
        .padding(.bottom, -state.measuredOffset)
    }

    private func adopt() {
        guard let behavior else { return }
        rules.behavior = behavior
        rules.snap = motion.defaultEffectsSpring
        if state.rules == nil { state.rules = rules }
    }

    /// `TopTitleAlphaEasing`: the small title stays out of sight until the large one has nearly gone.
    private let collapsedTitleEasing = ExpressiveEasing(0.8, 0, 0.8, 0.15)

    private func row(
        isExpanded: Bool, height: CGFloat, arrangement: ExpressiveTopAppBarGeometry.Arrangement,
        titleOpacity: CGFloat, isTitleHidden: Bool
    ) -> some View {
        let isLarge = isExpanded && size.hasTwoRows
        // The second row is only the title. The icons are in the first.
        let hasIcons = !isLarge
        return ExpressiveTopAppBarRow(
            height: height, heightOffset: isExpanded ? state.measuredOffset : 0,
            padding: size.hasTwoRows ? EdgeInsets() : contentPadding, alignment: titleAlignment, arrangement: arrangement
        ) {
            HStack(spacing: 0) {
                if hasIcons {
                    navigationIcon.expressiveContentColor(colors.navigationIcon ?? theme.onSurface)
                }
            }
            .buttonStyle(ExpressiveIconButtonStyle.inBar)
            .padding(.leading, ExpressiveTopAppBarMetrics.horizontalPadding)

            VStack(alignment: titleAlignment, spacing: 0) {
                title(isExpanded)
                    .expressiveSlotTextStyle(isLarge ? size.titleStyle : \.titleLarge)
                    .expressiveContentColor(colors.title ?? theme.onSurface)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle {
                    subtitle(isExpanded)
                        .expressiveSlotTextStyle(isLarge ? size.subtitleStyle : \.labelMedium)
                        .expressiveContentColor(colors.subtitle ?? theme.onSurfaceVariant)
                }
            }
            .multilineTextAlignment(
                titleAlignment == .center ? .center : titleAlignment == .trailing ? .trailing : .leading
            )
            .padding(.horizontal, ExpressiveTopAppBarMetrics.horizontalPadding)
            .opacity(titleOpacity)
            .expressiveAccessibilityHidden(isTitleHidden)

            HStack(spacing: 0) {
                if hasIcons {
                    actions.expressiveContentColor(colors.actions ?? theme.onSurfaceVariant)
                }
            }
            .buttonStyle(ExpressiveIconButtonStyle.inBar)
            .padding(.trailing, ExpressiveTopAppBarMetrics.horizontalPadding)

            if isExpanded, let state = behavior?.state { Ruler(state: state) }
        }
        // Below the safe area, so that the title does not show behind the clock on its way out.
        .clipped()
        // Clipping alone would leave the icons to be pressed where they no longer show.
        .contentShape(Rectangle())
    }

    /// A bar of two rows changes colour as it collapses, and a small one when content comes under it.
    private func container(collapsed: CGFloat) -> some View {
        let isOverlapping = state.overlappedFraction > 0.01
        let progress = size.hasTwoRows
            ? ExpressiveEasing.legacyAccelerate(collapsed)
            : isOverlapping ? 1 : 0
        return ExpressiveColorBlend(
            from: colors.container ?? theme.surface,
            to: colors.scrolledContainer ?? theme.surfaceContainer,
            progress: progress
        )
        .animation(size.hasTwoRows ? nil : motion.defaultEffects, value: isOverlapping)
        .ignoresSafeArea(edges: [.top, .horizontal])
        // The page behind the bar gets none of the touches that land on it.
        .contentShape(Rectangle())
        .onTapGesture {}
        .accessibilityHidden(true)
    }
}

extension ExpressiveIconButtonStyle {
    /// Compose's `IconButton`, as the bars have it: without the `shapes` that make one change its corners
    /// when it is pressed.
    static let inBar = ExpressiveIconButtonStyle(
        shape: .custom(ExpressiveCornerShape(.full), pressed: ExpressiveCornerShape(.full))
    )
}

/// Tells the state how much of itself the row can lose: `adjustHeightOffsetLimit`. The row gives it the
/// height that it has when it is whole.
private struct Ruler: View {
    let state: ExpressiveTopAppBarState

    var body: some View {
        GeometryReader { proxy in
            Color.clear
                .onAppear { state.measure(proxy.size.height) }
                .onChange(of: proxy.size.height) { state.measure($0) }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// `lerp` between two colours, for any two: a stack with one of them faded would show what is behind a
/// translucent one.
struct ExpressiveColorBlend: View, Animatable {
    let from: Color
    let to: Color
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let progress = min(max(progress, 0), 1)
        if progress == 0 || from == to {
            from
        } else if progress == 1 {
            to
        } else {
            ZStack {
                from.opacity(1 - progress)
                to.opacity(progress).blendMode(.plusLighter)
            }
            .compositingGroup()
        }
    }
}
