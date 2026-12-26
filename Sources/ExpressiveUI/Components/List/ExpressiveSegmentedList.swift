import SwiftUI

/// A list whose rows are separate surfaces: 2pt apart, with large corners at the list's two ends and
/// small ones in between. Compose's `Column` of `SegmentedListItem`s.
///
/// ```swift
/// ExpressiveSegmentedList {
///     ExpressiveListItem("Wi-Fi", supporting: "Home", isOn: $wifi)
///     ExpressiveListItem("Bluetooth", isOn: $bluetooth)
///     if hasCellular {
///         ExpressiveListItem("Mobile data", isOn: $cellular)
///     }
/// }
/// .expressiveListItemColors(.init(container: colors.surfaceContainer))
/// ```
///
/// Compose has every row say which one it is and out of how many. Here the list finds its two ends
/// by itself, so a row that comes or goes needs nothing said about the others. An
/// ``ExpressiveListItem`` is found inside whatever is wrapped around it.
///
/// All the rows are made at once. For a long list use a `LazyVStack` spaced by
/// ``ExpressiveListItemLayout/segmentedGap``, or SwiftUI's
/// `List`, and give each row its place with ``ExpressiveListItemShapes/segmented(index:count:shapes:)``.
public struct ExpressiveSegmentedList<Rows: View>: View {
    @State private var items: [Namespace.ID] = []

    private let rows: Rows

    public init(@ViewBuilder rows: () -> Rows) {
        self.rows = rows()
    }

    public var body: some View {
        VStack(spacing: ExpressiveListItemLayout.segmentedGap) { rows }
            .expressiveListEnds(ExpressiveListEnds(first: items.first, last: items.last))
            .onExpressiveListItems { items = $0 }
    }
}

/// A row of a list that opens to show rows of its own beneath it. Google's
/// `SegmentedListItemWithExpansionSample`, with the opening Compose has from `AnimatedVisibility`
/// and SwiftUI does not.
///
/// ```swift
/// ExpressiveExpandableListItem(isExpanded: isExpanded) {
///     ExpressiveListItem("Photos") { isExpanded.toggle() } trailing: {
///         Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
///     }
/// } rows: {
///     ExpressiveListItem("Screenshots", isOn: $screenshots)
///     ExpressiveListItem("Camera", isOn: $camera)
/// }
/// ```
///
/// It stands on its own or as one row among others in an ``ExpressiveSegmentedList``, and rounds
/// whichever of its rows is at the end of the list at the time.
public struct ExpressiveExpandableListItem<Header: View, Rows: View>: View {
    @Environment(\.expressiveListEnds) private var listEnds
    @Environment(\.expressiveMotion) private var motion
    @State private var headerItems: [Namespace.ID] = []
    @State private var rowItems: [Namespace.ID] = []

    private let isExpanded: Bool
    private let expandedLabel: LocalizedStringKey
    private let collapsedLabel: LocalizedStringKey
    private let header: Header
    private let rows: Rows

    /// - Parameters:
    ///   - isExpanded: Whether the rows are showing.
    ///   - expandedLabel: What VoiceOver says of the header while they are.
    ///   - collapsedLabel: What it says while they are not.
    ///   - header: The row that is always there. Changing `isExpanded` is the header's own action.
    ///   - rows: The rows beneath it.
    public init(
        isExpanded: Bool,
        expandedLabel: LocalizedStringKey = "Expanded",
        collapsedLabel: LocalizedStringKey = "Collapsed",
        @ViewBuilder header: () -> Header,
        @ViewBuilder rows: () -> Rows
    ) {
        self.isExpanded = isExpanded
        self.expandedLabel = expandedLabel
        self.collapsedLabel = collapsedLabel
        self.header = header()
        self.rows = rows()
    }

    public var body: some View {
        VStack(spacing: 0) {
            header
                .accessibilityValue(Text(isExpanded ? expandedLabel : collapsedLabel))
                .expressiveListEnds(ends)
                .onExpressiveListItems { headerItems = $0 }
                .expressiveListPart(0)

            ExpressiveVerticalReveal(isShown: isExpanded, progress: isExpanded ? 1 : 0) {
                VStack(spacing: ExpressiveListItemLayout.segmentedGap) { rows }
                    .expressiveListEnds(rowEnds)
                    .onExpressiveListItems { rowItems = $0 }
                    .padding(.top, ExpressiveListItemLayout.segmentedGap)
            }
            // On the rows alone: the header's own changes are not part of the opening.
            .animation(motion.fastSpatial, value: isExpanded)
            .expressiveListPart(1)
        }
        .transformAnchorPreference(key: ExpressiveListItemsKey.self, value: .bounds) { items, bounds in
            for item in items.indices { items[item].path.insert(.bounds(bounds), at: 0) }
        }
    }

    /// The ends of the list this is in, or of itself if it is not in one.
    private var ends: ExpressiveListEnds {
        listEnds ?? ExpressiveListEnds(
            first: headerItems.first, last: isExpanded ? rowItems.last : headerItems.last
        )
    }

