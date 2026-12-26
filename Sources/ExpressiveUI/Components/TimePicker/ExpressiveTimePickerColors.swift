import SwiftUI

/// The look of a time picker.
public enum ExpressiveTimePickerVariant: CaseIterable, Sendable {
    /// Compose's `TimePicker(state)`.
    case standard
    /// Expressive's: larger boxes with rounder corners, the lightest surface under all of it and a
    /// border around the half of the time that is being chosen. What Compose draws once it is given
    /// `TimePickerDefaults.shapes()`.
    case vibrant
}

/// The colours of a time picker, whichever way the time is entered. What is left nil comes from the
/// theme and from the picker's ``ExpressiveTimePickerVariant``. Compose's `TimePickerColors` and
/// `TimeInputColors`.
///
/// ```swift
/// ExpressiveTimePicker(state: time, colors: .init(selector: .teal))
/// ```
public struct ExpressiveTimePickerColors: Equatable, Sendable {
    /// What a dialog is drawn on. A picker on a page draws nothing behind itself.
    /// `surfaceContainerHigh`, or `surfaceContainer` where it is vibrant.
    public var container: Color?
    /// The face of the clock. `surfaceContainerHighest`, or `surfaceContainerLowest`.
    public var clockDial: Color?
    /// The numbers on it. `onSurface`.
    public var clockDialContent: Color?
    /// What of them is under the hand. `onPrimary`.
    public var clockDialSelectedContent: Color?
    /// The hand. `primary`.
    public var selector: Color?
    /// AM or PM, whichever it is not. `surfaceContainerLowest`.
    public var periodContainer: Color?
    /// `onSurfaceVariant`.
    public var periodContent: Color?
    /// AM or PM, whichever it is. `primaryContainer`.
    public var periodSelectedContainer: Color?
    /// `onPrimaryContainer`.
    public var periodSelectedContent: Color?
    /// The box for the half of the time that is not being chosen. `surfaceContainerHighest`, or
    /// `surfaceContainerLowest`.
    public var timeContainer: Color?
    /// `onSurface`.
    public var timeContent: Color?
    /// The box for the half that is. `primaryContainer`, or `surfaceContainerLowest`.
    public var timeSelectedContainer: Color?
    /// `onPrimaryContainer`, or `primary`.
    public var timeSelectedContent: Color?
    /// The fields of an ``ExpressiveTimeInput``, over what the four above make of them: only
    /// `container`, `indicator`, `text` and the cursors have anything to colour. Compose's
    /// `timeTextFieldColors`.
    public var textField = ExpressiveTextFieldColors()

    public init(
        container: Color? = nil,
        clockDial: Color? = nil,
        clockDialContent: Color? = nil,
        clockDialSelectedContent: Color? = nil,
        selector: Color? = nil,
        periodContainer: Color? = nil,
        periodContent: Color? = nil,
        periodSelectedContainer: Color? = nil,
        periodSelectedContent: Color? = nil,
        timeContainer: Color? = nil,
        timeContent: Color? = nil,
        timeSelectedContainer: Color? = nil,
        timeSelectedContent: Color? = nil,
        textField: ExpressiveTextFieldColors = ExpressiveTextFieldColors()
    ) {
        self.container = container
        self.clockDial = clockDial
        self.clockDialContent = clockDialContent
        self.clockDialSelectedContent = clockDialSelectedContent
        self.selector = selector
        self.periodContainer = periodContainer
        self.periodContent = periodContent
        self.periodSelectedContainer = periodSelectedContainer
        self.periodSelectedContent = periodSelectedContent
        self.timeContainer = timeContainer
        self.timeContent = timeContent
        self.timeSelectedContainer = timeSelectedContainer
        self.timeSelectedContent = timeSelectedContent
        self.textField = textField
    }
}

extension ExpressiveTimePickerColors {
    /// The same for a pair of fields. The one that is not being typed in is drawn as a box, in the colours
    /// a field without the keyboard has.
    var forFields: Self {
        var colors = self
        colors.timeContainer = textField.container.unfocused ?? timeContainer
        colors.timeContent = textField.text.unfocused ?? timeContent
        colors.timeSelectedContainer = textField.container.focused ?? timeSelectedContainer
        colors.timeSelectedContent = textField.text.focused ?? timeSelectedContent
        return colors
    }
}

