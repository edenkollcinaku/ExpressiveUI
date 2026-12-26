import SwiftUI

/// Grows a view's width out of nothing without squeezing what is in it: the content is laid out at
/// its full size throughout, against one edge, and the frame around it opens. Whoever uses it clips.
///
/// Compose spells this `Modifier.layout { layout(width * progress) { place(…) } }`. Scaling instead
/// would squash the text and flatten the round ends.
struct ExpressiveRevealLayout: Layout {
    /// 0 closed, 1 open, and past 1 while a spring settles, when the frame is wider than its content.
    let progress: CGFloat
    /// The edge that stays put.
    let from: HorizontalAlignment

    init(progress: CGFloat, from: HorizontalAlignment) {
        self.progress = progress
        self.from = from
    }

    func makeCache(subviews: Subviews) -> ExpressiveOfferedWidth { ExpressiveOfferedWidth() }
    func updateCache(_ cache: inout ExpressiveOfferedWidth, subviews: Subviews) {}

    func sizeThatFits(
        proposal: ProposedViewSize, subviews: Subviews, cache: inout ExpressiveOfferedWidth
    ) -> CGSize {
        guard let content = subviews.first?.sizeThatFits(inner(proposal, &cache)) else { return .zero }
        return CGSize(width: content.width * max(progress, 0), height: content.height)
    }

    func placeSubviews(
        in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ExpressiveOfferedWidth
    ) {
        guard let content = subviews.first else { return }
        let inner = inner(proposal, &cache)
        let width = content.sizeThatFits(inner).width
        content.place(
            at: CGPoint(x: bounds.minX + (bounds.width - width) * from.fraction, y: bounds.midY),
            anchor: .leading, proposal: inner
        )
    }

    private func inner(_ proposal: ProposedViewSize, _ offered: inout ExpressiveOfferedWidth) -> ProposedViewSize {
        ProposedViewSize(width: offered.resolve(proposal.width, isResting: progress == 1), height: nil)
    }
}

/// How much width there is for something whose own width is changing.
///
/// A stack measures a view with the room there is and then places it with the size it answered. A
/// view that is on its way to nothing is so offered less in every frame, and a text in it would wrap
/// to fit. While it moves, the most it has been offered is the room there is.
struct ExpressiveOfferedWidth: Equatable {
    private var most: CGFloat?

    mutating func resolve(_ proposal: CGFloat?, isResting: Bool) -> CGFloat? {
        // Nil and infinity ask for the ideal size, and say nothing about the room.
        guard let proposal, proposal.isFinite else { return proposal }
        if isResting {
            most = proposal
        } else {
            most = max(most ?? proposal, proposal)
        }
        return most
    }
}

extension LayoutSubview {
    /// The size of a text as Compose has it: as wide as it would like to be, or as wide as it can be,
    /// even where wrapping leaves all of its lines shorter than that.
    func expressiveTextSize(_ proposal: ProposedViewSize) -> CGSize {
        let size = sizeThatFits(proposal)
        let ideal = sizeThatFits(.unspecified).width
        return CGSize(width: min(ideal, max(proposal.width ?? ideal, size.width)), height: size.height)
    }
}
