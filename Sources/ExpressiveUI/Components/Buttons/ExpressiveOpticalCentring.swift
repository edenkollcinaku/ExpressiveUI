import SwiftUI

// A port of `HorizontalCenterOptically.kt`.

extension View {
    /// Shifts this view towards the squarer side of `shape`, so that it looks centred in a container
    /// that is rounder on one side than on the other. Compose's `horizontalCenterOptically`.
    ///
    /// It is measured against this view, so apply it to the container's whole content, after the
    /// padding and the minimum size. A shape that is the same on both sides shifts nothing.
    ///
    /// - Parameters:
    ///   - shape: The container's shape. The shift follows it as it morphs.
    ///   - padding: The container's padding. The view is never shifted by more than this, or it would
    ///     be cut off.
    func expressiveOpticallyCentred(in shape: ExpressiveCornerShape, padding: EdgeInsets) -> some View {
        ExpressiveOpticalCentring(shape: shape, padding: padding) { self }
    }
}

/// The shift itself, as a layout: it depends on the size, and a layout mirrors it right to left.
struct ExpressiveOpticalCentring: Layout {
    /// `CenterOpticallyCoefficient`.
    static let coefficient: CGFloat = 0.11

    var shape: ExpressiveCornerShape
    let padding: EdgeInsets

    var animatableData: ExpressiveCornerShape.AnimatableData {
        get { shape.animatableData }
        set { shape.animatableData = newValue }
    }

    /// Towards the trailing edge when positive.
    func offset(in size: CGSize) -> CGFloat {
        let radii = shape.radii(in: size)
        let leading = (radii.topLeading + radii.bottomLeading) / 2
        let trailing = (radii.topTrailing + radii.bottomTrailing) / 2
        return min(max(Self.coefficient * (leading - trailing), -padding.leading), padding.trailing)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews.first?.sizeThatFits(proposal) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let origin = CGPoint(x: bounds.minX + offset(in: bounds.size), y: bounds.minY)
        subviews.first?.place(at: origin, proposal: proposal)
    }
}
