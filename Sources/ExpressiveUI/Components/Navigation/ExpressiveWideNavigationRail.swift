import SwiftUI

// `WideNavigationRailLayout` of material3's `WideNavigationRail.kt`, ported from Kotlin, and the rail
// made with it.

/// Where a wide navigation rail puts its destinations. Compose's `Arrangement`.
public enum ExpressiveWideNavigationRailArrangement: Hashable, Sendable {
    /// Below the header.
    case top
    /// In the middle of the whole rail, whatever the height of the header.
    case center
    /// At the bottom.
    case bottom
}

/// The colours of a wide navigation rail. A nil one comes from the theme. Compose's
/// `WideNavigationRailColors`.
public struct ExpressiveWideNavigationRailColors: Equatable, Sendable {
    /// `surface`.
    public var container: Color?
    /// What a press is tinted with, and what the header is drawn in. The role that is legible on the
    /// container.
    public var content: Color?
    /// Of an ``ExpressiveModalWideNavigationRail`` while it is open. `surfaceContainer`.
    public var modalContainer: Color?
    /// `content`, over the open modal rail.
    public var modalContent: Color?
    /// What the page behind an open modal rail is covered with, opacity included. `scrim` at 32%.
    public var modalScrim: Color?

    public init(
        container: Color? = nil,
        content: Color? = nil,
        modalContainer: Color? = nil,
        modalContent: Color? = nil,
        modalScrim: Color? = nil
    ) {
        self.container = container
        self.content = content
        self.modalContainer = modalContainer
        self.modalContent = modalContent
        self.modalScrim = modalScrim
    }
}

/// Material 3 Expressive's navigation rail, which opens to show its labels beside its icons. Compose's
/// `WideNavigationRail`.
///
/// ```swift
/// @StateObject private var rail = ExpressiveWideNavigationRailState()
///
/// HStack(spacing: 0) {
///     ExpressiveWideNavigationRail(state: rail, selection: $tab, items: tabs) {
///         Button("Menu", systemImage: "line.3.horizontal") { Task { await rail.toggle() } }
///             .buttonStyle(.expressiveIcon)
///             .padding(.leading, 24)
///     }
///     page
/// }
/// ```
///
/// Closed it is 96pt wide. Open it is 220, or as wide as its widest destination up to 360, and the page
/// beside it gives way. For one that opens over the page, see ``ExpressiveModalWideNavigationRail``.
///
/// Material asks for three to seven destinations in a closed rail.
public struct ExpressiveWideNavigationRail<Header: View, Content: View>: View {
    @ObservedObject private var state: ExpressiveWideNavigationRailState
    @Environment(\.expressiveColors) private var theme

    private let shape: ExpressiveCornerShape
    private let colors: ExpressiveWideNavigationRailColors
    private let itemColors: ExpressiveNavigationItemColors
    private let indicatorPadding: ExpressiveNavigationRailIndicatorPadding
    private let arrangement: ExpressiveWideNavigationRailArrangement
    private let contentPadding: EdgeInsets
    private let header: Header
    private let content: Content

    /// - Parameters:
    ///   - state: Left out, the rail is closed and stays so.
    ///   - shape: A rectangle unless you say otherwise.
    ///   - indicatorPadding: From a destination's icon and label to the edge of its pill.
    ///   - contentPadding: Around the header and the destinations. 44pt above them unless you say
    ///     otherwise.
    ///   - header: Above the destinations, at the rail's leading edge: a menu button, a floating action
    ///     button, a logo. It is given no padding, so that it can line up with the icons.
    ///   - content: ``ExpressiveNavigationItem``s.
    public init(
        state: ExpressiveWideNavigationRailState? = nil,
        shape: ExpressiveCornerShape = ExpressiveCornerShape(.none),
        colors: ExpressiveWideNavigationRailColors = ExpressiveWideNavigationRailColors(),
        itemColors: ExpressiveNavigationItemColors = ExpressiveNavigationItemColors(),
        indicatorPadding: ExpressiveNavigationRailIndicatorPadding = ExpressiveNavigationRailIndicatorPadding(),
        arrangement: ExpressiveWideNavigationRailArrangement = .top,
        contentPadding: EdgeInsets = EdgeInsets(top: 44, leading: 0, bottom: 0, trailing: 0),
        @ViewBuilder header: () -> Header = { EmptyView() },
        @ViewBuilder content: () -> Content
    ) {
        // Nobody holds the state of a rail that was given none, so it does not matter that there is a new
        // one each time.
        self.state = state ?? ExpressiveWideNavigationRailState()
        self.shape = shape
        self.colors = colors
        self.itemColors = itemColors
        self.indicatorPadding = indicatorPadding
        self.arrangement = arrangement
        self.contentPadding = contentPadding
        self.header = header()
        self.content = content()
    }

