import SwiftUI

/// Material 3's button, in all five emphases and all five sizes.
///
/// ```swift
/// Button("Save") { save() }
///     .buttonStyle(.expressive)
///
/// Button("Cancel") { dismiss() }
///     .buttonStyle(.expressive(.text))
///
/// Button("Join now", systemImage: "person.badge.plus") { join() }
///     .buttonStyle(.expressive(.filled, size: .large))
/// ```
///
/// The press is the part that makes it Expressive rather than merely Material: the container is a
/// pill at rest and morphs to a squarer corner while held, `ContainerShapeRound` to
/// `PressedContainerShape`, with the ripple running over it.
public struct ExpressiveButtonStyle: ButtonStyle {
    /// How much weight the button carries, in Compose's order of emphasis.
    public enum Variant: Sendable {
        /// `Button`. The one high-emphasis action that completes a flow.
        case filled
        /// `ElevatedButton`. A filled button that needs separating from a busy surface behind it.
        case elevated
        /// `FilledTonalButton`. Between filled and outlined: important, but not the final word.
        case tonal
        /// `OutlinedButton`. A container only where it matters, for secondary actions.
        case outlined
        /// `TextButton`. The lowest emphasis, for actions that must not compete.
        case text
    }

    /// The five container heights Expressive names, from `ButtonXSmallTokens` to
    /// `ButtonXLargeTokens`. They are not just heights: the padding, the icon, the label and the
    /// corners all move with them.
    ///
    /// A height is a minimum. A label that wraps, or that has grown with the reader's text size,
    /// makes the button taller.
    public enum Size: Sendable, CaseIterable {
        /// 32pt.
        case extraSmall
        /// 40pt, the default.
        case small
        /// 56pt.
        case medium
        /// 96pt.
        case large
        /// 136pt.
        case extraLarge
    }

    private let variant: Variant
    private let size: Size
    private let shape: ExpressiveButtonShape
    private let colors: ExpressiveButtonColors
    private let borderWidth: CGFloat?
    private let elevation: ExpressiveStateElevation?
    private let contentPadding: EdgeInsets?

    /// - Parameters:
    ///   - variant: How much weight the button carries.
    ///   - size: Its height, and everything that goes with it.
    ///   - shape: The corners it rests on and morphs to.
    ///   - colors: Replaces some or all of the variant's colours.
    ///   - borderWidth: The width of the border, for a button that has one: 1 unless you say. 0 takes
    ///     it away.
    ///   - elevation: Replaces the variant's shadow, state by state.
    ///   - contentPadding: The space around the label, in place of the size's own.
    public init(
        _ variant: Variant = .filled,
        size: Size = .small,
        shape: ExpressiveButtonShape = .round,
        colors: ExpressiveButtonColors = ExpressiveButtonColors(),
        borderWidth: CGFloat? = nil,
        elevation: ExpressiveStateElevation? = nil,
        contentPadding: EdgeInsets? = nil
    ) {
        self.variant = variant
        self.size = size
        self.shape = shape
        self.colors = colors
        self.borderWidth = borderWidth
        self.elevation = elevation
        self.contentPadding = contentPadding
    }

    public func makeBody(configuration: Configuration) -> some View {
        Container(style: self, label: configuration.label, isPressed: configuration.isPressed)
    }

    /// A view of its own so it can read the environment, which a `ButtonStyle` cannot see directly.
    private struct Container: View {
        @Environment(\.expressiveColors) private var theme
        @Environment(\.expressiveCorners) private var corners
        @Environment(\.isEnabled) private var isEnabled

        let style: ExpressiveButtonStyle
        let label: Configuration.Label
        let isPressed: Bool

        var body: some View {
            ExpressiveButtonLabel(
                size: style.size,
                padding: style.contentPadding,
                minWidth: ExpressiveButtonStyle.minimumWidth
            ) { label }
            .modifier(
                ExpressiveButtonContainer(
                    shape: style.shape.corners(for: style.size, isPressed: isPressed, in: corners),
                    palette: style.variant.palette(in: theme, isEnabled: isEnabled, overriding: style.colors),
                    borderWidth: style.borderWidth ?? 1,
                    elevation: style.elevation ?? style.variant.elevation,
                    isPressed: isPressed,
                    // `MotionSchemeKeyTokens.DefaultEffects`, for a shape. Compose does this on
                    // purpose, "to prevent any bounce in this component".
                    morph: \.defaultEffects
                )
            )
        }
    }
}

public extension ButtonStyle where Self == ExpressiveButtonStyle {
    /// Material 3's filled button at its default size. See ``ExpressiveButtonStyle``.
    static var expressive: ExpressiveButtonStyle { ExpressiveButtonStyle() }

    /// Material 3's button in a given emphasis and size. See ``ExpressiveButtonStyle``.
    static func expressive(
        _ variant: ExpressiveButtonStyle.Variant,
        size: ExpressiveButtonStyle.Size = .small,
        shape: ExpressiveButtonShape = .round,
        colors: ExpressiveButtonColors = ExpressiveButtonColors(),
        borderWidth: CGFloat? = nil,
        elevation: ExpressiveStateElevation? = nil,
        contentPadding: EdgeInsets? = nil
    ) -> ExpressiveButtonStyle {
        ExpressiveButtonStyle(
            variant, size: size, shape: shape, colors: colors,
            borderWidth: borderWidth, elevation: elevation, contentPadding: contentPadding
        )
    }
}

// MARK: - What a call site can change

/// The corners a button rests on, and the ones it morphs to while it is pressed or on. Compose's
/// `ButtonShapes`, `IconButtonShapes` and their toggle versions.
public enum ExpressiveButtonShape: Equatable, Sendable {
    /// Fully round at rest. The default. A toggle button turns square when it is on.
    case round
    /// The size's square corner at rest: 12, 12, 16, 28 and 28. A toggle button turns round when it
    /// is on.
    case square
    /// Corners of your own. `pressed` and `checked` are the size's unless you give them, and
    /// `checked` is only read by a toggle button. Give the resting corners again as `pressed` for a
    /// button that does not morph.
    case custom(
        ExpressiveCornerShape,
        pressed: ExpressiveCornerShape? = nil,
        checked: ExpressiveCornerShape? = nil
    )
}

/// Replacements for a button's colours. What is left nil comes from the theme. Compose's
/// `ButtonColors` and `IconButtonColors`, with the border's colour beside the others.
///
/// ```swift
/// Button("Delete") { delete() }
///     .buttonStyle(.expressive(.filled, colors: .init(container: colors.error, content: colors.onError)))
/// ```
public struct ExpressiveButtonColors: Equatable, Sendable {
    public var container: Color?
    /// The label, the icon, and the ripple over them.
    public var content: Color?
    /// Only an outlined button has a border by default. Giving a colour here gives any button one.
    public var border: Color?
    public var disabledContainer: Color?
    public var disabledContent: Color?
    public var disabledBorder: Color?

    public init(
        container: Color? = nil,
        content: Color? = nil,
        border: Color? = nil,
        disabledContainer: Color? = nil,
        disabledContent: Color? = nil,
        disabledBorder: Color? = nil
    ) {
        self.container = container
        self.content = content
        self.border = border
        self.disabledContainer = disabledContainer
        self.disabledContent = disabledContent
        self.disabledBorder = disabledBorder
    }
}
