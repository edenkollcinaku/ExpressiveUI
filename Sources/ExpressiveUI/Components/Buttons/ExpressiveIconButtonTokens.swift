import SwiftUI

extension ExpressiveButtonStyle.Size {
    /// `IconSize` in the icon buttons' tokens. Only small differs from ``iconSize``.
    var iconButtonIconSize: CGFloat { self == .small ? 24 : iconSize }

    /// `IconButtonDefaults.smallContainerSize(widthOption)` and its four siblings: the icon, and the
    /// token's leading and trailing space.
    func iconButtonWidth(_ width: ExpressiveIconButtonStyle.Width) -> CGFloat {
        let space: (narrow: CGFloat, uniform: CGFloat, wide: CGFloat)
        switch self {
        case .extraSmall: space = (4, 6, 10)
        case .small: space = (4, 8, 14)
        case .medium: space = (12, 16, 24)
        case .large: space = (16, 32, 48)
        case .extraLarge: space = (32, 48, 72)
        }
        switch width {
        case .narrow: return iconButtonIconSize + 2 * space.narrow
        case .uniform: return iconButtonIconSize + 2 * space.uniform
        case .wide: return iconButtonIconSize + 2 * space.wide
        }
    }
}

extension ExpressiveIconButtonStyle.Variant {
    /// `IconButtonDefaults.iconButtonColors` and its three siblings, with `outlinedIconButtonBorder`.
    ///
    /// `surrounding` is the content colour of whatever the button sits on. A button with no container
    /// takes it, border and all.
    func palette(
        in theme: ExpressiveColors,
        surrounding: Color,
        isEnabled: Bool,
        overriding colors: ExpressiveButtonColors = ExpressiveButtonColors()
    ) -> ExpressiveButtonPalette {
        let container: Color, content: Color
        switch self {
        case .standard, .outlined: (container, content) = (.clear, surrounding)
        case .filled: (container, content) = (theme.primary, theme.onPrimary)
        case .tonal: (container, content) = (theme.secondaryContainer, theme.onSecondaryContainer)
        }
        let border = colors.border ?? (self == .outlined ? surrounding : nil)
        guard isEnabled else {
            return disabledPalette(
                in: theme, content: colors.content ?? content, border: border, overriding: colors
            )
        }
        return ExpressiveButtonPalette(
            container: colors.container ?? container,
            // `contentColorFor`: a container of your own brings its own content colour, except on a
            // button that has none by default.
            content: colors.content
                ?? (self == .filled || self == .tonal ? colors.container : nil).map {
                    theme.contentColor(for: $0) ?? surrounding
                }
                ?? content,
            border: border
        )
    }

    /// `IconButtonDefaults.filledIconToggleButtonColors` and its siblings: the vibrant ones where
    /// there are two sets, which is what the toggle buttons that change shape default to.
    func togglePalette(
        in theme: ExpressiveColors,
        surrounding: Color,
        isEnabled: Bool,
        isOn: Bool,
        overriding colors: ExpressiveToggleButtonColors = ExpressiveToggleButtonColors()
    ) -> ExpressiveButtonPalette {
        let border = isOn ? nil : colors.border ?? (self == .outlined ? theme.outlineVariant : nil)
        guard isEnabled else {
            return disabledPalette(
                in: theme, content: colors.content ?? theme.onSurface, border: border,
                overriding: ExpressiveButtonColors(
                    disabledContainer: colors.disabledContainer,
                    disabledContent: colors.disabledContent,
                    disabledBorder: isOn ? nil : colors.disabledBorder
                )
            )
        }
        let off: ExpressiveButtonPalette, on: ExpressiveButtonPalette
        switch self {
        case .standard:
            off = ExpressiveButtonPalette(container: .clear, content: theme.onSurfaceVariant)
            on = ExpressiveButtonPalette(container: .clear, content: theme.primary)
        case .filled: (off, on) = ExpressiveToggleButtonStyle.Variant.filled.pair(in: theme)
        case .tonal: (off, on) = ExpressiveToggleButtonStyle.Variant.tonal.pair(in: theme)
        case .outlined: (off, on) = ExpressiveToggleButtonStyle.Variant.outlined.pair(in: theme)
        }
        // `contentColorFor` again. Off, Compose asks it for the tonal button only.
        guard isOn else {
            return ExpressiveButtonPalette(
                container: colors.container ?? off.container,
                content: colors.content
                    ?? (self == .tonal ? colors.container : nil).map { theme.contentColor(for: $0) ?? surrounding }
                    ?? off.content,
                border: border
            )
        }
        return ExpressiveButtonPalette(
            container: colors.checkedContainer ?? on.container,
            content: colors.checkedContent
                ?? (self == .standard ? nil : colors.checkedContainer).map {
                    theme.contentColor(for: $0) ?? surrounding
                }
                ?? on.content
        )
    }

    /// Everything fades to `onSurface`, except that a button with no container of its own fades the
    /// colour it already had. `DisabledOpacity` is the border's as well as the icon's.
    private func disabledPalette(
        in theme: ExpressiveColors,
        content: Color,
        border: Color?,
        overriding colors: ExpressiveButtonColors
    ) -> ExpressiveButtonPalette {
        let faded = ExpressiveStateOpacity.disabledContent
        let hasContainer = self == .filled || self == .tonal
        return ExpressiveButtonPalette(
            container: colors.disabledContainer
                ?? (hasContainer ? theme.onSurface.opacity(ExpressiveStateOpacity.disabledContainer) : .clear),
            content: colors.disabledContent ?? (hasContainer ? theme.onSurface : content).opacity(faded),
            border: colors.disabledBorder ?? border?.opacity(faded)
        )
    }
}