    public var body: some View {
        let isExpanded = state.targetValue == .expanded
        ExpressiveWideNavigationRailPane(
            isExpanded: isExpanded, arrangement: arrangement, contentPadding: contentPadding, header: header,
            content: content
        )
        .environment(
            \.expressiveNavigationItemStyle,
            ExpressiveNavigationItemStyle(
                place: .wideRail(isExpanded: isExpanded, padding: indicatorPadding), colors: itemColors
            )
        )
        .expressiveNavigationSurface(
            colors.container ?? theme.surface, contentColor: colors.content, shape: shape,
            edges: [.vertical, .leading], clips: true
        )
        .modifier(ExpressiveRailMotion(state: state))
    }
}

public extension ExpressiveWideNavigationRail {
    /// - Parameters:
    ///   - state: Left out, the rail is closed and stays so.
    ///   - selection: The destination currently shown.
    ///   - items: Three destinations or more.
    ///   - onReselect: Runs when the current destination is tapped again, which is where an app scrolls
    ///     to the top or goes back to the first screen.
    init<Value: Hashable>(
        state: ExpressiveWideNavigationRailState? = nil,
        selection: Binding<Value>,
        items: [ExpressiveNavigationBarItem<Value>],
        shape: ExpressiveCornerShape = ExpressiveCornerShape(.none),
        colors: ExpressiveWideNavigationRailColors = ExpressiveWideNavigationRailColors(),
        itemColors: ExpressiveNavigationItemColors = ExpressiveNavigationItemColors(),
        indicatorPadding: ExpressiveNavigationRailIndicatorPadding = ExpressiveNavigationRailIndicatorPadding(),
        arrangement: ExpressiveWideNavigationRailArrangement = .top,
        contentPadding: EdgeInsets = EdgeInsets(top: 44, leading: 0, bottom: 0, trailing: 0),
        @ViewBuilder header: () -> Header = { EmptyView() },
        onReselect: ((Value) -> Void)? = nil
    ) where Content == ExpressiveNavigationItems<Value> {
        self.init(
            state: state, shape: shape, colors: colors, itemColors: itemColors, indicatorPadding: indicatorPadding,
            arrangement: arrangement, contentPadding: contentPadding, header: header
        ) {
            ExpressiveNavigationItems(selection: selection, items: items, onReselect: onReselect)
        }
    }
}

/// Tells the state which motion scheme it is waiting for.
struct ExpressiveRailMotion: ViewModifier {
    let state: ExpressiveWideNavigationRailState
    @Environment(\.expressiveMotion) private var motion

    func body(content: Content) -> some View {
        content
            .onAppear { state.motion = motion }
            .onChange(of: motion) { state.motion = $0 }
    }
}

// MARK: - Layout

/// A rail's header and destinations, without the container. Open or closed, or on the way.
struct ExpressiveWideNavigationRailPane<Header: View, Content: View>: View {
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.expressiveMinimumInteractiveSize) private var minimumInteractiveSize

    let isExpanded: Bool
    var isModal = false
    let arrangement: ExpressiveWideNavigationRailArrangement
    let contentPadding: EdgeInsets
    let header: Header
    let content: Content

    var body: some View {
        let target: CGFloat = isExpanded ? 1 : 0
        // A rail that opens over the page is quicker to do it. Its destinations are not.
        ExpressiveAnimatedNumber(value: target, animation: motion.defaultSpatial) { items in
            ExpressiveAnimatedNumber(
                value: target, animation: isModal ? motion.fastSpatial : motion.defaultSpatial
            ) { width in
                ExpressiveWideNavigationRailLayout(
                    isExpanded: isExpanded, isModal: isModal, width: width, arrangement: arrangement,
                    padding: contentPadding, minimumInteractiveSize: minimumInteractiveSize
                ) {
                    if Header.self != EmptyView.self {
                        ZStack(alignment: .topLeading) { header }
                            .layoutValue(key: ExpressiveRailHeaderKey.self, value: true)
                    }
                    ExpressiveWideNavigationRailItems(
                        progress: items, minimumInteractiveSize: minimumInteractiveSize
                    ) { content }
                        .expressiveNavigationTabs()
                }
            }
        }
    }
}

private struct ExpressiveRailHeaderKey: LayoutValueKey {
    static let defaultValue = false
}

/// The destinations of a rail, one below the other.
struct ExpressiveWideNavigationRailItems: Layout {
    /// How far the room between and in the destinations has come: 0 closed, 1 open.
    let progress: CGFloat
    let minimumInteractiveSize: CGFloat

    /// `NavigationRailCollapsedTokens.ItemVerticalSpace`, which an open rail does without.
    private var spacing: CGFloat { 4 * (1 - progress) }

