import SwiftUI

/// What an open modal rail and the page behind it say to VoiceOver. The defaults are Compose's own
/// strings.
public struct ExpressiveModalNavigationRailLabels {
    /// The rail itself.
    public var rail: LocalizedStringKey
    /// The dimmed page behind it, which closes it.
    public var scrim: LocalizedStringKey

    public init(rail: LocalizedStringKey = "Navigation rail", scrim: LocalizedStringKey = "Close rail") {
        self.rail = rail
        self.scrim = scrim
    }
}

/// A wide navigation rail that opens over the page and dims it. Compose's `ModalWideNavigationRail`.
///
/// ```swift
/// HStack(spacing: 0) {
///     ExpressiveModalWideNavigationRail(state: rail, selection: $tab, items: tabs) {
///         Button("Menu", systemImage: "line.3.horizontal") { Task { await rail.toggle() } }
///             .buttonStyle(.expressiveIcon)
///             .padding(.leading, 24)
///     }
///     page
/// }
/// ```
///
/// Closed it is an ``ExpressiveWideNavigationRail`` like any other. Open it is above everything on the
/// screen, and the page keeps its layout. A tap on the page, the Escape key or VoiceOver's two-finger
/// scrub closes it.
///
/// With `hidesOnCollapse` there is no rail beside the page at all: it comes in from the leading edge
/// when it is opened, and can be dragged back out.
public struct ExpressiveModalWideNavigationRail<Header: View, Content: View>: View {
    @ObservedObject private var state: ExpressiveWideNavigationRailState
    @Environment(\.expressiveColors) private var theme
    /// Whether there is a rail over the page, which there still is while it closes.
    @State private var isPresented = false
    /// Whether it has got there. The window that it is in takes a moment.
    @State private var isCovered = false

    private let hidesOnCollapse: Bool
    private let collapsedShape: ExpressiveCornerShape
    private let expandedShape: ExpressiveCornerShape?
    private let colors: ExpressiveWideNavigationRailColors
    private let itemColors: ExpressiveNavigationItemColors
    private let indicatorPadding: ExpressiveNavigationRailIndicatorPadding
    private let arrangement: ExpressiveWideNavigationRailArrangement
    private let contentPadding: EdgeInsets
    private let expandedHeaderTopPadding: CGFloat
    private let dismissesOnEscape: Bool
    private let labels: ExpressiveModalNavigationRailLabels
    private let header: Header
    private let content: Content

    /// - Parameters:
    ///   - hidesOnCollapse: Whether the rail leaves the screen when it closes.
    ///   - collapsedShape: A rectangle unless you say otherwise.
    ///   - expandedShape: The theme's large corner unless you say otherwise.
    ///   - indicatorPadding: From a destination's icon and label to the edge of its pill.
    ///   - contentPadding: Around the header and the destinations. 44pt above them unless you say
    ///     otherwise.
    ///   - expandedHeaderTopPadding: Added above the header of the open rail.
    ///   - dismissesOnEscape: Whether the Escape key and VoiceOver's scrub close the rail. Compose's
    ///     `shouldDismissOnBackPress`.
    ///   - header: Above the destinations, at the rail's leading edge. It is given no padding.
    ///   - content: ``ExpressiveNavigationItem``s.
    public init(
        state: ExpressiveWideNavigationRailState,
        hidesOnCollapse: Bool = false,
        collapsedShape: ExpressiveCornerShape = ExpressiveCornerShape(.none),
        expandedShape: ExpressiveCornerShape? = nil,
        colors: ExpressiveWideNavigationRailColors = ExpressiveWideNavigationRailColors(),
        itemColors: ExpressiveNavigationItemColors = ExpressiveNavigationItemColors(),
        indicatorPadding: ExpressiveNavigationRailIndicatorPadding = ExpressiveNavigationRailIndicatorPadding(),
        arrangement: ExpressiveWideNavigationRailArrangement = .top,
        contentPadding: EdgeInsets = EdgeInsets(top: 44, leading: 0, bottom: 0, trailing: 0),
        expandedHeaderTopPadding: CGFloat = 0,
        dismissesOnEscape: Bool = true,
        labels: ExpressiveModalNavigationRailLabels = ExpressiveModalNavigationRailLabels(),
        @ViewBuilder header: () -> Header = { EmptyView() },
        @ViewBuilder content: () -> Content
    ) {
        self.state = state
        self.hidesOnCollapse = hidesOnCollapse
        self.collapsedShape = collapsedShape
        self.expandedShape = expandedShape
        self.colors = colors
        self.itemColors = itemColors
        self.indicatorPadding = indicatorPadding
        self.arrangement = arrangement
        self.contentPadding = contentPadding
        self.expandedHeaderTopPadding = expandedHeaderTopPadding
        self.dismissesOnEscape = dismissesOnEscape
        self.labels = labels
        self.header = header()
        self.content = content()
    }

