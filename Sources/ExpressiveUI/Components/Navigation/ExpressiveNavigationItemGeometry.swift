import SwiftUI

// The measure policies of material3's `NavigationItem.kt`, `NavigationBar.kt` and `NavigationRail.kt`,
// ported from Kotlin: a navigation bar, a short one and both rails lay their destinations out from the
// four functions here.

/// Where the parts of one destination are, in the item's own coordinates.
struct ExpressiveNavigationItemGeometry: Equatable {
    var size: CGSize
    /// The pill at its full width, which is what a press is drawn on whether or not the pill is there.
    var stateLayer: CGRect
    /// The pill as wide as it is on this frame.
    var indicator: CGRect
    var icon: CGPoint
    var label: CGPoint?

    /// `NavigationBarVerticalItemTokens.ActiveIndicatorWidth` and `NavigationRailVerticalItemTokens`'.
    static let indicatorWidth: CGFloat = 56
    /// `ActiveIndicatorHeight` of the same two.
    static let indicatorHeight: CGFloat = 32
    static let iconSize: CGFloat = 24
    /// Between the pill and the label under it. `NavigationBarIndicatorToLabelPadding`,
    /// `TopIconIndicatorToLabelPadding` and `NavigationRailVerticalItemTokens.IconLabelSpace`.
    static let labelGap: CGFloat = 4

    /// From the icon to the pill's edges, for a pill of the usual size around a 24pt icon.
    private static let pillPadding = CGSize(
        width: (indicatorWidth - iconSize) / 2, height: (indicatorHeight - iconSize) / 2
    )

    // MARK: Navigation bar and navigation rail

    /// `NavigationBarItemLayout` and `NavigationRailItemLayout`, which differ only in the least height
    /// and in the pill of an item without a label.
    ///
    /// - Parameters:
    ///   - width: What the item has to fill. Nil gives it the width of what is in it.
    ///   - circlesUnlabelledIcon: Whether the pill of an item without a label is as high as it is wide,
    ///     which it is in a rail and not in a bar.
    ///   - selection: 0 for a destination that is not the current one and 1 for the one that is. A
    ///     spring carries it past both.
    static func baseline(
        icon: CGSize, label: CGSize?, width: CGFloat?, minWidth: CGFloat, minHeight: CGFloat,
        circlesUnlabelledIcon: Bool, alwaysShowsLabel: Bool, selection: CGFloat
    ) -> ExpressiveNavigationItemGeometry {
        let selection = max(selection, 0)
        let verticalPadding = label == nil && circlesUnlabelledIcon ? pillPadding.width : pillPadding.height
        let pill = CGSize(width: icon.width + pillPadding.width * 2, height: icon.height + verticalPadding * 2)
        let width = width ?? max(minWidth, pill.width, label?.width ?? 0)

        guard let label else {
            let size = CGSize(width: width, height: max(minHeight, pill.height))
            return iconOnly(icon: icon, pill: pill, size: size, selection: selection)
        }

        let contentHeight = icon.height + verticalPadding + labelGap + label.height
        let margin = max((minHeight - contentHeight) / 2, verticalPadding)
        let height = contentHeight + margin * 2
        // Without its label the icon waits in the middle of the item, and goes up as it is chosen.
        let lowered = alwaysShowsLabel ? 0 : ((height - icon.height) / 2 - margin) * (1 - selection)
        let iconY = margin + lowered
        return ExpressiveNavigationItemGeometry(
            size: CGSize(width: width, height: height),
            stateLayer: CGRect(
                x: (width - pill.width) / 2, y: iconY - verticalPadding, width: pill.width, height: pill.height
            ),
            indicator: CGRect(
                x: (width - pill.width * selection) / 2, y: iconY - verticalPadding,
                width: pill.width * selection, height: pill.height
            ),
            icon: CGPoint(x: (width - icon.width) / 2, y: iconY),
            label: CGPoint(x: (width - label.width) / 2, y: iconY + icon.height + verticalPadding + labelGap)
        )
    }

    // MARK: Short navigation bar

