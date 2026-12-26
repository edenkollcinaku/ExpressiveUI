import SwiftUI

extension ExpressiveToggleButtonStyle.Variant {
    /// `ToggleButtonDefaults.colors` and its three siblings, with `OutlinedToggleButtonDefaults.border`.
    func palette(
        in theme: ExpressiveColors,
        isEnabled: Bool,
        isOn: Bool,
        overriding colors: ExpressiveToggleButtonColors = ExpressiveToggleButtonColors()
    ) -> ExpressiveButtonPalette {
        let border = isOn ? nil : colors.border ?? (self == .outlined ? theme.outlineVariant : nil)
        guard isEnabled else {
            // `OutlinedToggleButtonDefaults` fills a disabled button with its border's colour.
            let container = self == .outlined ? theme.outlineVariant : theme.onSurface
            return ExpressiveButtonPalette(
                container: colors.disabledContainer ?? container.opacity(ExpressiveStateOpacity.disabledContainer),
                content: colors.disabledContent
                    ?? theme.onSurfaceVariant.opacity(ExpressiveStateOpacity.disabledContent),
                border: isOn ? nil : colors.disabledBorder ?? border?.opacity(0.1)
            )
        }
        let (off, on) = pair(in: theme)
        return ExpressiveButtonPalette(
            container: isOn ? colors.checkedContainer ?? on.container : colors.container ?? off.container,
            content: isOn ? colors.checkedContent ?? on.content : colors.content ?? off.content,
            border: border
        )
    }

    /// Off and on, before any override. The icon buttons' tokens name the same roles.
    func pair(
        in theme: ExpressiveColors
    ) -> (off: ExpressiveButtonPalette, on: ExpressiveButtonPalette) {
        switch self {
        case .filled:
            return (
                ExpressiveButtonPalette(container: theme.surfaceContainer, content: theme.onSurfaceVariant),
                ExpressiveButtonPalette(container: theme.primary, content: theme.onPrimary)
            )
        case .elevated:
            return (
                ExpressiveButtonPalette(container: theme.surfaceContainerLow, content: theme.primary),
                ExpressiveButtonPalette(container: theme.primary, content: theme.onPrimary)
            )
        case .tonal:
            return (
                ExpressiveButtonPalette(container: theme.secondaryContainer, content: theme.onSecondaryContainer),
                ExpressiveButtonPalette(container: theme.secondary, content: theme.onSecondary)
            )
        case .outlined:
            return (
                ExpressiveButtonPalette(container: .clear, content: theme.onSurfaceVariant),
                ExpressiveButtonPalette(container: theme.inverseSurface, content: theme.inverseOnSurface)
            )
        }
    }

    /// `ToggleButtonDefaults.elevation` and its siblings.
    var elevation: ExpressiveStateElevation? {
        switch self {
        case .filled, .tonal: return ExpressiveStateElevation(.level0, hovered: .level1)
        case .elevated: return ExpressiveStateElevation(.level1, hovered: .level2, disabled: .level0)
        case .outlined: return nil
        }
    }
}