    /// The same, except that the last row stays an end while it is on its way out. The list has
    /// given its place to the header by then.
    private var rowEnds: ExpressiveListEnds {
        var ends = ends
        if let last = ends.last, headerItems.contains(last) { ends.last = rowItems.last }
        return ends
    }
}

// MARK: - The ends of a list

/// The items at the top and at the bottom of a segmented list, which have its corners.
struct ExpressiveListEnds: Equatable {
    var first: Namespace.ID?
    var last: Namespace.ID?
}

/// An item, and what there is to tell where in the list it is.
struct ExpressiveListPlace {
    let id: Namespace.ID
    /// From the outside in, for an item that is inside another.
    var path: [Step]

    enum Step {
        case bounds(Anchor<CGRect>)
        /// For things that move over one another, which have an order all the same.
        case part(Int)
    }
}

/// Every item in a list, each of which adds itself. In no order to go by: SwiftUI hands preferences
/// over in the order it draws the views, so one that is raised comes last.
///
/// What came of it goes back through the environment. `Group(subviews:)` would count them from
/// outside, but leave nothing to tell them with: a subview keeps the environment it was made in.
struct ExpressiveListItemsKey: PreferenceKey {
    static var defaultValue: [ExpressiveListPlace] { [] }

    static func reduce(value: inout [ExpressiveListPlace], nextValue: () -> [ExpressiveListPlace]) {
        value += nextValue()
    }
}

/// The same from the top to the bottom.
private struct ExpressiveListOrderKey: PreferenceKey {
    static let defaultValue: [Namespace.ID] = []

    static func reduce(value: inout [Namespace.ID], nextValue: () -> [Namespace.ID]) {
        value += nextValue()
    }
}

private struct ExpressiveListEndsKey: EnvironmentKey { static let defaultValue: ExpressiveListEnds? = nil }

extension EnvironmentValues {
    var expressiveListEnds: ExpressiveListEnds? {
        get { self[ExpressiveListEndsKey.self] }
        set { self[ExpressiveListEndsKey.self] = newValue }
    }
}

private extension View {
    func expressiveListEnds(_ ends: ExpressiveListEnds) -> some View {
        environment(\.expressiveListEnds, ends)
    }

    /// Calls `action` with the items in this view, from the top, whenever they are others.
    func onExpressiveListItems(_ action: @escaping ([Namespace.ID]) -> Void) -> some View {
        backgroundPreferenceValue(ExpressiveListItemsKey.self) { items in
            GeometryReader { proxy in
                let places = items.map { item in
                    (item.id, item.path.map { step -> CGFloat in
                        switch step {
                        case .bounds(let anchor): return proxy[anchor].minY
                        case .part(let part): return CGFloat(part)
                        }
                    })
                }
                Color.clear.preference(
                    key: ExpressiveListOrderKey.self,
                    value: places.sorted { $0.1.lexicographicallyPrecedes($1.1) }.map(\.0)
                )
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .onPreferenceChange(ExpressiveListOrderKey.self, perform: action)
        // Not for a list around this one, which has an order of its own.
        .transformPreference(ExpressiveListOrderKey.self) { $0 = [] }
    }

    func expressiveListPart(_ part: Int) -> some View {
        transformPreference(ExpressiveListItemsKey.self) { items in
            for item in items.indices { items[item].path.insert(.part(part), at: 0) }
        }
    }
}

// MARK: - Opening

/// `expandVertically` and `shrinkVertically`: the content takes up more and more of its own height,
/// and is uncovered from its bottom edge, so it seems to slide out from under what is above it.
///
/// Not a transition. A view that is being removed has already given up its room, so whatever is
/// below would be in its new place before the rows were gone. This keeps the content, and its height
/// for every frame, until the spring has come to rest.
private struct ExpressiveVerticalReveal<Content: View>: View, Animatable {
    let isShown: Bool
    var progress: CGFloat
    @ViewBuilder let content: Content

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        ExpressivePartialHeight(progress: progress) {
            // Exactly nought is the end of the spring, which passes it on the way.
            if isShown || progress != 0 {
                content.transition(.identity)
            }
        }
        .clipped()
        // Rows on their way out stop counting as the list's at once.
        .transformPreference(ExpressiveListItemsKey.self) { if !isShown { $0 = [] } }
        .allowsHitTesting(isShown)
        // As a container. Otherwise saying that it is not hidden makes a nameless element of it.
        .accessibilityElement(children: .contain)
        .expressiveAccessibilityHidden(!isShown)
    }
}

/// Offers its content all the height it wants, takes up `progress` of it, and keeps the bottom edges
/// together.
private struct ExpressivePartialHeight: Layout {
    let progress: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        // As wide with nothing in it as with everything, or it would open sideways too.
        guard let size = subviews.first?.sizeThatFits(proposal) else {
            return CGSize(width: proposal.width ?? 0, height: 0)
        }
        return CGSize(width: size.width, height: max(size.height * progress, 0))
    }

    func placeSubviews(
        in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) {
        subviews.first?.place(
            at: CGPoint(x: bounds.minX, y: bounds.maxY), anchor: .bottomLeading,
            proposal: ProposedViewSize(width: bounds.width, height: nil)
        )
    }
}