    public var body: some View {
        page
            .modifier(ExpressiveRailMotion(state: state))
            .onAppear { if state.targetValue == .expanded { isPresented = true } }
            .onChange(of: state.targetValue) { if $0 == .expanded { isPresented = true } }
            .expressivePresentation(
                isPresented: $isPresented,
                // The layer says when it has left.
                exitDuration: 0,
                onDismissRequest: { if dismissesOnEscape { collapse() } }
            ) {
                ExpressiveModalRailLayer(
                    state: state, slides: hidesOnCollapse, shape: expandedShape, colors: colors,
                    itemColors: itemColors, indicatorPadding: indicatorPadding, arrangement: arrangement,
                    contentPadding: contentPadding, labels: labels,
                    header: ExpressiveModalRailHeader(topPadding: expandedHeaderTopPadding, header: header),
                    content: content, onLeave: { isPresented = false }
                )
                .onAppear { isCovered = true }
                .onDisappear { isCovered = false }
            }
    }

    private func collapse() { Task { await state.collapse() } }

    /// What is beside the page, open or not, so that the page keeps its layout.
    @ViewBuilder private var page: some View {
        if hidesOnCollapse {
            Color.clear.frame(width: 0, height: 0)
        } else {
            ExpressiveWideNavigationRailPane(
                isExpanded: false, arrangement: arrangement, contentPadding: contentPadding, header: header,
                content: content
            )
            // The rail over the page has these too, and hands over to them in the middle of a change. Until
            // it is there to hide them they stay as they are: open ones do not fit in this rail.
            .environment(
                \.expressiveNavigationItemStyle,
                ExpressiveNavigationItemStyle(
                    place: .wideRail(
                        isExpanded: isCovered && state.targetValue == .expanded, padding: indicatorPadding
                    ),
                    colors: itemColors
                )
            )
            .expressiveNavigationSurface(
                colors.container ?? theme.surface, contentColor: colors.content, shape: collapsedShape,
                edges: [.vertical, .leading], clips: true
            )
        }
    }
}

public extension ExpressiveModalWideNavigationRail {
    /// - Parameters:
    ///   - selection: The destination currently shown.
    ///   - items: Three destinations or more.
    ///   - onReselect: Runs when the current destination is tapped again, which is where an app scrolls
    ///     to the top or goes back to the first screen.
    init<Value: Hashable>(
        state: ExpressiveWideNavigationRailState,
        selection: Binding<Value>,
        items: [ExpressiveNavigationBarItem<Value>],
        hidesOnCollapse: Bool = false,
        collapsedShape: ExpressiveCornerShape = ExpressiveCornerShape(.none),
        expandedShape: ExpressiveCornerShape? = nil,
        colors: ExpressiveWideNavigationRailColors = ExpressiveWideNavigationRailColors(),
        itemColors: ExpressiveNavigationItemColors = ExpressiveNavigationItemColors(),
        indicatorPadding: ExpressiveNavigationRailIndicatorPadding = ExpressiveNavigationRailIndicatorPadding(),
        arrangement: ExpressiveWideNavigationRailArrangement = .top,
        contentPadding: EdgeInsets = EdgeInsets(top: 44, leading: 0, bottom: 0, trailing: 0),
        expandedHeaderTopPadding: CGFloat = 0,
        dismissesOnEscape: Bool = true,
        labels: ExpressiveModalNavigationRailLabels = ExpressiveModalNavigationRailLabels(),
        @ViewBuilder header: () -> Header = { EmptyView() },
        onReselect: ((Value) -> Void)? = nil
    ) where Content == ExpressiveNavigationItems<Value> {
        self.init(
            state: state, hidesOnCollapse: hidesOnCollapse, collapsedShape: collapsedShape,
            expandedShape: expandedShape, colors: colors, itemColors: itemColors,
            indicatorPadding: indicatorPadding, arrangement: arrangement, contentPadding: contentPadding,
            expandedHeaderTopPadding: expandedHeaderTopPadding, dismissesOnEscape: dismissesOnEscape,
            labels: labels, header: header
        ) {
            ExpressiveNavigationItems(selection: selection, items: items, onReselect: onReselect)
        }
    }
}

