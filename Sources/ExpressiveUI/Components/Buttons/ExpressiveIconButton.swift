import SwiftUI

/// Material 3's icon button, in all four emphases, five sizes and three widths.
///
/// ```swift
/// Button("Favourite", systemImage: "heart.fill") { favourite() }
///     .buttonStyle(.expressiveIcon)
///
/// Button("Record", systemImage: "mic.fill") { record() }
///     .buttonStyle(.expressiveIcon(.filled, size: .large, width: .wide))
/// ```
///
/// Only the icon is drawn. The title is what VoiceOver reads, so give it one: an icon by itself says
/// nothing.
public struct ExpressiveIconButtonStyle: ButtonStyle {
    /// How much weight the button carries.
    public enum Variant: Sendable {
        /// `IconButton`. The icon alone, in the colour of whatever it sits on.
        case standard
        /// `FilledIconButton`. The one high-emphasis action.
        case filled
        /// `FilledTonalIconButton`. Between filled and outlined.
        case tonal
        /// `OutlinedIconButton`. A border, in the icon's own colour.
        case outlined
    }

    /// The five container heights, from `XSmallIconButtonTokens` to `XLargeIconButtonTokens`, which
    /// are the button's.
    public typealias Size = ExpressiveButtonStyle.Size

    /// How wide the container is for its height. `IconButtonWidthOption`.
    public enum Width: Sendable, CaseIterable {
        /// Taller than it is wide, for a row that is short of space.
        case narrow
        /// As wide as it is tall. The default.
        case uniform
        /// Wider than it is tall, for the action that matters most.
        case wide
    }

    private let variant: Variant
    private let size: Size
    private let width: Width
    private let shape: ExpressiveButtonShape
    private let colors: ExpressiveButtonColors
    private let borderWidth: CGFloat?

    /// - Parameters:
    ///   - variant: How much weight the button carries.
    ///   - size: Its height, and the icon that goes with it.
    ///   - width: How wide it is for that height.
    ///   - shape: The corners it rests on and morphs to.
    ///   - colors: Replaces some or all of the variant's colours.
    ///   - borderWidth: The width of the border, for a button that has one: 1 unless you say. 0 takes
    ///     it away.
    public init(
        _ variant: Variant = .standard,
        size: Size = .small,
        width: Width = .uniform,
        shape: ExpressiveButtonShape = .round,
        colors: ExpressiveButtonColors = ExpressiveButtonColors(),
        borderWidth: CGFloat? = nil
    ) {
        self.variant = variant
        self.size = size
        self.width = width
        self.shape = shape
        self.colors = colors
        self.borderWidth = borderWidth
    }

    public func makeBody(configuration: Configuration) -> some View {
        Container(style: self, label: configuration.label, isPressed: configuration.isPressed)
    }

    private struct Container: View {
        @Environment(\.expressiveColors) private var theme
        @Environment(\.expressiveContentColor) private var surrounding
        @Environment(\.expressiveCorners) private var corners
        @Environment(\.isEnabled) private var isEnabled

        let style: ExpressiveIconButtonStyle
        let label: Configuration.Label
        let isPressed: Bool

        var body: some View {
            ExpressiveIconButtonLabel(size: style.size, width: style.width) { label }
                .modifier(
                    ExpressiveButtonContainer(
                        shape: style.shape.corners(for: style.size, isPressed: isPressed, in: corners),
                        palette: style.variant.palette(
                            in: theme, surrounding: surrounding, isEnabled: isEnabled, overriding: style.colors
                        ),
                        borderWidth: style.borderWidth ?? 1,
                        isPressed: isPressed,
                        // `MotionSchemeKeyTokens.DefaultEffects`, as with the button: no bounce.
                        morph: \.defaultEffects
                    )
                )
        }
    }
}

public extension ButtonStyle where Self == ExpressiveIconButtonStyle {
    /// Material 3's standard icon button at its default size. See ``ExpressiveIconButtonStyle``.
    static var expressiveIcon: ExpressiveIconButtonStyle { ExpressiveIconButtonStyle() }

    /// Material 3's icon button in a given emphasis, size and width. See ``ExpressiveIconButtonStyle``.
    static func expressiveIcon(
        _ variant: ExpressiveIconButtonStyle.Variant,
        size: ExpressiveIconButtonStyle.Size = .small,
        width: ExpressiveIconButtonStyle.Width = .uniform,
        shape: ExpressiveButtonShape = .round,
        colors: ExpressiveButtonColors = ExpressiveButtonColors(),
        borderWidth: CGFloat? = nil
    ) -> ExpressiveIconButtonStyle {
        ExpressiveIconButtonStyle(
            variant, size: size, width: width, shape: shape, colors: colors, borderWidth: borderWidth
        )
    }
}

