import SwiftUI

/// The colours of a text field, part by part and state by state. Compose's `TextFieldColors`.
///
/// Leave a colour out and it comes from the theme, so an override is only as long as what it changes:
///
/// ```swift
/// var colors = ExpressiveTextFieldColors()
/// colors.indicator.focused = .orange
/// colors.cursor = .orange
/// ```
///
/// ``tonal`` is the set Expressive recommends together with a rounded shape.
public struct ExpressiveTextFieldColors: Equatable, Sendable {
    /// One part's colour in each of the four states Compose tells apart. Disabled wins over error,
    /// and error over focused.
    public struct States: Equatable, Sendable {
        public var unfocused: Color?
        public var focused: Color?
        public var disabled: Color?
        public var error: Color?

        public init(unfocused: Color? = nil, focused: Color? = nil, disabled: Color? = nil, error: Color? = nil) {
            self.unfocused = unfocused
            self.focused = focused
            self.disabled = disabled
            self.error = error
        }

        subscript(state: ExpressiveTextFieldState) -> Color? {
            switch state {
            case .unfocused: return unfocused
            case .focused: return focused
            case .disabled: return disabled
            case .error: return error
            }
        }
    }

    /// What the field is drawn on.
    public var container = States()
    /// The line under a filled field, the border of an outlined one.
    public var indicator = States()
    /// The text being typed.
    public var text = States()
    public var label = States()
    public var placeholder = States()
    public var leadingIcon = States()
    public var trailingIcon = States()
    public var prefix = States()
    public var suffix = States()
    public var supportingText = States()
    /// The caret. The platform draws the selection and its handles in the same colour.
    public var cursor: Color?
    /// The caret of a field in error.
    public var errorCursor: Color?

    private(set) var isTonal = false

    /// Everything from the theme.
    public init() {}

    /// Expressive's own set: `TextFieldDefaults.tonalColors()` on a filled field, a surface without
    /// a line under it, and `OutlinedTextFieldDefaults.tonalColors()` on an outlined one, which is
    /// filled and barely bordered. Pair it with a corner of 12, Compose's `roundedShape`.
    public static let tonal: ExpressiveTextFieldColors = {
        var colors = ExpressiveTextFieldColors()
        colors.isTonal = true
        return colors
    }()

    /// Every colour of a field in `state`, the overrides over the theme's.
    func resolved(
        for state: ExpressiveTextFieldState, variant: ExpressiveTextFieldVariant, in scheme: ExpressiveColors
    ) -> ExpressiveTextFieldPalette {
        var palette = isTonal
            ? ExpressiveTextFieldPalette(tonal: variant, state: state, in: scheme)
            : ExpressiveTextFieldPalette(variant, state: state, in: scheme)
        palette.container = container[state] ?? palette.container
        palette.indicator = indicator[state] ?? palette.indicator
        palette.text = text[state] ?? palette.text
        palette.label = label[state] ?? palette.label
        palette.placeholder = placeholder[state] ?? palette.placeholder
        palette.leadingIcon = leadingIcon[state] ?? palette.leadingIcon
        palette.trailingIcon = trailingIcon[state] ?? palette.trailingIcon
        palette.prefix = prefix[state] ?? palette.prefix
        palette.suffix = suffix[state] ?? palette.suffix
        palette.supportingText = supportingText[state] ?? palette.supportingText
        return palette
    }

    /// `cursorColor`, which asks only whether the field is in error.
    func resolvedCursor(isError: Bool, in scheme: ExpressiveColors) -> Color {
        isError ? errorCursor ?? scheme.error : cursor ?? scheme.primary
    }
}

/// Which of its four colours a part takes.
enum ExpressiveTextFieldState: CaseIterable {
    case unfocused, focused, disabled, error

    init(isEnabled: Bool, isError: Bool, isFocused: Bool) {
        if !isEnabled {
            self = .disabled
        } else if isError {
            self = .error
        } else {
            self = isFocused ? .focused : .unfocused
        }
    }
}

/// The ten colours a field is drawn in at one moment.
struct ExpressiveTextFieldPalette: Equatable {
    var container: Color
    var indicator: Color
    var text: Color
    var label: Color
    var placeholder: Color
    var leadingIcon: Color
    var trailingIcon: Color
    var prefix: Color
    var suffix: Color
    var supportingText: Color

    /// `defaultTextFieldColors` and `defaultOutlinedTextFieldColors`: `FilledTextFieldTokens` and
    /// `OutlinedTextFieldTokens`.
    ///
    /// A disabled filled field keeps its container. The tokens name another, `onSurface` at 4%, and
    /// Compose does not read it.
    init(_ variant: ExpressiveTextFieldVariant, state: ExpressiveTextFieldState, in scheme: ExpressiveColors) {
        let quiet = scheme.onSurfaceVariant
        let disabled = scheme.onSurface.opacity(ExpressiveStateOpacity.disabledContent)

        container = variant == .filled ? scheme.surfaceContainerHighest : .clear
        indicator = variant == .filled ? quiet : scheme.outline
        text = scheme.onSurface
        label = quiet
        placeholder = quiet
        leadingIcon = quiet
        trailingIcon = quiet
        prefix = quiet
        suffix = quiet
        supportingText = quiet

        switch state {
        case .unfocused:
            break
        case .focused:
            indicator = scheme.primary
            label = scheme.primary
        case .error:
            indicator = scheme.error
            label = scheme.error
            trailingIcon = scheme.error
            supportingText = scheme.error
        case .disabled:
            indicator = variant == .filled ? disabled : scheme.onSurface.opacity(0.12)
            text = disabled
            label = disabled
            placeholder = disabled
            leadingIcon = disabled
            trailingIcon = disabled
            prefix = quiet.opacity(ExpressiveStateOpacity.disabledContent)
            suffix = quiet.opacity(ExpressiveStateOpacity.disabledContent)
            supportingText = disabled
        }
    }

    /// `tonalTextFieldColors` and `tonalOutlinedTextFieldColors`.
    init(tonal variant: ExpressiveTextFieldVariant, state: ExpressiveTextFieldState, in scheme: ExpressiveColors) {
        let quiet = scheme.onSurfaceVariant
        let faded = quiet.opacity(ExpressiveStateOpacity.disabledContent)

        container = variant == .filled ? scheme.surfaceContainer : scheme.onPrimary
        indicator = variant == .filled ? .clear : scheme.outlineVariant
        text = scheme.onSurface
        label = quiet
        placeholder = quiet
        leadingIcon = quiet
        trailingIcon = quiet
        prefix = quiet
        suffix = quiet
        supportingText = scheme.onBackground

        switch state {
        case .unfocused:
            break
        case .focused:
            text = scheme.onBackground
            prefix = scheme.onBackground
            suffix = scheme.onBackground
        case .error:
            container = scheme.errorContainer
            indicator = variant == .filled ? .clear : scheme.error
            text = scheme.onBackground
            label = scheme.error
            trailingIcon = scheme.error
            supportingText = scheme.error
        case .disabled:
            container = container.opacity(ExpressiveStateOpacity.disabledContent)
            text = scheme.onSurface.opacity(ExpressiveStateOpacity.disabledContent)
            label = faded
            placeholder = faded
            leadingIcon = faded
            trailingIcon = faded
            prefix = faded
            suffix = faded
            supportingText = scheme.onBackground.opacity(ExpressiveStateOpacity.disabledContent)
        }
    }
}