private struct ExpressiveModalRailHeader<Header: View>: View {
    let topPadding: CGFloat
    let header: Header

    @ViewBuilder var body: some View {
        if Header.self != EmptyView.self || topPadding > 0 {
            header.padding(.top, topPadding)
        }
    }
}

// MARK: - Over the page

/// The open rail and the scrim behind it. `ModalWideNavigationRailDialog` and what is in it.
private struct ExpressiveModalRailLayer<Header: View, Content: View>: View {
    @ObservedObject var state: ExpressiveWideNavigationRailState
    @Environment(\.expressivePresentationIsVisible) private var isVisible
    @Environment(\.expressiveColors) private var theme
    @Environment(\.expressiveCorners) private var corners
    @Environment(\.expressiveMotion) private var motion

    /// Whether the rail comes from outside the screen rather than from its place on the page.
    let slides: Bool
    let shape: ExpressiveCornerShape?
    let colors: ExpressiveWideNavigationRailColors
    let itemColors: ExpressiveNavigationItemColors
    let indicatorPadding: ExpressiveNavigationRailIndicatorPadding
    let arrangement: ExpressiveWideNavigationRailArrangement
    let contentPadding: EdgeInsets
    let labels: ExpressiveModalNavigationRailLabels
    let header: Header
    let content: Content
    let onLeave: () -> Void

    /// False on the first frame of a rail that is opening, so that there is something to open from. One
    /// that starts open, or was snapped open, is simply there.
    private var wantsToBeOpen: Bool { (isVisible || !state.isAnimating) && state.targetValue == .expanded }

    var body: some View {
        ExpressiveAnimatedNumber(value: wantsToBeOpen ? 1 : 0, animation: motion.defaultEffects) { progress in
            Group {
                if slides {
                    ExpressiveSlidingRail(
                        isOpen: wantsToBeOpen, onLeave: collapse, scrim: scrim,
                        rail: rail(isExpanded: true, itemsAreExpanded: true)
                    )
                } else {
                    // The destinations are off at once. The rail around them and the scrim wait until
                    // this is three tenths of the way, in both directions.
                    ZStack(alignment: .leading) {
                        scrim(isVisible: progress >= 0.3, onTap: collapse)
                        rail(isExpanded: progress >= 0.3, itemsAreExpanded: wantsToBeOpen)
                    }
                }
            }
            // Compose takes the rail away when this comes to its end, with the rail and the destinations
            // still on their way. The destinations go on in the page.
            .onChange(of: !wantsToBeOpen && progress < 0.01) { if $0 { onLeave() } }
        }
    }

    private func collapse() { Task { await state.collapse() } }

    private func scrim(isVisible: Bool, onTap: @escaping () -> Void) -> some View {
        (colors.modalScrim ?? theme.scrim.opacity(0.32))
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
            .opacity(isVisible ? 1 : 0)
            .animation(motion.defaultEffects, value: isVisible)
            .accessibilityElement()
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(Text(labels.scrim))
            .accessibilityAction { onTap() }
    }

    private func rail(isExpanded: Bool, itemsAreExpanded: Bool) -> some View {
        ExpressiveWideNavigationRailPane(
            isExpanded: isExpanded, isModal: true, arrangement: arrangement, contentPadding: contentPadding,
            header: header, content: content
        )
        .environment(
            \.expressiveNavigationItemStyle,
            ExpressiveNavigationItemStyle(
                place: .wideRail(isExpanded: itemsAreExpanded, padding: indicatorPadding), colors: itemColors
            )
        )
        .expressiveNavigationSurface(
            colors.modalContainer ?? theme.surfaceContainer, contentColor: colors.modalContent,
            shape: shape ?? ExpressiveCornerShape(corners.large), edges: [.vertical, .leading], clips: true
        )
        .expressiveNamedContainer(labels.rail)
    }
}

// MARK: - From outside the screen

