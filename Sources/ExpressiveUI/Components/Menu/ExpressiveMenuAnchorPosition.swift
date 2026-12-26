import SwiftUI

// The candidates, the order they are tried in and the point the menu grows from are a port of
// `MenuAnchorPosition` and `calculateTransformOrigin` in Compose Material 3's Menu.kt, and of
// `DropdownMenuPositionProvider` in its internal/MenuPosition.kt. Copyright The Android Open Source
// Project, Apache License 2.0; see NOTICE.

/// Where a menu opens, relative to the view it opens from. Compose's `MenuAnchorPosition`.
///
/// Each position is a list of places to try. The menu takes the first that keeps it clear of the
/// edges of the window, and if none does it takes the last and is moved in from the edge.
public struct ExpressiveMenuAnchorPosition {
    /// What a position is worked out from, in the window's coordinates. `MenuPositionScope`.
    public struct Context {
        /// The view the menu opens from.
        public var anchor: CGRect
        public var window: CGSize
        public var menu: CGSize
        public var layoutDirection: LayoutDirection
    }

    let horizontal: (Context) -> [CGFloat]
    let vertical: (Context) -> [CGFloat]

    /// Above the view, its leading edges in line.
    public static let above = ExpressiveMenuAnchorPosition(
        horizontal: { $0.aligned },
        vertical: { [$0.over, $0.under, $0.centredOnTop, $0.nearestVerticalEdge] }
    )

    /// Below the view, its leading edges in line. What a dropdown menu does.
    public static let below = ExpressiveMenuAnchorPosition(
        horizontal: { $0.aligned },
        vertical: { [$0.under, $0.over, $0.centredOnTop, $0.nearestVerticalEdge] }
    )

    /// Before the view, its tops in line.
    public static let leading = ExpressiveMenuAnchorPosition(
        horizontal: { $0.isRightToLeft ? $0.toTheRight : $0.toTheLeft }, vertical: { $0.beside }
    )

    /// After the view, its tops in line. What a submenu does.
    public static let trailing = ExpressiveMenuAnchorPosition(
        horizontal: { $0.isRightToLeft ? $0.toTheLeft : $0.toTheRight }, vertical: { $0.beside }
    )

    /// On the left of the view whichever way the text runs.
    ///
    /// That is what Compose says of its own `Left`, which nevertheless changes sides in a
    /// right-to-left layout, just as `Start` does.
    public static let left = ExpressiveMenuAnchorPosition(
        horizontal: { $0.toTheLeft }, vertical: { $0.beside }
    )

    /// On the right of the view whichever way the text runs. See ``left``.
    public static let right = ExpressiveMenuAnchorPosition(
        horizontal: { $0.toTheRight }, vertical: { $0.beside }
    )

    /// Places of your own to try, in order: the menu's left edge and its top edge in the window.
    public static func custom(
        x: @escaping (Context) -> [CGFloat],
        y: @escaping (Context) -> [CGFloat]
    ) -> ExpressiveMenuAnchorPosition {
        ExpressiveMenuAnchorPosition(horizontal: x, vertical: y)
    }
}

private extension ExpressiveMenuAnchorPosition.Context {
    var isRightToLeft: Bool { layoutDirection == .rightToLeft }

    var under: CGFloat { anchor.maxY }
    var over: CGFloat { anchor.minY - menu.height }
    var centredOnTop: CGFloat { anchor.minY - menu.height / 2 }

    var nearestVerticalEdge: CGFloat { anchor.midY < window.height / 2 ? 0 : window.height - menu.height }
    var nearestHorizontalEdge: CGFloat { anchor.midX < window.width / 2 ? 0 : window.width - menu.width }

    /// Leading edges in line, then trailing edges.
    var aligned: [CGFloat] {
        let left = anchor.minX
        let right = anchor.maxX - menu.width
        return (isRightToLeft ? [right, left] : [left, right]) + [nearestHorizontalEdge]
    }

