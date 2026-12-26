import SwiftUI

/// Material 3's floating toolbar: a pill of actions over the content they act on. Compose's
/// `HorizontalFloatingToolbar` and `VerticalFloatingToolbar`.
///
/// ```swift
/// editor
///     .expressiveFloatingToolbar(alignment: .bottom) {
///         ExpressiveFloatingToolbar(items: [
///             .init(systemImage: "bold", label: "Bold", isOn: $isBold),
///             .init(systemImage: "italic", label: "Italic", isOn: $isItalic),
///             .init(systemImage: "link", label: "Link") { insertLink() }
///         ])
///     }
/// ```
///
/// Where ``ExpressiveDockedToolbar`` belongs to the screen, this one belongs to its content, and can
/// get out of the way of it. `expanded` is how:
///
/// - `leading` and `trailing` come and go with it, on either side of `content`, which always shows.
/// - With a `fab`, the whole toolbar does, and the FAB grows to be the one action on the screen.
///
/// A toolbar with neither ignores it.
///
/// With `axis: .vertical` the actions stand one below the other. What is called leading and trailing
/// here is then above and below.
///
/// While VoiceOver runs a toolbar is always expanded, unless its user collapses it with the action it
/// offers for that.
public struct ExpressiveFloatingToolbar<Leading: View, Content: View, Trailing: View>: View {
    @Environment(\.expressiveColors) private var theme
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.layoutDirection) private var direction
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn
    /// What the user of VoiceOver has asked for. It counts for more than anything else.
    @State private var isHeldCollapsed = false
    /// Whether there are more actions beside the FAB than there is room for.
    @State private var scrolls = false
    @State private var turn = ExpressiveToolbarTurn()

    private var look: Look
    private let expanded: Bool
    private let fab: (button: ExpressiveToolbarFAB, position: ExpressiveToolbarFABPosition)?
    private let leading: Leading
    private let content: Content
    private let trailing: Trailing

    /// What every toolbar has, whatever is in it.
    fileprivate struct Look {
        var axis: Axis
        var variant: ExpressiveToolbarVariant
        var colors = ExpressiveToolbarColors()
        var contentPadding: EdgeInsets?
        var shape: (any Shape)?
        var expandedElevation: ExpressiveElevation?
        var collapsedElevation: ExpressiveElevation?
        var animation: Animation?
        var expandLabel: LocalizedStringKey = "Expand toolbar"
        var collapseLabel: LocalizedStringKey = "Collapse toolbar"
    }

    fileprivate init(
        look: Look,
        expanded: Bool,
        fab: (ExpressiveToolbarFAB, ExpressiveToolbarFABPosition)?,
        leading: Leading,
        content: Content,
        trailing: Trailing
    ) {
        self.look = look
        self.expanded = expanded
        self.fab = fab
        self.leading = leading
        self.content = content
        self.trailing = trailing
    }

    /// - Parameters:
    ///   - axis: Which way the actions run.
    ///   - expanded: Whether the sides show.
    ///   - variant: Which set of colours it is painted with.
    ///   - colors: Replaces some or all of them.
    ///   - contentPadding: Nil is 8 on every side.
    ///   - shape: Nil is fully round ends.
    ///   - expandedElevation: Nil is no shadow, as on Android.
    ///   - collapsedElevation: Nil is no shadow either.
    ///   - leading: Actions before `content` while expanded.
    ///   - content: The actions that are always there.
    ///   - trailing: Actions after `content` while expanded.
    public init(
        axis: Axis = .horizontal,
        expanded: Bool = true,
        variant: ExpressiveToolbarVariant = .standard,
        colors: ExpressiveToolbarColors = ExpressiveToolbarColors(),
        contentPadding: EdgeInsets? = nil,
        shape: (any Shape)? = nil,
        expandedElevation: ExpressiveElevation? = nil,
        collapsedElevation: ExpressiveElevation? = nil,
        @ViewBuilder leading: () -> Leading,
        @ViewBuilder content: () -> Content,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.init(
            look: Look(
                axis: axis, variant: variant, colors: colors, contentPadding: contentPadding, shape: shape,
                expandedElevation: expandedElevation, collapsedElevation: collapsedElevation
            ),
            expanded: expanded, fab: nil, leading: leading(), content: content(), trailing: trailing()
        )
    }

    /// Names the action that expands or collapses the toolbar for a user of VoiceOver. By default they
    /// are "Expand toolbar" and "Collapse toolbar".
    public func expansionLabels(expand: LocalizedStringKey, collapse: LocalizedStringKey) -> ExpressiveFloatingToolbar {
        var toolbar = self
        toolbar.look.expandLabel = expand
        toolbar.look.collapseLabel = collapse
        return toolbar
    }

    public var body: some View {
        let isExpanded = !isHeldCollapsed && (isVoiceOverOn || expanded)
        let palette = ExpressiveToolbarPalette(look.variant, overriding: look.colors, in: theme)
        Group {
            if let fab {
                pair(fab.button, at: fab.position, isExpanded: isExpanded, palette: palette)
            } else {
                bar(isExpanded: isExpanded, palette: palette)
            }
        }
        .environment(\.expressiveToolbarAxis, look.axis)
        // Nobody else would find out how to open it again.
        .onChange(of: isVoiceOverOn) { if !$0 { isHeldCollapsed = false } }
    }

    // MARK: Without a FAB

    private func bar(isExpanded: Bool, palette: ExpressiveToolbarPalette) -> some View {
        let hasLeading = Leading.self != EmptyView.self
        let hasTrailing = Trailing.self != EmptyView.self
        let showsSide = isExpanded && (hasLeading || hasTrailing)
        let showsBoth = isExpanded && hasLeading && hasTrailing
        // `horizontalEnterTransition` and `horizontalExitTransition`, as each side is given them: a
        // horizontal side is held by its far end on the way in and by its near one on the way out.
        // Compose reads those ends from left to right in every language, so from right to left it is
        // the other way round. A vertical side is held by the end next to the content both ways.
        turn.head(for: isExpanded)
        let isHeldFar = turn.isOpening == (direction == .leftToRight)
        let isPinnedToEnd = look.axis == .horizontal ? (!isHeldFar, isHeldFar) : (true, false)

        return ExpressiveAnimatedNumber(value: isExpanded ? 1 : 0, animation: spring) { progress in
            let _ = (turn.progress = progress)
            // `defaultEffects` is Compose's too, for the space around the content that is left.
            ExpressiveAnimatedNumber(value: showsSide ? 0 : 1, animation: motion.defaultEffects) { balance in
                surface(palette, progress: progress, elevation: (.level0, .level0)) {
                    ExpressiveToolbarSidesLayout(
                        axis: look.axis, progress: progress, isExpanded: isExpanded, isPinnedToEnd: isPinnedToEnd
                    ) {
                        side(leading, isExpanded, progress, isPinnedToEnd: isPinnedToEnd.0)
                        ExpressiveToolbarStack(axis: look.axis, balance: showsBoth ? 0 : balance) { content }
                            .modifier(expansion(isExpanded, isOffered: hasLeading || hasTrailing))
                        side(trailing, isExpanded, progress, isPinnedToEnd: isPinnedToEnd.1)
                    }
                    .padding(padding)
                }
            }
        }
    }

    private func side<Side: View>(
        _ side: Side, _ isExpanded: Bool, _ progress: CGFloat, isPinnedToEnd: Bool
    ) -> some View {
        let isMirrored = look.axis == .horizontal && direction == .rightToLeft
        let share = ExpressiveToolbarShare(axis: look.axis, share: progress, isAtMax: isPinnedToEnd != isMirrored)
        return ExpressiveToolbarStack(axis: look.axis) { side }
            .clipShape(share)
            // The rest lies under the content, and would take the second of two quick taps on it.
            .contentShape(share)
            .modifier(ExpressiveToolbarPresence(isShown: isExpanded, progress: progress))
    }

    // MARK: With a FAB

    private func pair(
        _ fab: ExpressiveToolbarFAB,
        at position: ExpressiveToolbarFABPosition,
        isExpanded: Bool,
        palette: ExpressiveToolbarPalette
    ) -> some View {
        ExpressiveAnimatedNumber(value: isExpanded ? 1 : 0, animation: look.animation ?? spring) { progress in
            ExpressiveToolbarFABLayout(axis: look.axis, progress: progress, position: position) {
                surface(palette, progress: progress, elevation: (.level0, .level1)) {
                    ExpressiveToolbarWindow(axis: look.axis, keepsLength: false) {
                        scroller.padding(padding)
                    }
                }
                .modifier(ExpressiveToolbarPresence(isShown: isExpanded, progress: progress))
                ExpressiveToolbarFABView(fab: fab, color: palette.fab)
                    .modifier(expansion(isExpanded, isOffered: true))
                // A layout can only say something in the sizes it hands out.
                GeometryReader { proxy in
                    Color.clear.preference(key: ExpressiveToolbarScrolls.self, value: proxy.size.width > 0.5)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
        .onPreferenceChange(ExpressiveToolbarScrolls.self) { scrolls = $0 }
    }

    /// The actions, in a scroll view only if they need one.
    @ViewBuilder private var scroller: some View {
        if scrolls {
            ScrollView(look.axis == .horizontal ? .horizontal : .vertical, showsIndicators: false) {
                ExpressiveToolbarStack(axis: look.axis) { content }
            }
        } else {
            ExpressiveToolbarWindow(axis: look.axis, keepsLength: true) {
                ExpressiveToolbarStack(axis: look.axis) { content }
            }
            .clipped()
        }
    }

    // MARK: Both

    /// `FloatingToolbarDefaults.animationSpec()`.
    private var spring: Animation { motion.fastSpatial }

    private var padding: EdgeInsets { look.contentPadding ?? ExpressiveToolbarMetrics.floatingPadding }

    private func expansion(_ isExpanded: Bool, isOffered: Bool) -> ExpressiveToolbarExpansionAction {
        ExpressiveToolbarExpansionAction(
            label: isExpanded ? look.collapseLabel : look.expandLabel, isOffered: isOffered
        ) { isHeldCollapsed = isExpanded }
    }

    /// The container.
    ///
    /// - Parameter elevation: How high Compose has it, collapsed and expanded.
    private func surface<Inside: View>(
        _ palette: ExpressiveToolbarPalette,
        progress: CGFloat,
        elevation: (ExpressiveElevation, ExpressiveElevation),
        @ViewBuilder _ inside: () -> Inside
    ) -> some View {
        let shape = look.shape.map { ExpressiveAnyShape($0) } ?? ExpressiveAnyShape(ExpressiveCornerShape(.full))
        let least = ExpressiveToolbarMetrics.floatingSize
        return ZStack {
            Color.clear.frame(width: look.axis == .vertical ? least : 0, height: look.axis == .vertical ? 0 : least)
            inside()
        }
        .expressiveContentColor(palette.content)
        .clipShape(shape)
        // An only child would take over the frame of the shape, and keep it.
        .accessibilityElement(children: .contain)
        .contentShape(shape)
        .background {
            shape.fill(palette.container)
                .expressiveElevation(
                    from: look.collapsedElevation ?? elevation.0,
                    to: look.expandedElevation ?? elevation.1,
                    progress: progress
                )
                // A tap that misses a button is not meant for what is under the toolbar.
                .contentShape(shape)
                .onTapGesture {}
                .accessibilityHidden(true)
        }
    }
}

/// Whether the actions beside a FAB are longer than the room for them.
private struct ExpressiveToolbarScrolls: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// Keeps what is on its way out, or is out, from being touched, read out or tabbed to. Compose takes it
/// out of the composition.
private struct ExpressiveToolbarPresence: ViewModifier {
    let isShown: Bool
    let progress: CGFloat

    func body(content: Content) -> some View {
        content
            .allowsHitTesting(isShown)
            .expressiveAccessibilityHidden(!isShown)
            // This is for the keyboard. It greys the buttons as well, so it waits until they are gone.
            .disabled(!isShown && progress < 0.01)
    }
}

/// `customToolbarActions`: what a user of VoiceOver has in place of whatever collapses the toolbar for
/// everybody else.
private struct ExpressiveToolbarExpansionAction: ViewModifier {
    let label: LocalizedStringKey
    let isOffered: Bool
    let toggle: () -> Void

    func body(content: Content) -> some View {
        if isOffered {
            content.accessibilityAction(named: Text(label), toggle)
        } else {
            content
        }
    }
}

// MARK: - Shorthands

public extension ExpressiveFloatingToolbar where Leading == EmptyView, Trailing == EmptyView {
    /// A toolbar whose actions always show. The parameters are those of
    /// ``init(axis:expanded:variant:colors:contentPadding:shape:expandedElevation:collapsedElevation:leading:content:trailing:)``.
    init(
        axis: Axis = .horizontal,
        expanded: Bool = true,
        variant: ExpressiveToolbarVariant = .standard,
        colors: ExpressiveToolbarColors = ExpressiveToolbarColors(),
        contentPadding: EdgeInsets? = nil,
        shape: (any Shape)? = nil,
        expandedElevation: ExpressiveElevation? = nil,
        collapsedElevation: ExpressiveElevation? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.init(
            look: Look(
                axis: axis, variant: variant, colors: colors, contentPadding: contentPadding, shape: shape,
                expandedElevation: expandedElevation, collapsedElevation: collapsedElevation
            ),
            expanded: expanded, fab: nil, leading: EmptyView(), content: content(), trailing: EmptyView()
        )
    }

    /// A toolbar with a FAB beside it.
    ///
    /// The two together take up the same room whether the toolbar is out or not, and the FAB stays at
    /// its end of it. Actions that there is no room for beside the FAB can be scrolled to.
    ///
    /// - Parameters:
    ///   - expanded: Whether the toolbar is out.
    ///   - expandedElevation: Nil is level 1. The FAB has its own.
    ///   - collapsedElevation: Nil is no shadow.
    ///   - animation: How the toolbar comes and goes, and the FAB changes size. Nil is the theme's
    ///     `fastSpatial`.
    ///   - fab: The action that stays.
    ///   - fabPosition: Which end of the toolbar it is at.
    init(
        axis: Axis = .horizontal,
        expanded: Bool,
        variant: ExpressiveToolbarVariant = .standard,
        colors: ExpressiveToolbarColors = ExpressiveToolbarColors(),
        contentPadding: EdgeInsets? = nil,
        shape: (any Shape)? = nil,
        expandedElevation: ExpressiveElevation? = nil,
        collapsedElevation: ExpressiveElevation? = nil,
        animation: Animation? = nil,
        fab: ExpressiveToolbarFAB,
        fabPosition: ExpressiveToolbarFABPosition = .trailing,
        @ViewBuilder content: () -> Content
    ) {
        self.init(
            look: Look(
                axis: axis, variant: variant, colors: colors, contentPadding: contentPadding, shape: shape,
                expandedElevation: expandedElevation, collapsedElevation: collapsedElevation, animation: animation
            ),
            expanded: expanded, fab: (fab, fabPosition),
            leading: EmptyView(), content: content(), trailing: EmptyView()
        )
    }
}

public extension ExpressiveFloatingToolbar where Leading == EmptyView {
    /// A toolbar whose trailing actions come and go.
    init(
        axis: Axis = .horizontal,
        expanded: Bool,
        variant: ExpressiveToolbarVariant = .standard,
        @ViewBuilder content: () -> Content,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.init(
            look: Look(axis: axis, variant: variant), expanded: expanded, fab: nil,
            leading: EmptyView(), content: content(), trailing: trailing()
        )
    }
}

public extension ExpressiveFloatingToolbar where Trailing == EmptyView {
    /// A toolbar whose leading actions come and go.
    init(
        axis: Axis = .horizontal,
        expanded: Bool,
        variant: ExpressiveToolbarVariant = .standard,
        @ViewBuilder leading: () -> Leading,
        @ViewBuilder content: () -> Content
    ) {
        self.init(
            look: Look(axis: axis, variant: variant), expanded: expanded, fab: nil,
            leading: leading(), content: content(), trailing: EmptyView()
        )
    }
}

public extension ExpressiveFloatingToolbar
where Leading == EmptyView, Content == ExpressiveToolbarItemContent, Trailing == EmptyView {
    /// A toolbar built from a list of actions. The ones it has no room for go in a menu behind three
    /// dots.
    ///
    /// - Parameter maxItemCount: The most places there are, however much room.
    init(
        axis: Axis = .horizontal,
        expanded: Bool = true,
        variant: ExpressiveToolbarVariant = .standard,
        items: [ExpressiveToolbarItem],
        maxItemCount: Int = .max
    ) {
        self.init(axis: axis, expanded: expanded, variant: variant) {
            ExpressiveToolbarItemContent(items: items, maxItemCount: maxItemCount)
        }
    }

    /// A toolbar with a FAB, built from a list of actions. The ones there is no room for are scrolled to.
    init(
        axis: Axis = .horizontal,
        expanded: Bool,
        variant: ExpressiveToolbarVariant = .standard,
        fab: ExpressiveToolbarFAB,
        fabPosition: ExpressiveToolbarFABPosition = .trailing,
        items: [ExpressiveToolbarItem]
    ) {
        self.init(axis: axis, expanded: expanded, variant: variant, fab: fab, fabPosition: fabPosition) {
            ExpressiveToolbarItemContent(items: items)
        }
    }
}

// MARK: - Placement

public extension View {
    /// Puts a floating toolbar over this view, 16 from its edges: `FloatingToolbarDefaults.ScreenOffset`.
    ///
    /// It takes no room from the view. Give what scrolls under it 80 or so of padding at that end, so
    /// that the last of it can be brought clear of the toolbar.
    ///
    /// - Parameters:
    ///   - alignment: `.bottom` by default. `.bottomTrailing` suits a toolbar with a FAB, which leaves
    ///     the FAB in the corner when it collapses, and `.trailing` a vertical one.
    ///   - scrollBehavior: Takes the toolbar over the edge of this view as the content scrolls. The
    ///     scroll view needs it too, in `expressiveScrollBehavior`.
    func expressiveFloatingToolbar<Toolbar: View>(
        alignment: Alignment = .bottom,
        scrollBehavior: ExpressiveToolbarScrollBehavior? = nil,
        @ViewBuilder _ toolbar: () -> Toolbar
    ) -> some View {
        modifier(
            ExpressiveToolbarPlacement(alignment: alignment, scrollBehavior: scrollBehavior, toolbar: toolbar())
        )
    }
}

private struct ExpressiveToolbarPlacement<Toolbar: View>: ViewModifier {
    @Namespace private var space
    let alignment: Alignment
    let scrollBehavior: ExpressiveToolbarScrollBehavior?
    let toolbar: Toolbar

    func body(content: Content) -> some View {
        content.overlay(alignment: alignment) {
            if let scrollBehavior {
                GeometryReader { container in
                    toolbar
                        .modifier(ExpressiveToolbarExit(behavior: scrollBehavior, container: container, space: space))
                        .padding(ExpressiveToolbarMetrics.floatingScreenOffset)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
                        .coordinateSpace(name: space)
                }
            } else {
                toolbar.padding(ExpressiveToolbarMetrics.floatingScreenOffset)
            }
        }
    }
}
