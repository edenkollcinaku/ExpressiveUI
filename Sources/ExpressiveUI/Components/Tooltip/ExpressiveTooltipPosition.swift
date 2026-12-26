import SwiftUI

/// Where a tooltip goes, given the room. Compose's `TooltipAnchorPosition`.
public enum ExpressiveTooltipPosition: Sendable, Hashable, CaseIterable {
    /// Over the anchor, or under it if that would run off the top.
    case above
    /// Under the anchor, or over it if that would run off the bottom.
    case below
    /// To the left whichever way the text runs, or to the right if that would run off the edge.
    case left
    /// To the right whichever way the text runs, or to the left if that would run off the edge.
    case right
    /// Before the anchor in reading order. `Start`.
    case leading
    /// After the anchor in reading order. `End`.
    case trailing

    /// Ported from `TooltipPositionProviderImpl` in `Tooltip.kt`, with one difference: the tooltip is
    /// kept inside the safe area rather than the whole window, which on a phone with a notch ends
    /// behind it.
    ///
    /// The point to grow out of is where the caret is, on the edge that faces the anchor.
    func placement(
        in geometry: ExpressivePopupGeometry,
        spacing: CGFloat,
        caret: ExpressiveTooltipCaret = .standard
    ) -> ExpressivePopupPlacement {
        let anchor = geometry.anchor
        let size = geometry.popup
        let room = geometry.safeArea
        let isRightToLeft = geometry.layoutDirection == .rightToLeft

        switch self {
        case .above, .below:
            let above = anchor.minY - size.height - spacing
            let below = anchor.maxY + spacing
            var y = self == .above ? above : below
            if self == .above, y < room.minY { y = below }
            if self == .below, y + size.height > room.maxY { y = above }
            y = Self.clamp(y, room.minY, room.maxY - size.height)
            let x = Self.clamp(anchor.midX - size.width / 2, room.minX, room.maxX - size.width)
            return ExpressivePopupPlacement(
                origin: CGPoint(x: x, y: y),
                transformOrigin: UnitPoint(
                    x: Self.caretPosition(anchor.midX - x, along: size.width, caret: caret),
                    y: y > anchor.minY ? 0 : 1
                )
            )
        case .left, .right, .leading, .trailing:
            let prefersLeft = self == .left || self == (isRightToLeft ? .trailing : .leading)
            let left = anchor.minX - size.width - spacing
            let right = anchor.maxX + spacing
            var x = prefersLeft ? left : right
            if prefersLeft, x < room.minX { x = right }
            if !prefersLeft, x + size.width > room.maxX { x = left }
            x = Self.clamp(x, room.minX, room.maxX - size.width)
            let y = Self.clamp(anchor.midY - size.height / 2, room.minY, room.maxY - size.height)
            return ExpressivePopupPlacement(
                origin: CGPoint(x: x, y: y),
                transformOrigin: UnitPoint(
                    x: x > anchor.minX ? 0 : 1,
                    y: Self.caretPosition(anchor.midY - y, along: size.height, caret: caret)
                )
            )
        }
    }

    /// `coerceIn(0, maxOf(0, end))`: what does not fit starts at the start.
    private static func clamp(_ value: CGFloat, _ start: CGFloat, _ end: CGFloat) -> CGFloat {
        min(max(value, start), max(start, end))
    }

    /// The caret points at the middle of the anchor, as long as all of it is on the tooltip.
    ///
    /// Compose's `caretX` works this out for a tooltip that lines up with the anchor when it meets the
    /// edge of the window. Tooltips have since come to stop at the edge itself, so there the caret
    /// misses by however far the anchor is from it.
    private static func caretPosition(_ point: CGFloat, along length: CGFloat, caret: ExpressiveTooltipCaret) -> CGFloat {
        guard length > 0 else { return 0.5 }
        guard length > caret.width else { return 0.5 }
        return clamp(point, caret.width / 2, length - caret.width / 2) / length
    }
}

/// The triangle that points from a tooltip to what it is about. `DefaultTooltipCaretShape`.
public struct ExpressiveTooltipCaret: Equatable, Sendable {
    /// Along the edge of the tooltip.
    public var width: CGFloat
    /// Towards the anchor.
    public var height: CGFloat

    /// `TooltipDefaults.caretSize`: 16 by 8.
    public init(width: CGFloat = 16, height: CGFloat = 8) {
        self.width = width
        self.height = height
    }

    /// 16 by 8.
    public static let standard = ExpressiveTooltipCaret()
}

/// A tooltip's container with its caret, as one outline, so that a shadow goes round the two together.
/// `TooltipCaretShape`.
struct ExpressiveTooltipShape: Shape {
    let container: ExpressiveCornerShape
    let caret: ExpressiveTooltipCaret?
    /// Where the caret is, as a point on the container's edge.
    let tip: UnitPoint

    /// Placed in the window's coordinates, which do not turn round with the text.
    @available(iOS 17, macOS 14, *)
    var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }

    func path(in rect: CGRect) -> Path {
        let body = container.path(in: rect)
        guard let caret else { return body }
        let base = CGPoint(x: rect.minX + tip.x * rect.width, y: rect.minY + tip.y * rect.height)
        // Which way it points: up from the top edge, down from the bottom, out from a side.
        let out: CGVector
        if tip.y == 0 || tip.y == 1 {
            out = CGVector(dx: 0, dy: tip.y == 0 ? -1 : 1)
        } else {
            out = CGVector(dx: tip.x == 0 ? -1 : 1, dy: 0)
        }
        var triangle = Path()
        triangle.move(to: CGPoint(x: base.x + out.dy * caret.width / 2, y: base.y + out.dx * caret.width / 2))
        triangle.addLine(to: CGPoint(x: base.x + out.dx * caret.height, y: base.y + out.dy * caret.height))
        triangle.addLine(to: CGPoint(x: base.x - out.dy * caret.width / 2, y: base.y - out.dx * caret.width / 2))
        triangle.closeSubpath()
        return Path(body.cgPath.union(triangle.cgPath))
    }
}