    /// `TopIconOrIconOnlyMeasurePolicy`. The label hangs from the pill, so that in a bar made higher by
    /// one long label the icons stay in line.
    static func iconOnTop(
        icon: CGSize, label: CGSize?, width: CGFloat?, height: CGFloat?, selection: CGFloat
    ) -> ExpressiveNavigationItemGeometry {
        let selection = max(selection, 0)
        let pill = CGSize(width: icon.width + pillPadding.width * 2, height: icon.height + pillPadding.height * 2)
        guard let label else {
            let size = CGSize(width: width ?? pill.width, height: max(height ?? 0, pill.height))
            return iconOnly(icon: icon, pill: pill, size: size, selection: selection)
        }
        // `NavigationBarVerticalItemTokens.ContainerBetweenSpace`.
        let margin: CGFloat = 6
        let width = width ?? max(label.width, pill.width)
        return ExpressiveNavigationItemGeometry(
            size: CGSize(width: width, height: max(height ?? 0, margin * 2 + pill.height + labelGap + label.height)),
            stateLayer: CGRect(x: (width - pill.width) / 2, y: margin, width: pill.width, height: pill.height),
            indicator: CGRect(
                x: (width - pill.width * selection) / 2, y: margin, width: pill.width * selection, height: pill.height
            ),
            icon: CGPoint(x: (width - icon.width) / 2, y: margin + pillPadding.height),
            label: CGPoint(x: (width - label.width) / 2, y: margin + pill.height + labelGap)
        )
    }

    /// `StartIconMeasurePolicy`: one pill around the icon and the label.
    static func iconBesideLabel(
        icon: CGSize, label: CGSize?, width: CGFloat?, height: CGFloat?, selection: CGFloat
    ) -> ExpressiveNavigationItemGeometry {
        let selection = max(selection, 0)
        // `NavigationBarHorizontalItemTokens.ActiveIndicatorLeadingSpace`, and `ActiveIndicatorHeight`
        // less the icon.
        let padding = CGSize(width: 16, height: 8)
        let content = icon.width + (label.map { iconLabelGap + $0.width } ?? 0)
        var pill = CGSize(
            width: content + padding.width * 2, height: max(icon.height, label?.height ?? 0) + padding.height * 2
        )
        pill.width = min(pill.width, width ?? pill.width)
        let size = CGSize(width: width ?? pill.width, height: max(height ?? 0, pill.height))
        guard let label else { return iconOnly(icon: icon, pill: pill, size: size, selection: selection) }

        let iconX = (size.width - content) / 2
        let indicatorWidth = min(pill.width * selection, size.width)
        return ExpressiveNavigationItemGeometry(
            size: size,
            stateLayer: centred(pill, in: size),
            indicator: centred(CGSize(width: indicatorWidth, height: pill.height), in: size),
            icon: CGPoint(x: iconX, y: (size.height - icon.height) / 2),
            label: CGPoint(x: iconX + icon.width + iconLabelGap, y: (size.height - label.height) / 2)
        )
    }

    /// `NavigationBarTokens.ItemActiveIndicatorIconLabelSpace`.
    static let iconLabelGap: CGFloat = 4

    // MARK: Wide navigation rail

