import SwiftUI

/// How a docked toolbar spreads its items across the bar. Compose takes any `Arrangement`, and these
/// are the four its samples use.
public enum ExpressiveToolbarArrangement: Sendable, Hashable, CaseIterable {
    /// The first item at one end, the last at the other, and the same space between any two.
    /// `BottomAppBarDefaults.FlexibleHorizontalArrangement`, which is the default.
    case spaceBetween
    /// The same space on both sides of every item, so half as much at the ends.
    case spaceAround
    /// The same space between any two items and at the ends.
    case spaceEvenly
    /// 32pt between the items and the group in the middle, for two or three that belong together.
    /// `BottomAppBarDefaults.FlexibleFixedHorizontalArrangement`. Where there is no room for 32 they
    /// move closer.
    case fixed
}

/// Which end of a floating toolbar its FAB is at.
public enum ExpressiveToolbarFABPosition: Sendable, Hashable, CaseIterable {
    /// Before the toolbar, or above a vertical one. `FloatingToolbarHorizontalFabPosition.Start` and
    /// `FloatingToolbarVerticalFabPosition.Top`.
    case leading
    /// After the toolbar, or below a vertical one. The default.
    case trailing
}

enum ExpressiveToolbarMetrics {
    /// `DockedToolbarTokens.ContainerHeight`.
    static let dockedHeight: CGFloat = 64
    /// `DockedToolbarTokens.ContainerLeadingSpace` and `ContainerTrailingSpace`.
    static let dockedPadding = EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16)
    /// `DockedToolbarTokens.ContainerMaxSpacing`.
    static let dockedFixedSpacing: CGFloat = 32

    /// `FloatingToolbarDefaults.ContainerSize`: the least a floating toolbar is across.
    static let floatingSize: CGFloat = 64
    /// `FloatingToolbarDefaults.ContentPadding`.
    static let floatingPadding = EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8)
    /// `FloatingToolbarDefaults.ScreenOffset`.
    static let floatingScreenOffset: CGFloat = 16

    /// `FloatingToolbarDefaults.FabSizeRange`: `FabBaselineTokens` beside the toolbar, and
    /// `FabMediumTokens` when there is only the FAB.
    static let fabExpandedSize: CGFloat = 56
    static let fabCollapsedSize: CGFloat = 80
    /// `FloatingToolbarDefaults.ToolbarToFabGap`.
    static let toolbarToFabGap: CGFloat = 8

    /// `SmallIconButtonTokens.ContainerHeight` and `IconSize`.
    static let buttonSize: CGFloat = 40
    static let iconSize: CGFloat = 24
}

/// Where a docked toolbar's items go.
enum ExpressiveToolbarRowGeometry {
    /// Each item's leading edge, measured from the bar's.
    static func offsets(
        for widths: [CGFloat],
        in width: CGFloat,
        arrangement: ExpressiveToolbarArrangement,
        leading: CGFloat = ExpressiveToolbarMetrics.dockedPadding.leading,
        trailing: CGFloat = ExpressiveToolbarMetrics.dockedPadding.trailing
    ) -> [CGFloat] {
        guard !widths.isEmpty else { return [] }
        let count = CGFloat(widths.count)
        // Nothing, rather than less than nothing: items that do not fit run off the far end, where in
        // Compose they lie on top of one another.
        let free = max(width - leading - trailing - widths.reduce(0, +), 0)

        let gap: CGFloat, start: CGFloat
        switch arrangement {
        case .spaceBetween: (gap, start) = (free / max(count - 1, 1), 0)
        case .spaceAround: (gap, start) = (free / count, free / count / 2)
        case .spaceEvenly: (gap, start) = (free / (count + 1), free / (count + 1))
        case .fixed:
            gap = min(ExpressiveToolbarMetrics.dockedFixedSpacing, free / max(count - 1, 1))
            start = (free - gap * (count - 1)) / 2
        }

        var x = leading + start
        return widths.map { width in
            defer { x += width + gap }
            return x
        }
    }
}

