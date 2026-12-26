import SwiftUI

// Ported from `TopAppBarMeasurePolicy` in AppBar.kt of `androidx.compose.material3`.

enum ExpressiveTopAppBarMetrics {
    /// `AppBarSmallTokens.ContainerHeight`, which is also what a bar of two rows collapses to.
    static let smallHeight: CGFloat = 64
    /// `TopAppBarHorizontalPadding`.
    static let horizontalPadding: CGFloat = 4
    /// `TopAppBarTitleInset`: where the title starts without a navigation icon.
    static let titleInset: CGFloat = 16 - horizontalPadding
}

/// Where the parts of one row of a top app bar go: the navigation icon, the title and the actions.
/// Left to right, since SwiftUI mirrors it.
struct ExpressiveTopAppBarGeometry: Equatable {
    /// How far the title is kept from the bottom of its row.
    enum Arrangement: Equatable {
        case center
        /// The distance is from the title's last baseline.
        case bottom(CGFloat)
    }

    var width: CGFloat
    /// What the row is tall when it is whole and the title fits.
    var height: CGFloat
    /// How much of that has been taken from it: `heightOffset`, negative.
    var heightOffset: CGFloat = 0
    var padding = EdgeInsets()
    var navigationIcon = CGSize.zero
    var actions = CGSize.zero

    /// Where the title starts, at the earliest.
    private var start: CGFloat { max(ExpressiveTopAppBarMetrics.titleInset, navigationIcon.width) }

    /// What the title may be wide.
    var titleWidth: CGFloat { max(width - start - actions.width - padding.leading - padding.trailing, 0) }

    /// A title of several lines makes the row taller.
    func fullHeight(title: CGSize) -> CGFloat { max(height, title.height) + padding.top + padding.bottom }

    func currentHeight(title: CGSize) -> CGFloat { max(fullHeight(title: title) + heightOffset, 0) }

    private func middle(title: CGSize) -> CGFloat {
        (currentHeight(title: title) + padding.top - padding.bottom) / 2
    }

    /// The top left corner of each.
    func navigationIconOrigin(title: CGSize) -> CGPoint {
        CGPoint(x: padding.leading, y: middle(title: title) - navigationIcon.height / 2)
    }

    func actionsOrigin(title: CGSize) -> CGPoint {
        CGPoint(x: width - actions.width - padding.trailing, y: middle(title: title) - actions.height / 2)
    }

    /// - Parameters:
    ///   - lastBaseline: the title's, from its top.
    ///   - aligned: 0 for a title at the start, 0.5 for one in the middle of the bar, 1 for the end.
    func titleOrigin(
        title: CGSize, lastBaseline: CGFloat, aligned fraction: CGFloat, arrangement: Arrangement
    ) -> CGPoint {
        // In the middle of the whole bar, and out of it only as far as the icons push it.
        var x = (width - title.width) * fraction
        let end = width - actions.width
        if x < start {
            x = start + padding.leading
        } else if x + title.width > end {
            // Compose adds the leading padding here too, which puts the title over the actions.
            x = end - title.width - padding.trailing
        }

        guard case let .bottom(distance) = arrangement else {
            return CGPoint(x: x, y: middle(title: title) - title.height / 2)
        }
        let bottom = currentHeight(title: title) + padding.top - padding.bottom
        guard distance > 0 else { return CGPoint(x: x, y: bottom - title.height) }
        // With no room for the title and the distance under it, the distance gives way.
        let below = distance - (title.height - lastBaseline)
        let excess = max(below + title.height - fullHeight(title: title), 0)
        return CGPoint(x: x, y: bottom - title.height - max(below - excess, 0))
    }
}

/// One row of a top app bar. Its views are the navigation icon, the title and the actions, and one that is
/// given the height of the whole row, for a bar that collapses.
struct ExpressiveTopAppBarRow: Layout {
    var height: CGFloat
    var heightOffset: CGFloat = 0
    var padding = EdgeInsets()
    var alignment: HorizontalAlignment
    var arrangement: ExpressiveTopAppBarGeometry.Arrangement

    private struct Measured {
        var geometry: ExpressiveTopAppBarGeometry
        var title: ViewDimensions
        var titleOffer: ProposedViewSize
        var titleSize: CGSize { CGSize(width: title.width, height: title.height) }
    }

    /// The icons first, and the title gets what they leave.
    private func measure(_ width: CGFloat, _ subviews: Subviews) -> Measured {
        let offer = ProposedViewSize(width: width, height: nil)
        var geometry = ExpressiveTopAppBarGeometry(
            width: width, height: height, heightOffset: heightOffset, padding: padding
        )
        geometry.navigationIcon = subviews[0].sizeThatFits(offer)
        geometry.actions = subviews[2].sizeThatFits(offer)
        let titleOffer = ProposedViewSize(width: geometry.titleWidth, height: nil)
        return Measured(geometry: geometry, title: subviews[1].dimensions(in: titleOffer), titleOffer: titleOffer)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.count >= 3 else { return .zero }
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? idealWidth(subviews)
        let measured = measure(width, subviews)
        return CGSize(width: width, height: measured.geometry.currentHeight(title: measured.titleSize))
    }

    private func idealWidth(_ subviews: Subviews) -> CGFloat {
        subviews.prefix(3).reduce(padding.leading + padding.trailing) { $0 + $1.sizeThatFits(.unspecified).width }
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count >= 3 else { return }
        let measured = measure(bounds.width, subviews)
        let (geometry, title) = (measured.geometry, measured.titleSize)
        func place(_ index: Int, at origin: CGPoint, _ offer: ProposedViewSize) {
            subviews[index].place(at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y), proposal: offer)
        }
        let offer = ProposedViewSize(width: bounds.width, height: nil)
        place(0, at: geometry.navigationIconOrigin(title: title), offer)
        place(1, at: geometry.titleOrigin(
            // A title that is not a text has none, and is kept from the bottom by nothing.
            title: title, lastBaseline: measured.title[explicit: .lastTextBaseline] ?? 0,
            aligned: alignment == .leading ? 0 : alignment == .trailing ? 1 : 0.5, arrangement: arrangement
        ), measured.titleOffer)
        place(2, at: geometry.actionsOrigin(title: title), offer)
        if subviews.count > 3 {
            place(3, at: .zero, ProposedViewSize(width: 0, height: geometry.fullHeight(title: title)))
        }
    }
}