    /// `AnimatedMeasurePolicy`: the label under the icon when `position` is 0 and beside it when that is
    /// 1. In between, the pill, the icon and the item's own size travel from one to the other, and the
    /// label is only ever in one of its two places. It fades out of the first and into the second.
    ///
    /// - Parameters:
    ///   - isExpanded: Which of the two the item is on its way to.
    ///   - height: What the item has to fill. Content that is less high is centred in it.
    static func morphing(
        icon: CGSize, label: CGSize?, height: CGFloat?, padding: ExpressiveNavigationRailIndicatorPadding,
        isExpanded: Bool, position: CGFloat, selection: CGFloat
    ) -> ExpressiveNavigationItemGeometry {
        let selection = max(selection, 0), position = max(position, 0)
        guard let label else {
            // `WNRItemNoLabelIndicatorPadding`: a circle, whether the rail is open or not.
            let pill = CGSize(width: icon.width + pillPadding.width * 2, height: icon.height + pillPadding.width * 2)
            let size = CGSize(width: pill.width + railMargin * 2, height: max(height ?? 0, pill.height))
            return iconOnly(icon: icon, pill: pill, size: size, selection: selection)
        }

        func mix(_ start: CGFloat, _ end: CGFloat, _ amount: CGFloat = position) -> CGFloat {
            start + (end - start) * amount
        }
        // The padding does not follow the spring past its end.
        let settled = min(position, 1)
        let leading = mix(padding.collapsed.leading, padding.expanded.leading, settled)
        let trailing = mix(padding.collapsed.trailing, padding.expanded.trailing, settled)
        let top = mix(padding.collapsed.top, padding.expanded.top, settled)
        let bottom = mix(padding.collapsed.bottom, padding.expanded.bottom, settled)

        let pill = CGSize(
            width: mix(icon.width, icon.width + railIconLabelGap + label.width) + leading + trailing,
            height: mix(icon.height, max(icon.height, label.height)) + top + bottom
        )
        let width = mix(
            max(label.width, icon.width + leading + trailing + railMargin * 2), pill.width + railMargin
        )
        let contentHeight = mix(pill.height + labelGap + label.height, pill.height)

        let iconX = railMargin + leading
        let iconY = top + mix(0, (contentHeight - icon.height) / 2 - top)
        let underIcon = CGPoint(
            x: (icon.width + leading + trailing + railMargin * 2 - label.width) / 2,
            y: iconY + icon.height + bottom + labelGap
        )
        // While the rail opens the label is a little further back than it is while the rail closes.
        let lag = isExpanded ? railMargin * (1 - position) : 0
        let besideIcon = CGPoint(
            x: (iconX + icon.width + railIconLabelGap - lag) * position, y: (contentHeight - label.height) / 2
        )

        let size = CGSize(width: width, height: max(height ?? 0, contentHeight))
        let drop = (size.height - contentHeight) / 2
        let labelAt = position < 0.5 ? underIcon : besideIcon
        return ExpressiveNavigationItemGeometry(
            size: size,
            stateLayer: CGRect(
                x: mix(railMargin, (railMargin + width - pill.width) / 2), y: drop, width: pill.width, height: pill.height
            ),
            indicator: CGRect(x: railMargin, y: drop, width: pill.width * selection, height: pill.height),
            icon: CGPoint(x: iconX, y: iconY + drop),
            label: CGPoint(x: labelAt.x, y: labelAt.y + drop)
        )
    }

    /// How much there is to see of a label in a rail that has come `position` of the way: nothing half
    /// way, where it goes from under the icon to beside it.
    static func labelOpacity(at position: CGFloat) -> Double {
        min(4 * (position - 0.5) * (position - 0.5), 1)
    }

    /// `WNRItemHorizontalPadding`.
    static let railMargin: CGFloat = 20
    /// `NavigationRailCollapsedTokens.ContainerWidth`.
    static let railWidth: CGFloat = 96
    /// `NavigationRailHorizontalItemTokens.IconLabelSpace`.
    static let railIconLabelGap: CGFloat = 8

    // MARK: Without a label

    /// `placeIcon`.
    private static func iconOnly(
        icon: CGSize, pill: CGSize, size: CGSize, selection: CGFloat
    ) -> ExpressiveNavigationItemGeometry {
        ExpressiveNavigationItemGeometry(
            size: size,
            stateLayer: centred(pill, in: size),
            indicator: centred(CGSize(width: pill.width * selection, height: pill.height), in: size),
            icon: CGPoint(x: (size.width - icon.width) / 2, y: (size.height - icon.height) / 2),
            label: nil
        )
    }

    private static func centred(_ inner: CGSize, in outer: CGSize) -> CGRect {
        CGRect(
            x: (outer.width - inner.width) / 2, y: (outer.height - inner.height) / 2,
            width: inner.width, height: inner.height
        )
    }
}

/// How far the pill of a wide rail's destination reaches beyond what is in it, closed and open.
/// Compose's `WideNavigationRailItemDefaults.indicatorPadding`.
public struct ExpressiveNavigationRailIndicatorPadding: Equatable, Sendable {
    /// Around the icon.
    public var collapsed: EdgeInsets
    /// Around the icon and the label.
    public var expanded: EdgeInsets

    /// Left out, the pill is 56 by 32 when the rail is closed and 56 high when it is open.
    public init(
        collapsed: EdgeInsets = EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16),
        expanded: EdgeInsets = EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16)
    ) {
        self.collapsed = collapsed
        self.expanded = expanded
    }
}