/// Where a floating toolbar and its FAB go while the one collapses into the other. Everything is
/// measured along the toolbar, so the same numbers serve a horizontal one and a vertical one.
///
/// The two together are always as long as they are with the toolbar open. That is what keeps the FAB
/// where it is: it stands at the end of a box that does not change.
enum ExpressiveToolbarFABGeometry {
    /// The FAB's side: 80 at 0, collapsed, and 56 at 1, expanded. Not held to that range, so that the
    /// FAB bounces with the spring.
    static func fabSize(progress: CGFloat) -> CGFloat {
        let (collapsed, expanded) = (ExpressiveToolbarMetrics.fabCollapsedSize, ExpressiveToolbarMetrics.fabExpandedSize)
        return max(collapsed + (expanded - collapsed) * progress, 0)
    }

    /// What the two take up, whatever the progress. `toolbar` is the toolbar's own length when open.
    static func length(toolbar: CGFloat) -> CGFloat {
        toolbar + ExpressiveToolbarMetrics.toolbarToFabGap + ExpressiveToolbarMetrics.fabExpandedSize
    }

    /// The most the toolbar can have of `available`, so that the FAB stays in reach beside it.
    static func longestToolbar(in available: CGFloat) -> CGFloat {
        max(available - length(toolbar: 0), 0)
    }

    /// The toolbar's length on the way. It only ever is a window on its content, so it stops at the end
    /// of that when the spring goes on.
    static func toolbarLength(toolbar: CGFloat, progress: CGFloat) -> CGFloat {
        min(max(toolbar * progress, 0), toolbar)
    }

    /// The FAB's leading edge. It grows back over the toolbar's place rather than out of the box.
    static func fabOffset(toolbar: CGFloat, fabSize: CGFloat, position: ExpressiveToolbarFABPosition) -> CGFloat {
        position == .trailing ? length(toolbar: toolbar) - fabSize : 0
    }

    /// The toolbar's leading edge. The end next to the FAB is the one that stays.
    static func toolbarOffset(
        toolbar: CGFloat, length: CGFloat, position: ExpressiveToolbarFABPosition
    ) -> CGFloat {
        position == .trailing ? toolbar - length : self.length(toolbar: toolbar) - toolbar
    }
}

/// How many items of a row fit in it. The counting in Compose's `OverflowMeasurePolicy`.
enum ExpressiveToolbarOverflow {
    /// - Parameters:
    ///   - lengths: the items', along the row.
    ///   - indicator: the length of the button that opens the menu with the others.
    ///   - available: nil if there is no limit.
    ///   - maxItemCount: the most places there are, of which the button takes one if it is needed.
    static func visibleCount(
        of lengths: [CGFloat], indicator: CGFloat, in available: CGFloat?, maxItemCount: Int = .max
    ) -> Int {
        // A layout is offered whole pixels, and can be a hair short of what it asked for.
        let available = (available ?? .infinity) + 0.01
        // The button's place is kept free. Compose lets only the last item have it, and so opens a menu
        // for a row that fits if that one is shorter than the button.
        if lengths.count <= max(maxItemCount, 1), lengths.reduce(0, +) <= available { return lengths.count }
        var remaining = available - indicator
        for (index, length) in lengths.enumerated() {
            if index >= max(maxItemCount, 1) - 1 { return index }
            guard length <= remaining else { return index }
            remaining -= length
        }
        return lengths.count
    }
}

// MARK: - Along and across

extension Axis {
    /// The length along this axis.
    func main(_ size: CGSize) -> CGFloat { self == .horizontal ? size.width : size.height }
    /// The length across it.
    func cross(_ size: CGSize) -> CGFloat { self == .horizontal ? size.height : size.width }

    func main(_ proposal: ProposedViewSize) -> CGFloat? { self == .horizontal ? proposal.width : proposal.height }
    func cross(_ proposal: ProposedViewSize) -> CGFloat? { self == .horizontal ? proposal.height : proposal.width }

    func size(_ main: CGFloat, _ cross: CGFloat) -> CGSize {
        self == .horizontal ? CGSize(width: main, height: cross) : CGSize(width: cross, height: main)
    }

    func proposal(_ main: CGFloat?, _ cross: CGFloat?) -> ProposedViewSize {
        self == .horizontal ? ProposedViewSize(width: main, height: cross) : ProposedViewSize(width: cross, height: main)
    }

    func point(_ main: CGFloat, _ cross: CGFloat, in bounds: CGRect) -> CGPoint {
        self == .horizontal
            ? CGPoint(x: bounds.minX + main, y: bounds.minY + cross)
            : CGPoint(x: bounds.minX + cross, y: bounds.minY + main)
    }
}
