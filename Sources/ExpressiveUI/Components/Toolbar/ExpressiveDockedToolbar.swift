import SwiftUI

/// Material 3's docked toolbar: a bar of actions across the bottom of a screen. Compose's
/// `FlexibleBottomAppBar`.
///
/// ```swift
/// content
///     .safeAreaInset(edge: .bottom, spacing: 0) {
///         ExpressiveDockedToolbar(items: [
///             .init(systemImage: "arrow.uturn.backward", label: "Undo") { undo() },
///             .init(systemImage: "arrow.uturn.forward", label: "Redo") { redo() },
///             .init(systemImage: "plus", label: "Insert", variant: .filled, length: 56) { insert() },
///             .init(systemImage: "bold", label: "Bold", isOn: $isBold),
///             .init(systemImage: "square.and.arrow.up", label: "Share") { share() }
///         ])
///     }
/// ```
///
/// A navigation bar carries destinations, and a toolbar what can be done with what the screen is
/// showing. A screen has one or the other.
///
/// The bar is 64 high and paints on into the safe area below it and to its sides, so the home
/// indicator lies on the bar.
public struct ExpressiveDockedToolbar<Content: View>: View {
    @Environment(\.expressiveColors) private var theme

    private let arrangement: ExpressiveToolbarArrangement
    private let variant: ExpressiveToolbarVariant
    private let colors: ExpressiveToolbarColors
    private let expandedHeight: CGFloat
    private let contentPadding: EdgeInsets
    private let scrollBehavior: ExpressiveToolbarScrollBehavior?
    private let content: Content

    /// - Parameters:
    ///   - arrangement: How the content is spread across the bar.
    ///   - variant: Which set of colours it is painted with.
    ///   - colors: Replaces some or all of them.
    ///   - expandedHeight: Nil is 64. The safe area comes on top of it.
    ///   - contentPadding: Nil is 16 at both ends.
    ///   - scrollBehavior: Takes the bar off the screen as the content scrolls. The scroll view needs it
    ///     too, in `expressiveScrollBehavior`.
    ///   - content: The actions, usually ``ExpressiveToolbarButton``s. Each is laid out by itself, so
    ///     wrap what belongs together in a stack.
    public init(
        arrangement: ExpressiveToolbarArrangement = .spaceBetween,
        variant: ExpressiveToolbarVariant = .standard,
        colors: ExpressiveToolbarColors = ExpressiveToolbarColors(),
        expandedHeight: CGFloat? = nil,
        contentPadding: EdgeInsets? = nil,
        scrollBehavior: ExpressiveToolbarScrollBehavior? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.arrangement = arrangement
        self.variant = variant
        self.colors = colors
        self.expandedHeight = expandedHeight.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
            ?? ExpressiveToolbarMetrics.dockedHeight
        self.contentPadding = contentPadding ?? ExpressiveToolbarMetrics.dockedPadding
        self.scrollBehavior = scrollBehavior
        self.content = content()
    }

    public var body: some View {
        if let scrollBehavior {
            ExpressiveDockedToolbarExit(behavior: scrollBehavior, height: expandedHeight) { bar(height: $0) }
        } else {
            bar(height: expandedHeight)
        }
    }

    private func bar(height: CGFloat) -> some View {
        let palette = ExpressiveToolbarPalette(variant, overriding: colors, in: theme)
        return ExpressiveDockedToolbarRow(arrangement: arrangement, padding: contentPadding) { content }
            .frame(height: expandedHeight)
            .frame(height: height, alignment: .top)
            .environment(\.expressiveToolbarAxis, .horizontal)
            .expressiveContentColor(palette.content)
            .background {
                // `BottomAppBarDefaults.ContainerElevation` is 0: no shadow.
                palette.container
                    .ignoresSafeArea(edges: [.horizontal, .bottom])
                    // A `Surface` keeps the touches that land on it from the page behind it.
                    .contentShape(Rectangle())
                    .onTapGesture {}
                    .accessibilityHidden(true)
            }
            .accessibilityElement(children: .contain)
    }
}

public extension ExpressiveDockedToolbar where Content == ExpressiveToolbarItemContent {
    /// The same bar, built from a list of actions. The ones it has no room for go in a menu behind
    /// three dots.
    ///
    /// - Parameter maxItemCount: The most places there are, however wide the bar is.
    init(
        items: [ExpressiveToolbarItem],
        arrangement: ExpressiveToolbarArrangement = .spaceBetween,
        variant: ExpressiveToolbarVariant = .standard,
        colors: ExpressiveToolbarColors = ExpressiveToolbarColors(),
        expandedHeight: CGFloat? = nil,
        contentPadding: EdgeInsets? = nil,
        scrollBehavior: ExpressiveToolbarScrollBehavior? = nil,
        maxItemCount: Int = .max
    ) {
        self.init(
            arrangement: arrangement, variant: variant, colors: colors,
            expandedHeight: expandedHeight, contentPadding: contentPadding, scrollBehavior: scrollBehavior
        ) {
            ExpressiveToolbarItemContent(items: items, maxItemCount: maxItemCount, arrangement: arrangement)
        }
    }
}

/// Spreads a docked toolbar's content. See ``ExpressiveToolbarRowGeometry``.
private struct ExpressiveDockedToolbarRow: Layout {
    let arrangement: ExpressiveToolbarArrangement
    let padding: EdgeInsets

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = measured(proposal, subviews).map(\.size)
        // As wide as the screen, or as its content if nobody says how wide that is.
        let ideal = sizes.reduce(padding.leading + padding.trailing) { $0 + $1.width }
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? ideal
        return CGSize(width: width, height: (sizes.map(\.height).max() ?? 0) + padding.top + padding.bottom)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let measured = measured(ProposedViewSize(bounds.size), subviews)
        let offsets = ExpressiveToolbarRowGeometry.offsets(
            for: measured.map(\.size.width), in: bounds.width, arrangement: arrangement,
            leading: padding.leading, trailing: padding.trailing
        )
        let middle = (bounds.minY + padding.top + bounds.maxY - padding.bottom) / 2
        for (subview, (item, offset)) in zip(subviews, zip(measured, offsets)) {
            subview.place(at: CGPoint(x: bounds.minX + offset, y: middle), anchor: .leading, proposal: item.offer)
        }
    }

    /// Each is offered what the ones before it have left, as in Compose's `Row`.
    private func measured(
        _ proposal: ProposedViewSize, _ subviews: Subviews
    ) -> [(offer: ProposedViewSize, size: CGSize)] {
        var remaining = proposal.width.map { max($0 - padding.leading - padding.trailing, 0) }
        let height = proposal.height.map { max($0 - padding.top - padding.bottom, 0) }
        return subviews.map { subview in
            let offer = ProposedViewSize(width: remaining, height: height)
            let size = subview.sizeThatFits(offer)
            remaining = remaining.map { max($0 - size.width, 0) }
            return (offer, size)
        }
    }
}
