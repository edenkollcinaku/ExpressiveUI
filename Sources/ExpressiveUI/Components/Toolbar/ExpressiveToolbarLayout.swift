import SwiftUI

// Ported from the layouts in `androidx.compose.material3`'s FloatingToolbar.kt, which lays a
// horizontal toolbar and a vertical one out in two sets of code. Here the axis is a value.

private struct ExpressiveToolbarAxisKey: EnvironmentKey {
    static let defaultValue: Axis = .horizontal
}

extension EnvironmentValues {
    /// Which way the toolbar around a button runs.
    var expressiveToolbarAxis: Axis {
        get { self[ExpressiveToolbarAxisKey.self] }
        set { self[ExpressiveToolbarAxisKey.self] = newValue }
    }
}

/// What a button leaves free of its touch target on each side. Compose's
/// `MinimumInteractiveLeftAlignmentLine` and `MinimumInteractiveTopAlignmentLine`.
struct ExpressiveInteractiveInset: LayoutValueKey {
    static let defaultValue: CGSize? = nil
}

/// Compose's `Row` and `Column`: one view after the other, each offered what the ones before it have
/// left. A stack of SwiftUI's shares the space out first, and a row that moves what does not fit into
/// a menu would do that with room to spare.
struct ExpressiveToolbarStack: Layout {
    let axis: Axis
    /// `minimumInteractiveBalancedPadding`: how much of the space above and below the first button,
    /// which is part of its touch target, there is to be before and after it as well.
    var balance: CGFloat = 0

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = measured(proposal, subviews).map(\.size)
        let extra = extra(sizes, subviews)
        return axis.size(sizes.reduce(0) { $0 + axis.main($1) } + extra.main, breadth(sizes) + extra.cross)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let measured = measured(proposal, subviews)
        var offset = extra(measured.map(\.size), subviews).main / 2
        for (subview, (offer, size)) in zip(subviews, measured) {
            subview.place(
                at: axis.point(offset, (axis.cross(bounds.size) - axis.cross(size)) / 2, in: bounds), proposal: offer
            )
            offset += axis.main(size)
        }
    }

    private func measured(
        _ proposal: ProposedViewSize, _ subviews: Subviews
    ) -> [(offer: ProposedViewSize, size: CGSize)] {
        var remaining = axis.main(proposal)
        return subviews.map { subview in
            let offer = axis.proposal(remaining, axis.cross(proposal))
            let size = subview.sizeThatFits(offer)
            remaining = remaining.map { max($0 - axis.main(size), 0) }
            return (offer, size)
        }
    }

    private func breadth(_ sizes: [CGSize]) -> CGFloat { sizes.map(axis.cross).max() ?? 0 }

    /// Compose measures to the first button wherever it is. After a text it finds the length of the text
    /// free, and adds that much above and below. Here only a button at the very start counts.
    private func extra(_ sizes: [CGSize], _ subviews: Subviews) -> (main: CGFloat, cross: CGFloat) {
        guard balance != 0, let first = subviews.first?[ExpressiveInteractiveInset.self] else { return (0, 0) }
        let breadth = breadth(sizes)
        let cross = zip(subviews, sizes).compactMap { subview, size in
            subview[ExpressiveInteractiveInset.self].map { (breadth - axis.cross(size)) / 2 + axis.cross($0) }
        }.min() ?? 0
        let missing = (cross - axis.main(first)) * 2 * balance
        return (max(missing, 0), max(-missing, 0))
    }
}

/// The content of a floating toolbar without a FAB: what comes and goes on either side, and what
/// always shows between the two.
struct ExpressiveToolbarSidesLayout: Layout {
    let axis: Axis
    /// How far the sides are open. Past 1 while the spring settles, and then there is space beside them.
    let progress: CGFloat
    /// Whether they are open, or on the way.
    let isExpanded: Bool
    /// Which end of a side stays put, the leading one first.
    let isPinnedToEnd: (Bool, Bool)

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let parts = parts(proposal, subviews)
        // Never longer than there is room for, like a `Row`. What is over is cut off at the end.
        let length = min(parts.reduce(0) { $0 + $1.length }, axis.main(proposal) ?? .infinity)
        return axis.size(length, parts.map { axis.cross($0.full) }.max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var offset: CGFloat = 0
        for (subview, part) in zip(subviews, parts(proposal, subviews)) {
            let overhang = part.isPinnedToEnd ? part.length - axis.main(part.full) : 0
            subview.place(
                at: axis.point(offset + overhang, (axis.cross(bounds.size) - axis.cross(part.full)) / 2, in: bounds),
                proposal: part.offer
            )
            offset += part.length
        }
    }

    private struct Part {
        let offer: ProposedViewSize
        let full: CGSize
        let length: CGFloat
        let isPinnedToEnd: Bool
    }

    private func parts(_ proposal: ProposedViewSize, _ subviews: Subviews) -> [Part] {
        var remaining = axis.main(proposal)
        return subviews.enumerated().map { index, subview in
            let offer = axis.proposal(remaining, axis.cross(proposal))
            let full = subview.sizeThatFits(offer)
            let isSide = index != 1
            // What is left for the others is counted from where the sides are going, so that a row that
            // moves items into a menu does it once and not on the way.
            let taken = isSide && !isExpanded ? 0 : axis.main(full)
            remaining = remaining.map { max($0 - taken, 0) }
            return Part(
                offer: offer, full: full, length: axis.main(full) * (isSide ? max(progress, 0) : 1),
                isPinnedToEnd: index == 0 ? isPinnedToEnd.0 : index == 2 && isPinnedToEnd.1
            )
        }
    }
}