/// Every colour of a time picker, settled. `defaultTimePickerColors`, `defaultVibrantTimePickerColors`
/// and their two `TimeInputColors`.
struct TimePickerPalette: Equatable {
    var container: Color
    var clockDial: Color
    var clockDialContent: Color
    var clockDialSelectedContent: Color
    var selector: Color
    /// What the hand is drawn at as a whole. Less than 1 on a picker that is disabled.
    var selectorOpacity: Double
    var period: ExpressiveToggleButtonColors
    var time: Box
    var selectedTime: Box
    var separator: Color
    var textField: ExpressiveTextFieldColors
    var supportingText: Color
    var supportingError: Color

    /// A box with one half of the time in it.
    struct Box: Equatable {
        var container: Color
        var content: Color
        /// Only the vibrant one that is being chosen has a border.
        var border: Color?
    }

    init(
        _ colors: ExpressiveTimePickerColors, variant: ExpressiveTimePickerVariant, isEnabled: Bool = true,
        in scheme: ExpressiveColors
    ) {
        let isVibrant = variant == .vibrant
        container = colors.container ?? (isVibrant ? scheme.surfaceContainer : scheme.surfaceContainerHigh)
        clockDial = colors.clockDial ?? (isVibrant ? scheme.surfaceContainerLowest : scheme.surfaceContainerHighest)
        clockDialContent = colors.clockDialContent ?? scheme.onSurface
        clockDialSelectedContent = colors.clockDialSelectedContent ?? scheme.onPrimary
        selector = colors.selector ?? scheme.primary
        selectorOpacity = 1
        period = ExpressiveToggleButtonColors(
            container: colors.periodContainer ?? scheme.surfaceContainerLowest,
            content: colors.periodContent ?? scheme.onSurfaceVariant,
            checkedContainer: colors.periodSelectedContainer ?? scheme.primaryContainer,
            checkedContent: colors.periodSelectedContent ?? scheme.onPrimaryContainer
        )
        time = Box(
            container: colors.timeContainer
                ?? (isVibrant ? scheme.surfaceContainerLowest : scheme.surfaceContainerHighest),
            content: colors.timeContent ?? scheme.onSurface
        )
        selectedTime = Box(
            container: colors.timeSelectedContainer
                ?? (isVibrant ? scheme.surfaceContainerLowest : scheme.primaryContainer),
            content: colors.timeSelectedContent ?? (isVibrant ? scheme.primary : scheme.onPrimaryContainer),
            border: isVibrant ? scheme.primary : nil
        )
        separator = scheme.onSurface
        supportingText = scheme.onSurfaceVariant
        supportingError = scheme.error

        textField = colors.textField
        // The container and the border go by the focus, and the text by which half is being chosen.
        textField.container.unfocused = time.container
        textField.container.focused = selectedTime.container
        textField.container.error = textField.container.error ?? scheme.errorContainer
        textField.indicator.unfocused = textField.indicator.unfocused ?? (isVibrant ? .clear : scheme.outline)
        textField.indicator.focused = textField.indicator.focused ?? (isVibrant ? scheme.primary : scheme.outline)
        textField.text.unfocused = selectedTime.content
        textField.text.focused = selectedTime.content
        textField.text.error = textField.text.error ?? scheme.error
        // `cursorBrush`, which does not ask whether there is an error.
        textField.cursor = textField.cursor ?? (isVibrant ? selectedTime.content : scheme.primary)
        textField.errorCursor = textField.errorCursor ?? textField.cursor

        // Compose has no disabled time picker. This is what its other components make of it.
        guard !isEnabled else { return }
        let content = scheme.onSurface.opacity(ExpressiveStateOpacity.disabledContent)
        let surface = scheme.onSurface.opacity(ExpressiveStateOpacity.disabledContainer)
        clockDial = surface
        clockDialContent = content
        clockDialSelectedContent = scheme.surface
        selector = scheme.onSurface
        selectorOpacity = ExpressiveStateOpacity.disabledContent
        time = Box(container: surface, content: content)
        selectedTime = Box(container: surface, content: content)
        separator = content
        supportingText = content
        supportingError = content
        textField.container.disabled = textField.container.disabled ?? surface
        textField.indicator.disabled = textField.indicator.disabled ?? .clear
        textField.text.disabled = textField.text.disabled ?? content
    }

    /// The box for half of the time. One with something in it that is no hour or no minute is in error.
    func box(isSelected: Bool, isValid: Bool, in scheme: ExpressiveColors) -> Box {
        var box = isSelected ? selectedTime : time
        guard !isValid else { return box }
        box.container = scheme.errorContainer
        box.content = scheme.onErrorContainer
        if box.border != nil { box.border = scheme.error }
        return box
    }
}