/// Material 3's icon toggle button: an icon button that stays on. It is round while it is off and
/// squares up when it is turned on.
///
/// ```swift
/// Toggle(isOn: $isFavourite) {
///     Label("Favourite", systemImage: isFavourite ? "heart.fill" : "heart")
/// }
/// .toggleStyle(.expressiveIcon(.tonal))
/// ```
///
/// Only the icon is drawn, and the title is read out with whether the button is on. Use the outlined
/// glyph for off and the filled one for on, so that the state does not rest on the colour alone.
public struct ExpressiveIconToggleButtonStyle: ToggleStyle {
    /// The icon button's four: `IconToggleButton`, `FilledIconToggleButton`,
    /// `FilledTonalIconToggleButton` and `OutlinedIconToggleButton`.
    public typealias Variant = ExpressiveIconButtonStyle.Variant
    public typealias Size = ExpressiveButtonStyle.Size
    public typealias Width = ExpressiveIconButtonStyle.Width

    private let variant: Variant
    private let size: Size
    private let width: Width
    private let shape: ExpressiveButtonShape
    private let colors: ExpressiveToggleButtonColors
    private let borderWidth: CGFloat?

    /// - Parameters:
    ///   - variant: How much weight the button carries.
    ///   - size: Its height, and the icon that goes with it.
    ///   - width: How wide it is for that height.
    ///   - shape: The corners it has off, on and pressed.
    ///   - colors: Replaces some or all of the variant's colours.
    ///   - borderWidth: The width of the border while off, for a button that has one: 1 unless you say.
    ///     0 takes it away.
    public init(
        _ variant: Variant = .standard,
        size: Size = .small,
        width: Width = .uniform,
        shape: ExpressiveButtonShape = .round,
        colors: ExpressiveToggleButtonColors = ExpressiveToggleButtonColors(),
        borderWidth: CGFloat? = nil
    ) {
        self.variant = variant
        self.size = size
        self.width = width
        self.shape = shape
        self.colors = colors
        self.borderWidth = borderWidth
    }

    public func makeBody(configuration: Configuration) -> some View {
        ExpressiveTogglePress(configuration: configuration) { label, isPressed in
            Container(style: self, label: label, isOn: configuration.isOn, isPressed: isPressed)
        }
    }

    private struct Container<Content: View>: View {
        @Environment(\.expressiveColors) private var theme
        @Environment(\.expressiveContentColor) private var surrounding
        @Environment(\.expressiveCorners) private var corners
        @Environment(\.isEnabled) private var isEnabled

        let style: ExpressiveIconToggleButtonStyle
        let label: Content
        let isOn: Bool
        let isPressed: Bool

        var body: some View {
            ExpressiveIconButtonLabel(size: style.size, width: style.width) { label }
                .modifier(
                    ExpressiveButtonContainer(
                        shape: style.shape.corners(for: style.size, isPressed: isPressed, isOn: isOn, in: corners),
                        palette: style.variant.togglePalette(
                            in: theme, surrounding: surrounding,
                            isEnabled: isEnabled, isOn: isOn, overriding: style.colors
                        ),
                        borderWidth: style.borderWidth ?? 1,
                        isPressed: isPressed,
                        isOn: isOn,
                        // `DefaultEffects` here too, although the toggle button with text bounces.
                        morph: \.defaultEffects
                    )
                )
        }
    }
}

public extension ToggleStyle where Self == ExpressiveIconToggleButtonStyle {
    /// Material 3's standard icon toggle button at its default size. See
    /// ``ExpressiveIconToggleButtonStyle``.
    static var expressiveIcon: ExpressiveIconToggleButtonStyle { ExpressiveIconToggleButtonStyle() }

    /// Material 3's icon toggle button in a given emphasis, size and width. See
    /// ``ExpressiveIconToggleButtonStyle``.
    static func expressiveIcon(
        _ variant: ExpressiveIconToggleButtonStyle.Variant,
        size: ExpressiveIconToggleButtonStyle.Size = .small,
        width: ExpressiveIconToggleButtonStyle.Width = .uniform,
        shape: ExpressiveButtonShape = .round,
        colors: ExpressiveToggleButtonColors = ExpressiveToggleButtonColors(),
        borderWidth: CGFloat? = nil
    ) -> ExpressiveIconToggleButtonStyle {
        ExpressiveIconToggleButtonStyle(
            variant, size: size, width: width, shape: shape, colors: colors, borderWidth: borderWidth
        )
    }
}

/// One icon in the middle of a container of a fixed size. It does not grow with the reader's text
/// size, here as on Android.
struct ExpressiveIconButtonLabel<Content: View>: View {
    @Environment(\.expressiveButtonGroupCell) private var cell
    @Environment(\.expressiveIconButtonGivesWay) private var givesWay

    let size: ExpressiveButtonStyle.Size
    let width: ExpressiveIconButtonStyle.Width
    @ViewBuilder let content: Content

    var body: some View {
        if let cell {
            ExpressiveButtonGroupCellContent(cell: cell, isCentred: true) { icon }
        } else {
            icon
        }
    }

    private var icon: some View {
        let width = size.iconButtonWidth(width)
        return content
            .labelStyle(.iconOnly)
            .expressiveIconSize(size.iconButtonIconSize)
            .frame(minWidth: givesWay ? 0 : width, idealWidth: width, maxWidth: width)
            .frame(height: size.height)
    }
}