/// Which way the sides of a toolbar set off.
///
/// They are held by one end on the way in and by the other on the way out. Sides that turn round half
/// way keep the end they are held by, or their actions would jump across. Compose's `currentAlignment`.
final class ExpressiveToolbarTurn {
    private(set) var isOpening = true
    /// Where the sides were last drawn.
    var progress: CGFloat = 0
    private var isExpanded: Bool?

    func head(for isExpanded: Bool) {
        guard isExpanded != self.isExpanded else { return }
        let isAtRest = self.isExpanded.map { progress == ($0 ? 1 : 0) } ?? true
        if isAtRest { isOpening = isExpanded }
        self.isExpanded = isExpanded
    }
}

/// What there is to be seen of a side that is coming or going: a share of it, from one end.
struct ExpressiveToolbarShare: Shape {
    let axis: Axis
    let share: CGFloat
    /// Whether that end is the right or the bottom one.
    let isAtMax: Bool

    @available(iOS 17.0, macOS 14.0, *)
    var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }

    func path(in rect: CGRect) -> Path {
        let gone = axis.size(axis.main(rect.size) * (1 - min(max(share, 0), 1)), 0)
        return Path(
            CGRect(
                x: rect.minX + (isAtMax ? gone.width : 0), y: rect.minY + (isAtMax ? gone.height : 0),
                width: rect.width - gone.width, height: rect.height - gone.height
            )
        )
    }
}

/// A window on a view, no longer than it. Whoever uses it clips.
struct ExpressiveToolbarWindow: Layout {
    let axis: Axis
    /// Whether what is in it keeps its own length, from the window's start on, or is as long as the
    /// window.
    let keepsLength: Bool

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let ideal = subviews.first?.sizeThatFits(ideal(proposal)) ?? .zero
        return axis.size(min(axis.main(proposal) ?? .infinity, axis.main(ideal)), axis.cross(ideal))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(
            at: axis.point(0, axis.cross(bounds.size) / 2, in: bounds),
            anchor: axis == .horizontal ? .leading : .top,
            proposal: keepsLength ? ideal(proposal) : axis.proposal(axis.main(bounds.size), axis.cross(proposal))
        )
    }

    private func ideal(_ proposal: ProposedViewSize) -> ProposedViewSize { axis.proposal(nil, axis.cross(proposal)) }
}

/// A floating toolbar and its FAB. `HorizontalFloatingToolbarWithFabLayout` and
/// `VerticalFloatingToolbarWithFabLayout`. See ``ExpressiveToolbarFABGeometry``.
///
/// The third subview is given a point of size when there is no room for all of the toolbar.
struct ExpressiveToolbarFABLayout: Layout {
    let axis: Axis
    /// How far the toolbar is out. Past 1 and below 0 while the spring settles.
    let progress: CGFloat
    let position: ExpressiveToolbarFABPosition

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let toolbar = toolbar(proposal, subviews)
        return axis.size(ExpressiveToolbarFABGeometry.length(toolbar: toolbar.length), toolbar.breadth)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 3 else { return }
        let toolbar = toolbar(proposal, subviews)
        let middle = axis.cross(bounds.size) / 2
        let anchor: UnitPoint = axis == .horizontal ? .leading : .top

        let length = ExpressiveToolbarFABGeometry.toolbarLength(toolbar: toolbar.length, progress: progress)
        let toolbarOffset = ExpressiveToolbarFABGeometry.toolbarOffset(
            toolbar: toolbar.length, length: length, position: position
        )
        subviews[0].place(
            at: axis.point(toolbarOffset, middle, in: bounds), anchor: anchor,
            proposal: axis.proposal(length, axis.cross(proposal))
        )

        let side = ExpressiveToolbarFABGeometry.fabSize(progress: progress)
        let fabOffset = ExpressiveToolbarFABGeometry.fabOffset(
            toolbar: toolbar.length, fabSize: side, position: position
        )
        subviews[1].place(
            at: axis.point(fabOffset, middle, in: bounds), anchor: anchor,
            proposal: ProposedViewSize(width: side, height: side)
        )

        let isCut = toolbar.ideal > toolbar.length + 0.5
        subviews[2].place(at: bounds.origin, proposal: ProposedViewSize(width: isCut ? 1 : 0, height: 0))
    }

    /// The toolbar when it is open. Compose gives it the whole width, and with a long one the FAB ends up
    /// off the screen.
    private func toolbar(
        _ proposal: ProposedViewSize, _ subviews: Subviews
    ) -> (length: CGFloat, ideal: CGFloat, breadth: CGFloat) {
        let ideal = subviews.first?.sizeThatFits(axis.proposal(nil, axis.cross(proposal))) ?? .zero
        let longest = axis.main(proposal).map(ExpressiveToolbarFABGeometry.longestToolbar) ?? .infinity
        return (
            min(axis.main(ideal), longest), axis.main(ideal),
            max(axis.cross(ideal), ExpressiveToolbarMetrics.fabCollapsedSize)
        )
    }
}