/// Where a rail that comes from outside the screen is. Compose's `ModalWideNavigationRailState`.
@MainActor
final class ExpressiveRailSlide: ObservableObject {
    /// Where the rail is going, or would go if it were let go of now.
    @Published private(set) var targetValue = ExpressiveWideNavigationRailValue.collapsed
    @Published private(set) var width: CGFloat = 0

    let drag: ExpressiveAnchoredDraggable<ExpressiveWideNavigationRailValue>
    let position = ExpressiveDraggedPosition()
    var motion = ExpressiveMotionScheme.expressive

    /// `AnchoredDraggableDefaults`' velocity threshold, in points a second.
    static let velocityThreshold: CGFloat = 125

    convenience init() { self.init(clock: ExpressiveFrameClock()) }

    init(clock: ExpressiveFrameClock) {
        drag = ExpressiveAnchoredDraggable(initialValue: .collapsed, clock: clock)
        drag.onMove = { [weak self] in
            guard let self, let offset = self.drag.offset else { return }
            self.position.move(to: offset)
        }
        drag.onChange = { [weak self] in
            guard let self, self.targetValue != self.drag.targetValue else { return }
            self.targetValue = self.drag.targetValue
        }
    }

    func move(to value: ExpressiveWideNavigationRailValue) {
        drag.onceLaidOut { [weak self] in
            guard let self else { return }
            self.drag.animate(to: value, with: .spring(self.motion.defaultSpatialSpring))
        }
    }

    /// Is there without having come.
    func snap(to value: ExpressiveWideNavigationRailValue) { drag.snap(to: value) }

    func release(velocity: CGFloat) {
        drag.fling(
            velocity: velocity,
            behavior: ExpressiveFlingBehavior(
                positionalThreshold: { $0 * 0.5 }, velocityThreshold: Self.velocityThreshold,
                settle: .spring(motion.defaultSpatialSpring)
            )
        )
    }

    /// Takes on the rail's width, which is how far it has to go to be out of sight.
    func update(width: CGFloat) {
        guard width > 0, width != self.width else { return }
        self.width = width
        drag.update([.collapsed: -width, .expanded: 0], target: drag.targetValue)
    }
}

/// Brings the rail in from the leading edge and lets a finger push it back out.
private struct ExpressiveSlidingRail<Scrim: View, Rail: View>: View {
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.layoutDirection) private var layoutDirection
    @StateObject private var slide = ExpressiveRailSlide()

    let isOpen: Bool
    /// Runs when the rail has left because of a tap on the scrim or a drag.
    let onLeave: () -> Void
    let scrim: (Bool, @escaping () -> Void) -> Scrim
    let rail: Rail

    var body: some View {
        let _ = slide.motion = motion
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                scrim(slide.targetValue == .expanded) { [slide] in slide.move(to: .collapsed) }
                rail
                    .background(
                        GeometryReader { Color.clear.preference(key: ExpressivePanelWidthKey.self, value: $0.size.width) }
                    )
                    // Its container goes on into the safe area, and has to clear that as well.
                    .onPreferenceChange(ExpressivePanelWidthKey.self) { [inset = proxy.safeAreaInsets.leading] in
                        slide.update(width: $0 > 0 ? $0 + inset : 0)
                    }
                    .expressiveDrag(.horizontal, dragged)
                    .modifier(ExpressivePanelVisibility(position: slide.position, width: slide.width))
                    .modifier(ExpressivePanelOffset(position: slide.position, edge: .leading, rest: 0))
            }
        }
        .onAppear {
            slide.drag.onArrive = { if $0 == .collapsed { onLeave() } }
            if isOpen { slide.snap(to: .expanded) }
        }
        .onChange(of: isOpen) { slide.move(to: $0 ? .expanded : .collapsed) }
    }

    private var dragged: ExpressiveDragTarget {
        let direction = HorizontalEdge.leading.direction(in: layoutDirection)
        return ExpressiveDragTarget(
            isEnabled: { true },
            catchesTouches: { [slide] in slide.drag.isAnimationRunning },
            hold: { [slide] in slide.drag.hold() },
            move: { [slide] in slide.drag.drag(by: $0 * direction) * direction },
            release: { [slide] in slide.release(velocity: $0 * direction) },
            hasRoom: { [slide] in slide.drag.room }
        )
    }
}
