import SwiftUI

// The numbers and colours of the button in one place, for the button itself and for whatever is made of
// it: a group, a split button, a dialog's actions. The toggle button and the icon buttons share the
// sizes and corners here, and have their own colours in a file each.

// MARK: - Sizes

extension ExpressiveButtonStyle {
    /// `ButtonDefaults.MinWidth`. A toggle button has none.
    static let minimumWidth: CGFloat = 58
}

extension ExpressiveButtonStyle.Size {
    /// `ContainerHeight`, which `ButtonSmallTokens` and `SmallIconButtonTokens` agree on, as do the
    /// four other pairs.
    var height: CGFloat {
        switch self {
        case .extraSmall: return 32
        case .small: return 40
        case .medium: return 56
        case .large: return 96
        case .extraLarge: return 136
        }
    }

    /// `ButtonDefaults.contentPaddingFor`. The vertical part only shows once the text has outgrown
    /// the height. Extra small is 12 at the sides where its token says 16: Compose overrides the token
    /// until it is corrected.
    var contentPadding: EdgeInsets {
        let (horizontal, vertical): (CGFloat, CGFloat)
        switch self {
        case .extraSmall: (horizontal, vertical) = (12, 6)
        case .small: (horizontal, vertical) = (16, 10)
        case .medium: (horizontal, vertical) = (24, 16)
        case .large: (horizontal, vertical) = (48, 32)
        case .extraLarge: (horizontal, vertical) = (64, 48)
        }
        return EdgeInsets(top: vertical, leading: horizontal, bottom: vertical, trailing: horizontal)
    }

    /// `ButtonDefaults.iconSizeFor`: `IconSize`.
    var iconSize: CGFloat {
        switch self {
        case .extraSmall, .small: return 20
        case .medium: return 24
        case .large: return 32
        case .extraLarge: return 40
        }
    }

    /// `ButtonDefaults.iconSpacingFor`: `IconLabelSpace`, except at extra small, where Compose
    /// overrides the token's 8.
    var iconSpacing: CGFloat {
        switch self {
        case .extraSmall: return 4
        case .small, .medium: return 8
        case .large: return 12
        case .extraLarge: return 16
        }
    }

    /// `ButtonDefaults.textStyleFor`.
    var textStyle: KeyPath<ExpressiveTypography, ExpressiveTextStyle> {
        switch self {
        case .extraSmall, .small: return \.labelLarge
        case .medium: return \.titleMedium
        case .large: return \.headlineSmall
        case .extraLarge: return \.headlineLarge
        }
    }

    /// `PressedContainerShape`: 8, 8, 12, 16 and 16. The icon buttons' is the same.
    var pressedCorner: KeyPath<ExpressiveCornerScale, ExpressiveCorner> {
        switch self {
        case .extraSmall, .small: return \.small
        case .medium: return \.medium
        case .large, .extraLarge: return \.large
        }
    }

    /// `ContainerShapeSquare`: 12, 12, 16, 28 and 28. What a round toggle button turns into as well.
    var squareCorner: KeyPath<ExpressiveCornerScale, ExpressiveCorner> {
        switch self {
        case .extraSmall, .small: return \.medium
        case .medium: return \.large
        case .large, .extraLarge: return \.extraLarge
        }
    }

    /// The radius at which a round corner touches the corner of the label. A label of many lines makes
    /// the button tall, and half of that would cut into the words. Compose lets it, and clips them.
    var roundCornerLimit: CGFloat {
        let (side, top) = (contentPadding.leading, contentPadding.top)
        return side + top + (2 * side * top).squareRoot()
    }
}

