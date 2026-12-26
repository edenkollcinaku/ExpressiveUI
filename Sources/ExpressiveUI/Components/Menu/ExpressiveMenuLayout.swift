import SwiftUI

private struct ExpressiveMenuMaxHeightKey: EnvironmentKey {
    static let defaultValue: CGFloat? = nil
}

private struct ExpressiveMenuWidthKey: EnvironmentKey {
    static let defaultValue: CGFloat? = nil
}

extension EnvironmentValues {
    /// The height a menu starts to scroll at. Nil for a menu drawn in a page, which is as tall as it
    /// is and leaves scrolling to the page.
    var expressiveMenuMaxHeight: CGFloat? {
        get { self[ExpressiveMenuMaxHeightKey.self] }
        set { self[ExpressiveMenuMaxHeightKey.self] = newValue }
    }

    /// The width of a menu that is not given one: that of the text field it opens from, if it opens
    /// from one.
    var expressiveMenuWidth: CGFloat? {
        get { self[ExpressiveMenuWidthKey.self] }
        set { self[ExpressiveMenuWidthKey.self] = newValue }
    }
}

/// Compose's `Column(Modifier.width(IntrinsicSize.Max))`: every child as wide as the widest of them
/// wants to be. A `VStack` lets each keep its own width.
struct ExpressiveMenuColumn: Layout {
    /// A width to take whatever the children want.
    var width: CGFloat?
    var spacing: CGFloat = 0
    /// Whether to take the width that is offered, as a group inside a menu does, rather than only
    /// what the children need of it.
    var fills = false

    private func width(for proposal: ProposedViewSize, _ subviews: Subviews) -> CGFloat {
        if let width, width.isFinite { return max(width, 0) }
        let offered = proposal.width.flatMap { $0.isFinite ? max($0, 0) : nil }
        if fills, let offered { return offered }
        let natural = subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        return min(natural, offered ?? natural)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = width(for: proposal, subviews)
        let heights = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
        return CGSize(
            width: width,
            height: heights.reduce(0, +) + spacing * CGFloat(max(subviews.count - 1, 0))
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let child = ProposedViewSize(width: bounds.width, height: nil)
        var y = bounds.minY
        for subview in subviews {
            subview.place(at: CGPoint(x: bounds.minX, y: y), proposal: child)
            y += subview.sizeThatFits(child).height + spacing
        }
    }
}

/// `sizeIn(minWidth = 112.dp, maxWidth = 280.dp)`, which in Compose only has a say while the menu is
/// finding out how wide to be. Once it knows, every item fills it.
struct ExpressiveMenuPreferredWidth: Layout {
    /// `DropdownMenuItemDefaultMinWidth` and `DropdownMenuItemDefaultMaxWidth`.
    static let range: ClosedRange<CGFloat> = 112...280

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let width: CGFloat
        if let offered = proposal.width, offered.isFinite {
            width = max(offered, 0)
        } else {
            let natural = child.sizeThatFits(.unspecified).width
            width = min(max(natural, Self.range.lowerBound), Self.range.upperBound)
        }
        return CGSize(
            width: width,
            height: child.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

/// Opens its content sideways from nothing, keeping hold of the trailing edge. Compose's
/// `expandHorizontally` and `shrinkHorizontally`.
struct ExpressiveMenuReveal: Layout {
    /// From 0 to 1. A spring takes it past either end: past 1 it opens a gap for a moment, and below
    /// 0 there is no width left to take.
    var amount: CGFloat

    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let size = subviews.first?.sizeThatFits(.unspecified) else { return .zero }
        // Asked how wide it would like to be, it answers as `AnimatedVisibility` does, with all of its
        // content until the last of it has gone. A menu is as wide as its widest item, and would
        // otherwise spring in and out along with the tick in that item.
        let amount = proposal.width == nil && amount != 0 ? 1 : max(amount, 0)
        return CGSize(width: size.width * amount, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(
            at: CGPoint(x: bounds.maxX, y: bounds.midY), anchor: .trailing, proposal: .unspecified
        )
    }
}

/// Scrolls its content when it is taller than the menu may be, and is not there at all when it is
/// not, so that a short menu is not made to wait and see whether a touch becomes a scroll.
struct ExpressiveMenuScroll<Content: View>: View {
    @Environment(\.expressiveMenuMaxHeight) private var maxHeight
    @Environment(\.expressiveMenuHighlight) private var highlight

    /// The part of the menu's height that stays put around the content.
    var reserved: CGFloat = 0
    /// Room at the sides for the content's shadows, which a scroll view would cut off.
    var shadowRoom: CGFloat = 0
    /// The item to have in view from the start.
    var initialItem: Int?
    /// Called for as long as the content is moving.
    var onScroll: () -> Void = {}
    @ViewBuilder var content: Content

    var body: some View {
        if let maxHeight {
            ExpressiveMenuHeightLimit(height: max(maxHeight - reserved, 0)) {
                ViewThatFits(in: .vertical) {
                    content
                    scroller
                }
                // A menu inside the content is not to scroll by itself as well.
                .environment(\.expressiveMenuMaxHeight, nil)
            }
        } else {
            content
        }
    }

    private static var space: String { "ExpressiveMenuScroll" }

    private var scroller: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                content
                    .padding(.horizontal, shadowRoom)
                    .background(
                        GeometryReader { proxy in
                            Color.clear.onChange(of: proxy.frame(in: .named(Self.space)).minY) { _ in onScroll() }
                        }
                    )
            }
            .coordinateSpace(name: Self.space)
            // A scroll view that reaches the safe area carries on under it, which would put the items
            // behind the clock. Android's popup ends at the bars.
            .clipped()
            .padding(.horizontal, -shadowRoom)
            .onAppear {
                if let initialItem { proxy.scrollTo(initialItem, anchor: .center) }
            }
            .onChange(of: highlight.item) { item in
                guard let item else { return }
                // `BringIntoViewSpec`'s own spring, a stiffness of 1500 with no bounce.
                withAnimation(.spring(response: 0.16, dampingFraction: 1)) { proxy.scrollTo(item) }
            }
        }
    }
}

/// Offers its content no more than `height`, also when nobody asked: the popup a menu is in measures
/// it by asking for its ideal size, and a scroll view's ideal is all of what is in it.
private struct ExpressiveMenuHeightLimit: Layout {
    var height: CGFloat

    private func limited(_ proposal: ProposedViewSize) -> ProposedViewSize {
        ProposedViewSize(width: proposal.width, height: min(proposal.height ?? height, height))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews.first?.sizeThatFits(limited(proposal)) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
