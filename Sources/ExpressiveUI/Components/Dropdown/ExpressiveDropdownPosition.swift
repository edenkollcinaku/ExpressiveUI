import SwiftUI

// A port of `ExposedDropdownMenuPositionProvider` and `calculateMaxHeight` in Compose Material 3's
// ExposedDropdownMenu.kt. Copyright The Android Open Source Project, Apache License 2.0; see NOTICE.

/// Where the menu of a text field goes, and how tall it may be: under the field or over it, and never
/// on top of it. All in the window's coordinates.
///
/// Android's popup is measured against the part of the window that is neither under a bar nor under the
/// keyboard, and an iPhone's safe area is the same thing.
enum ExpressiveDropdownPosition {
    /// The larger of the two spaces there are over and under the field, less a margin of 48. Compose
    /// goes by the same height whichever side the menu ends up on. `calculateMaxHeight`.
    static func maxHeight(in geometry: ExpressivePopupGeometry) -> CGFloat {
        let anchor = geometry.anchor
        let window = geometry.safeArea
        let top = window.minY + ExpressiveMenuAnchorPosition.verticalMargin
        let bottom = window.maxY - ExpressiveMenuAnchorPosition.verticalMargin
        let isOffScreen = anchor.minY > window.maxY || anchor.maxY < window.minY
        return max(isOffScreen ? bottom - top : max(anchor.minY - top, bottom - anchor.maxY), 0)
    }

    /// `calculatePosition`.
    static func placement(in geometry: ExpressivePopupGeometry) -> ExpressivePopupPlacement {
        let origin = CGPoint(x: x(in: geometry), y: y(in: geometry))
        return ExpressivePopupPlacement(
            origin: origin,
            transformOrigin: ExpressiveMenuAnchorPosition.transformOrigin(
                menu: CGRect(origin: origin, size: geometry.popup), anchor: geometry.anchor
            )
        )
    }

    /// Leading edges in line, then trailing edges, and failing both the side of the window the field is
    /// nearer to.
    private static func x(in geometry: ExpressivePopupGeometry) -> CGFloat {
        let anchor = geometry.anchor
        let width = geometry.popup.width
        let window = geometry.window.width
        let ends = [anchor.minX, anchor.maxX - width]
        let candidates = geometry.layoutDirection == .rightToLeft ? ends.reversed() : ends
        return candidates.first { $0 >= 0 && $0 + width <= window }
            ?? (anchor.midX < window / 2 ? 0 : window - width)
    }

    /// Under the field, then over it. Neither has a margin to keep: the height has seen to that.
    private static func y(in geometry: ExpressivePopupGeometry) -> CGFloat {
        let anchor = geometry.anchor
        let height = geometry.popup.height
        let bottom = geometry.safeArea.maxY
        let margin = ExpressiveMenuAnchorPosition.verticalMargin
        if let y = [anchor.maxY, anchor.minY - height].first(where: { $0 >= 0 && $0 + height <= bottom }) {
            return y
        }
        guard height < bottom - 2 * margin else { return (bottom - height) / 2 }
        let edge = anchor.midY < bottom / 2 ? 0 : bottom - height
        return min(max(edge, margin), bottom - margin - height)
    }
}