extension ExpressiveButtonShape {
    /// The corners in one state. A press wins over being on, as `shapeByInteraction` has it.
    func corners(
        for size: ExpressiveButtonStyle.Size,
        isPressed: Bool,
        isOn: Bool = false,
        in scale: ExpressiveCornerScale
    ) -> ExpressiveCornerShape {
        let square = ExpressiveCornerShape(scale[keyPath: size.squareCorner])
        let pressed = ExpressiveCornerShape(scale[keyPath: size.pressedCorner])
        var full = ExpressiveCornerShape(.full)
        full.maximumRadius = size.roundCornerLimit
        switch self {
        case .round: return isPressed ? pressed : isOn ? square : full
        case .square: return isPressed ? pressed : isOn ? full : square
        case let .custom(resting, customPressed, customChecked):
            return isPressed ? customPressed ?? pressed : isOn ? customChecked ?? square : resting
        }
    }
}

// MARK: - Colours

/// What a button is painted with in one state.
struct ExpressiveButtonPalette: Equatable {
    var container: Color
    var content: Color
    /// Nil for a button with no border.
    var border: Color?
}

extension ExpressiveButtonStyle.Variant {
    /// `ButtonDefaults.buttonColors` and its four siblings, with `outlinedButtonBorder`.
    func palette(
        in theme: ExpressiveColors,
        isEnabled: Bool,
        overriding colors: ExpressiveButtonColors = ExpressiveButtonColors()
    ) -> ExpressiveButtonPalette {
        guard isEnabled else {
            let standard = disabledPalette(in: theme)
            return ExpressiveButtonPalette(
                container: colors.disabledContainer ?? standard.container,
                content: colors.disabledContent ?? standard.content,
                border: colors.disabledBorder ?? colors.border?.opacity(0.1) ?? standard.border
            )
        }
        let standard = palette(in: theme)
        return ExpressiveButtonPalette(
            container: colors.container ?? standard.container,
            content: colors.content ?? standard.content,
            border: colors.border ?? standard.border
        )
    }

    private func palette(in theme: ExpressiveColors) -> ExpressiveButtonPalette {
        switch self {
        case .filled:
            return ExpressiveButtonPalette(container: theme.primary, content: theme.onPrimary)
        case .elevated:
            return ExpressiveButtonPalette(container: theme.surfaceContainerLow, content: theme.primary)
        case .tonal:
            return ExpressiveButtonPalette(container: theme.secondaryContainer, content: theme.onSecondaryContainer)
        case .outlined:
            return ExpressiveButtonPalette(
                container: .clear, content: theme.onSurfaceVariant, border: theme.outlineVariant
            )
        case .text:
            // `TextButtonTokens.LabelColor` is `onSurfaceVariant`. Compose paints `primary` instead,
            // until the token is corrected.
            return ExpressiveButtonPalette(container: .clear, content: theme.primary)
        }
    }

    private func disabledPalette(in theme: ExpressiveColors) -> ExpressiveButtonPalette {
        let content = theme.onSurfaceVariant.opacity(ExpressiveStateOpacity.disabledContent)
        switch self {
        case .filled, .elevated:
            return ExpressiveButtonPalette(
                container: theme.onSurface.opacity(ExpressiveStateOpacity.disabledContainer), content: content
            )
        case .tonal:
            // `FilledTonalButtonTokens` was not redrawn with the others and still has the older pair.
            return ExpressiveButtonPalette(
                container: theme.onSurface.opacity(0.12),
                content: theme.onSurface.opacity(ExpressiveStateOpacity.disabledContent)
            )
        case .outlined:
            // `OutlinedButtonTokens.DisabledContainerOpacity`, which is what Compose fades the border by.
            return ExpressiveButtonPalette(
                container: .clear, content: content, border: theme.outlineVariant.opacity(0.1)
            )
        case .text:
            return ExpressiveButtonPalette(container: .clear, content: content)
        }
    }

    /// `ButtonDefaults.buttonElevation` and its siblings. The pointer raises a button by one level.
    var elevation: ExpressiveStateElevation? {
        switch self {
        case .filled, .tonal: return ExpressiveStateElevation(.level0, hovered: .level1)
        case .elevated: return ExpressiveStateElevation(.level1, hovered: .level2, disabled: .level0)
        case .outlined, .text: return nil
        }
    }
}