    /// From `TopIconItemMinHeight` to what a finger needs.
    private var leastHeight: CGFloat { 64 + (minimumInteractiveSize - 64) * progress }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        var size = CGSize(width: 0, height: spacing * CGFloat(max(subviews.count - 1, 0)))
        for subview in subviews {
            let item = measure(subview, width: proposal.width)
            // As Compose has it: an item that fits in the margin of the one before does not add its own.
            if size.width < item.width { size.width = item.width + ExpressiveNavigationItemGeometry.railMargin }
            size.height += item.height
        }
        return size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for subview in subviews {
            let height = measure(subview, width: proposal.width).height
            subview.place(
                at: CGPoint(x: bounds.minX, y: y), proposal: ProposedViewSize(width: proposal.width, height: height)
            )
            y += height + spacing
        }
    }

    private func measure(_ subview: LayoutSubview, width: CGFloat?) -> CGSize {
        let size = subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
        return CGSize(width: size.width, height: max(size.height, leastHeight))
    }
}

/// A rail's header, if it has one, and its destinations under it.
struct ExpressiveWideNavigationRailLayout: Layout {
    /// `NavigationRailExpandedTokens.ContainerWidthMinimum`.
    static let expandedWidth: CGFloat = 220
    /// `NavigationRailExpandedTokens.ContainerWidthMaximum`.
    static let maximumWidth: CGFloat = 360
    /// `WNRHeaderPadding`, `NavigationRailBaselineItemTokens.HeaderSpaceMinimum`.
    static let headerGap: CGFloat = 40

    let isExpanded: Bool
    let isModal: Bool
    /// How far the width has come: 0 closed, 1 open.
    let width: CGFloat
    let arrangement: ExpressiveWideNavigationRailArrangement
    let padding: EdgeInsets
    let minimumInteractiveSize: CGFloat

    /// The width the rail had when it was last open, if that was more than it had to be.
    struct Cache {
        var expandedWidth: CGFloat?
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    /// A rail that gains a header while it closes is still closing from where it was.
    func updateCache(_ cache: inout Cache, subviews: Subviews) {}

    private struct Measures {
        var width: CGFloat
        var isWiderThanLeast = false
        var header: CGSize = .zero
        var headerProposal: ProposedViewSize
        var items: CGSize = .zero
        var itemsProposal: ProposedViewSize

        var headerHeight: CGFloat {
            header.height > 0 ? header.height + ExpressiveWideNavigationRailLayout.headerGap : 0
        }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let measures = measure(proposal, subviews, cache)
        let natural = measures.headerHeight + measures.items.height + padding.top + padding.bottom
        return CGSize(
            width: measures.width + padding.leading + padding.trailing,
            height: proposal.height.flatMap { $0.isFinite ? $0 : nil } ?? natural
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        let measures = measure(proposal, subviews, cache)
        if isExpanded { cache.expandedWidth = measures.isWiderThanLeast ? measures.width : nil }

        let x = bounds.minX + padding.leading
        let top = bounds.minY + padding.top
        let y: CGFloat
        switch arrangement {
        case .top: y = top + measures.headerHeight
        case .center: y = bounds.midY - measures.items.height / 2
        case .bottom: y = bounds.maxY - padding.bottom - measures.items.height
        }
        for subview in subviews {
            if subview[ExpressiveRailHeaderKey.self] {
                subview.place(at: CGPoint(x: x, y: top), proposal: measures.headerProposal)
            } else {
                subview.place(at: CGPoint(x: x, y: y), proposal: measures.itemsProposal)
            }
        }
    }

    private func measure(_ proposal: ProposedViewSize, _ subviews: Subviews, _ cache: Cache) -> Measures {
        func mix(_ start: CGFloat, _ end: CGFloat) -> CGFloat { start + (end - start) * width }

        // A rail beside the page is laid out before it and takes what it needs. One that is over the page
        // has the screen to stay within.
        let room = isModal ? min(Self.maximumWidth, proposal.width ?? .infinity) : Self.maximumWidth
        let available = max(room - padding.leading - padding.trailing, 0)
        let least = min(mix(ExpressiveNavigationItemGeometry.railWidth, Self.expandedWidth), available)
        let leastWhenExpanded = min(Self.expandedWidth, available)
        let itemWidth = isExpanded ? available - ExpressiveNavigationItemGeometry.railMargin : least

        var measures = Measures(
            width: least,
            headerProposal: ProposedViewSize(width: available, height: nil),
            itemsProposal: ProposedViewSize(width: max(itemWidth, minimumInteractiveSize), height: nil)
        )
        for subview in subviews {
            if subview[ExpressiveRailHeaderKey.self] {
                measures.header = subview.sizeThatFits(measures.headerProposal)
            } else {
                measures.items = subview.sizeThatFits(measures.itemsProposal)
            }
        }
        let widest = max(measures.items.width, measures.header.width)

        // The width it would have if it opened to its limit, so that a rail wider than the least does
        // not start with a jump, nor end with one when it closes.
        let full = mix(ExpressiveNavigationItemGeometry.railWidth, Self.maximumWidth)
        if isExpanded, widest > least, widest > leastWhenExpanded {
            measures.width = min(full, widest, available)
            measures.isWiderThanLeast = true
        } else if !isExpanded, let expandedWidth = cache.expandedWidth {
            measures.width = max(min(full, expandedWidth), least)
        }
        return measures
    }
}
