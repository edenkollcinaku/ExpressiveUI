import SwiftUI

/// A thin line between two things. Compose's `HorizontalDivider` and `VerticalDivider`.
///
/// ```swift
/// ExpressiveDivider()
/// ExpressiveDivider(.vertical)
///     .frame(height: 48)
/// ```
///
/// It is as long as the space it is given. Inset it with padding.
public struct ExpressiveDivider: View {
    @Environment(\.expressiveColors) private var theme
    @Environment(\.displayScale) private var displayScale

    /// One pixel on any screen. Like Compose's `Dp.Hairline` it takes up no room, so what comes
    /// after it does not move.
    public static let hairline: CGFloat = 0

    private let axis: Axis
    private let thickness: CGFloat
    private let color: Color?

    /// - Parameters:
    ///   - axis: The direction the line runs in. Unlike SwiftUI's `Divider` this does not look at
    ///     the stack it is in.
    ///   - thickness: 1 is `DividerTokens.Thickness`. See ``hairline``.
    ///   - color: `outlineVariant` unless you say otherwise.
    public init(_ axis: Axis = .horizontal, thickness: CGFloat = 1, color: Color? = nil) {
        self.axis = axis
        self.thickness = thickness > 0 ? thickness : 0
        self.color = color
    }

    public var body: some View {
        let drawn = thickness > 0 ? thickness : 1 / displayScale
        Color.clear
            .frame(
                width: axis == .vertical ? thickness : nil,
                height: axis == .horizontal ? thickness : nil
            )
            .overlay(alignment: .topLeading) {
                (color ?? theme.outlineVariant)
                    .frame(
                        width: axis == .vertical ? drawn : nil,
                        height: axis == .horizontal ? drawn : nil
                    )
            }
            .accessibilityHidden(true)
    }
}
