import SwiftUI

/// The content an `items` initialiser builds.
///
/// Spelled out because a `Layout` has to see the buttons as its own subviews to place them: wrapped
/// in a view of their own they would arrive as a single child and the arrangement would have nothing
/// to arrange. So the `ForEach` is the content type rather than something hidden behind it.
public typealias ExpressiveToolbarItemContent =
    ForEach<[(offset: Int, element: ExpressiveToolbarItem)], Int, ExpressiveToolbarButton>

/// Material 3's docked toolbar: a bar of actions across the bottom edge of a screen.
///
/// ```swift
/// content
///     .safeAreaInset(edge: .bottom, spacing: 0) {
///         ExpressiveDockedToolbar(items: [
///             .init(systemImage: "arrow.uturn.backward", label: "Undo") { undo() },
///             .init(systemImage: "arrow.uturn.forward", label: "Redo") { redo() },
///             .init(systemImage: "textformat", label: "Format", isSelected: formatting) { format() },
///             .init(systemImage: "square.and.arrow.up", label: "Share") { share() }
///         ])
///     }
/// ```
///
/// This is Compose's `FlexibleBottomAppBar` — flexible because it gave the old 80pt bottom app bar
/// two things it did not have: a say in how the content is spread, and a container that is 64pt
/// rather than 80. `DockedToolbarTokens` is where it reads both from.
///
/// Where a navigation bar carries destinations, a toolbar carries *actions* on whatever the screen
/// is already showing. The two are the same shape and the same place, which is why a screen has one
/// or the other and never both.
///
/// The docked version is for actions that should always be reachable. Use ``ExpressiveFloatingToolbar``
/// when they belong to the content rather than to the screen, and should get out of the way.
///
/// Like the navigation bar, the bar measures its own height and paints on past it into the bottom
/// safe area, so the home indicator sits on the toolbar rather than on the page behind it. That is
/// Compose's `windowInsets` parameter; here it needs nothing at the call site.
public struct ExpressiveDockedToolbar<Content: View>: View {
    @Environment(\.expressiveColors) private var colors

    private let arrangement: ExpressiveToolbarArrangement
    private let content: Content

    /// - Parameters:
    ///   - arrangement: How the items are spread. See ``ExpressiveToolbarArrangement``.
    ///   - content: The actions. ``ExpressiveToolbarButton`` is the one to reach for; anything else
    ///     is laid out by the same arrangement, so a divider or a label works here too.
    public init(
        arrangement: ExpressiveToolbarArrangement = .spaceBetween,
        @ViewBuilder content: () -> Content
    ) {
        self.arrangement = arrangement
        self.content = content()
    }

    public var body: some View {
        DockedRow(arrangement: arrangement) {
            content
        }
        .frame(height: ExpressiveToolbarMetrics.dockedHeight)
        .frame(maxWidth: .infinity)
        // The docked bar has one colour set: `DockedToolbarTokens` names shapes and spacings only,
        // and `FlexibleBottomAppBar` takes its container from `BottomAppBarDefaults.containerColor`,
        // which is `surfaceContainer`. The standard / vibrant pair is the floating toolbar's.
        .environment(\.expressiveToolbarVariant, .standard)
        .background {
            // `BottomAppBarDefaults.ContainerElevation` is 0 — set to 0 outright in the defaults,
            // overriding the token's level 2 — so the bar is raised by colour alone and casts no
            // shadow. Which is the right answer anyway: a shadow along the bottom edge of the
            // screen has nothing to fall on.
            //
            // The fill is the only part that reaches into the safe area; the actions stay in the
            // 64pt the bar measures.
            Rectangle()
                .fill(colors.surfaceContainer)
                .ignoresSafeArea(edges: .bottom)
        }
    }
}

public extension ExpressiveDockedToolbar where Content == ExpressiveToolbarItemContent {
    /// The same bar, built from a list of actions.
    ///
    /// - Parameters:
    ///   - items: The actions, in reading order.
    ///   - arrangement: How they are spread. See ``ExpressiveToolbarArrangement``.
    init(
        items: [ExpressiveToolbarItem],
        arrangement: ExpressiveToolbarArrangement = .spaceBetween
    ) {
        self.init(arrangement: arrangement) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                ExpressiveToolbarButton(item: item)
            }
        }
    }
}

/// Places a docked toolbar's items under one of Compose's two `Arrangement`s.
///
/// A `Layout` rather than an `HStack` with spacers interleaved, because the content is a view
/// builder: there is no way to reach between somebody else's views and insert anything. The layout
/// also keeps the two arrangements in one place — see ``ExpressiveToolbarRowGeometry``, which is
/// where the arithmetic lives and where it is tested.
private struct DockedRow: Layout {
    let arrangement: ExpressiveToolbarArrangement

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let widths = subviews.map { $0.sizeThatFits(.unspecified).width }
        let ideal = widths.reduce(0, +)
            + ExpressiveToolbarMetrics.dockedHorizontalPadding * 2
            + ExpressiveToolbarMetrics.dockedFixedSpacing * CGFloat(max(widths.count - 1, 0))
        return CGSize(
            // Takes the width it is offered — the bar spans the screen — and falls back to the
            // width its own items want when it is asked to size itself freely.
            width: proposal.width ?? ideal,
            height: ExpressiveToolbarMetrics.dockedHeight
        )
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let offsets = ExpressiveToolbarRowGeometry.offsets(
            for: sizes.map(\.width),
            in: bounds.width,
            arrangement: arrangement
        )
        for (index, subview) in subviews.enumerated() {
            let size = sizes[index]
            subview.place(
                at: CGPoint(x: bounds.minX + offsets[index], y: bounds.midY - size.height / 2),
                proposal: ProposedViewSize(size)
            )
        }
    }
}