    var toTheLeft: [CGFloat] { [anchor.minX - menu.width, anchor.maxX, nearestHorizontalEdge] }
    var toTheRight: [CGFloat] { [anchor.maxX, anchor.minX - menu.width, nearestHorizontalEdge] }

    /// Tops in line, then bottoms.
    var beside: [CGFloat] { [anchor.minY, anchor.maxY - menu.height, nearestVerticalEdge] }
}

extension ExpressiveMenuAnchorPosition {
    /// `MenuVerticalMargin`.
    static let verticalMargin: CGFloat = 48
    /// `MenuHorizontalMargin`. The baseline `DropdownMenu` keeps none.
    static let horizontalMargin: CGFloat = 8

    /// Where to put the menu, and the point it grows out of.
    ///
    /// Android measures the margins from the edges of a window that stops at the system bars. An
    /// iPhone's window runs under its bars, and they can be taller than the margin, so the larger of
    /// the two counts.
    func placement(
        in geometry: ExpressivePopupGeometry,
        offset: CGSize = .zero,
        horizontalMargin: CGFloat = Self.horizontalMargin
    ) -> ExpressivePopupPlacement {
        let context = Context(
            anchor: geometry.anchor, window: geometry.window,
            menu: geometry.popup, layoutDirection: geometry.layoutDirection
        )
        let safe = geometry.safeArea
        let x = Self.settle(
            horizontal(context).map { $0 + (context.isRightToLeft ? -offset.width : offset.width) },
            length: geometry.popup.width,
            from: max(horizontalMargin, safe.minX),
            to: min(geometry.window.width - horizontalMargin, safe.maxX),
            middle: safe.midX
        )
        let y = Self.settle(
            vertical(context).map { $0 + offset.height },
            length: geometry.popup.height,
            from: max(Self.verticalMargin, safe.minY),
            to: min(geometry.window.height - Self.verticalMargin, safe.maxY),
            middle: safe.midY
        )
        let frame = CGRect(origin: CGPoint(x: x, y: y), size: geometry.popup)
        return ExpressivePopupPlacement(
            origin: frame.origin,
            transformOrigin: Self.transformOrigin(menu: frame, anchor: geometry.anchor)
        )
    }

    /// `calculateTransformOrigin`.
    static func transformOrigin(menu: CGRect, anchor: CGRect) -> UnitPoint {
        UnitPoint(
            x: pivot(menu: menu.minX...menu.maxX, anchor: anchor.minX...anchor.maxX),
            y: pivot(menu: menu.minY...menu.maxY, anchor: anchor.minY...anchor.maxY)
        )
    }

    /// The first candidate that lies between `from` and `to`, or the last one moved in to lie there.
    /// A menu too long to lie there may have the margins as well, and is centred on `middle`.
    private static func settle(
        _ candidates: [CGFloat], length: CGFloat, from: CGFloat, to: CGFloat, middle: CGFloat
    ) -> CGFloat {
        guard length < to - from else { return middle - length / 2 }
        let candidates = candidates.filter(\.isFinite)
        return candidates.first { $0 >= from && $0 + length <= to }
            ?? min(max(candidates.last ?? from, from), to - length)
    }

    /// Where along the menu the anchor is: the near end if it is beside it, and otherwise the middle
    /// of what the two have in common.
    private static func pivot(menu: ClosedRange<CGFloat>, anchor: ClosedRange<CGFloat>) -> CGFloat {
        if menu.lowerBound >= anchor.upperBound { return 0 }
        if menu.upperBound <= anchor.lowerBound { return 1 }
        let length = menu.upperBound - menu.lowerBound
        guard length > 0 else { return 0 }
        let common = (max(menu.lowerBound, anchor.lowerBound) + min(menu.upperBound, anchor.upperBound)) / 2
        return (common - menu.lowerBound) / length
    }
}
