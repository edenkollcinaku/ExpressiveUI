// The way the button hides is ported from animateFloatingActionButton in Compose's
// FloatingActionButton.kt.

import SwiftUI

public extension View {
    /// Shows or hides a floating action button, usually because the page behind it scrolled.
    /// Compose's `Modifier.animateFloatingActionButton`.
    ///
    /// ```swift
    /// Button("Compose", systemImage: "pencil") { compose() }
    ///     .buttonStyle(.expressiveFAB)
    ///     .expressiveFABVisibility(isAtTop)
    /// ```
    ///
    /// It shrinks towards the corner it lives in and fades faster than it shrinks. Once it is gone it
    /// takes up no space, cannot be hit and is not read out. Its state is kept, unlike with an `if`.
    ///
    /// - Parameters:
    ///   - isVisible: Whether it is there.
    ///   - alignment: The corner it shrinks to and grows from.
    ///   - hiddenScale: How small it is by the time it is gone.
    ///   - scaleAnimation: Replaces the scheme's `fastSpatial`.
    ///   - opacityAnimation: Replaces the scheme's `fastEffects`.
    func expressiveFABVisibility(
        _ isVisible: Bool,
        alignment: Alignment = .bottomTrailing,
        hiddenScale: CGFloat = 0.2,
        scaleAnimation: Animation? = nil,
        opacityAnimation: Animation? = nil
    ) -> some View {
        modifier(
            FABVisibility(
                isVisible: isVisible, alignment: alignment, hiddenScale: hiddenScale,
                scaleAnimation: scaleAnimation, opacityAnimation: opacityAnimation
            )
        )
    }
}

private struct FABVisibility: ViewModifier {
    @Environment(\.expressiveMotion) private var motion

    let isVisible: Bool
    let alignment: Alignment
    let hiddenScale: CGFloat
    let scaleAnimation: Animation?
    let opacityAnimation: Animation?

    func body(content: Content) -> some View {
        ExpressiveAnimatedNumber(value: isVisible ? 1 : 0, animation: opacityAnimation ?? motion.fastEffects) { opacity in
            // Compose's threshold for an opacity, below which its spring counts as finished.
            let isGone = opacity < 0.01
            // Gives its space back at the end of the fade rather than at the start of it.
            FABCollapseLayout(isCollapsed: isGone) {
                ExpressiveAnimatedNumber(
                    value: isVisible ? 1 : hiddenScale, animation: scaleAnimation ?? motion.fastSpatial
                ) { scale in
                    content.scaleEffect(scale, anchor: alignment.unitPoint)
                }
            }
            // Fades the button as one picture. Its shadow would show through its container otherwise.
            .compositingGroup()
            .opacity(isGone ? 0 : opacity)
            // Neither a finger nor the keyboard can find it any more.
            .disabled(isGone)
        }
        .expressiveAccessibilityHidden(!isVisible)
    }
}

private struct FABCollapseLayout: Layout {
    let isCollapsed: Bool

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        isCollapsed ? .zero : subviews.first?.sizeThatFits(proposal) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: proposal)
    }
}

extension Alignment {
    /// The same corner as a point to scale about. Not mirrored here for a right-to-left layout,
    /// because `scaleEffect` does that to its anchor itself.
    var unitPoint: UnitPoint {
        UnitPoint(x: horizontal.fraction, y: vertical == .top ? 0 : vertical == .bottom ? 1 : 0.5)
    }
}

extension HorizontalAlignment {
    /// How far across from the leading edge: 0, a half or 1. Compose's `Alignment.Horizontal.align`.
    var fraction: CGFloat {
        switch self {
        case .leading: return 0
        case .trailing: return 1
        default: return 0.5
        }
    }
}
