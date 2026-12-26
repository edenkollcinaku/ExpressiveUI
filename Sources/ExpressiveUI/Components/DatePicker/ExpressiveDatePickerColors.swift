import SwiftUI

/// Replacements for the colours of a date picker, of one date or of a range. What is left nil comes
/// from the theme. Compose's `DatePickerColors`.
///
/// ```swift
/// ExpressiveDatePicker(
///     selection: $date,
///     colors: .init(selectedDay: colors.onTertiary, selectedDayContainer: colors.tertiary)
/// )
/// ```
public struct ExpressiveDatePickerColors: Equatable, Sendable {
    /// Behind everything. `surfaceContainerHigh`.
    public var container: Color?
    /// `onSurfaceVariant`.
    public var title: Color?
    /// The headline, and the button beside it that changes the mode. `onSurfaceVariant`.
    public var headline: Color?
    /// The initials over the columns. `onSurface`.
    public var weekday: Color?
    /// The name over each month of a range picker. `onSurfaceVariant`.
    public var monthTitle: Color?
    /// The month on the button that opens the years, and the arrows. `onSurfaceVariant`.
    public var navigation: Color?

    /// `onSurfaceVariant`.
    public var year: Color?
    public var disabledYear: Color?
    /// The year it is now. The line round it is ``todayBorder``. `primary`.
    public var currentYear: Color?
    /// `onPrimary`.
    public var selectedYear: Color?
    public var disabledSelectedYear: Color?
    /// `primary`.
    public var selectedYearContainer: Color?
    public var disabledSelectedYearContainer: Color?

    /// `onSurface`.
    public var day: Color?
    public var disabledDay: Color?
    /// `onPrimary`.
    public var selectedDay: Color?
    public var disabledSelectedDay: Color?
    /// `primary`.
    public var selectedDayContainer: Color?
    public var disabledSelectedDayContainer: Color?
    /// `primary`.
    public var today: Color?
    /// The line round today, and round the year it is now. `primary`.
    public var todayBorder: Color?
    /// A day between the two ends of a range. `onSecondaryContainer`.
    public var dayInRange: Color?
    /// The band behind those days. `secondaryContainer`.
    public var dayInRangeContainer: Color?

    /// The line under the header. `outlineVariant`.
    public var divider: Color?
    /// The fields a date is typed in.
    public var textField: ExpressiveTextFieldColors

    public init(
        container: Color? = nil,
        title: Color? = nil,
        headline: Color? = nil,
        weekday: Color? = nil,
        monthTitle: Color? = nil,
        navigation: Color? = nil,
        year: Color? = nil,
        disabledYear: Color? = nil,
        currentYear: Color? = nil,
        selectedYear: Color? = nil,
        disabledSelectedYear: Color? = nil,
        selectedYearContainer: Color? = nil,
        disabledSelectedYearContainer: Color? = nil,
        day: Color? = nil,
        disabledDay: Color? = nil,
        selectedDay: Color? = nil,
        disabledSelectedDay: Color? = nil,
        selectedDayContainer: Color? = nil,
        disabledSelectedDayContainer: Color? = nil,
        today: Color? = nil,
        todayBorder: Color? = nil,
        dayInRange: Color? = nil,
        dayInRangeContainer: Color? = nil,
        divider: Color? = nil,
        textField: ExpressiveTextFieldColors = ExpressiveTextFieldColors()
    ) {
        self.container = container
        self.title = title
        self.headline = headline
        self.weekday = weekday
        self.monthTitle = monthTitle
        self.navigation = navigation
        self.year = year
        self.disabledYear = disabledYear
        self.currentYear = currentYear
        self.selectedYear = selectedYear
        self.disabledSelectedYear = disabledSelectedYear
        self.selectedYearContainer = selectedYearContainer
        self.disabledSelectedYearContainer = disabledSelectedYearContainer
        self.day = day
        self.disabledDay = disabledDay
        self.selectedDay = selectedDay
        self.disabledSelectedDay = disabledSelectedDay
        self.selectedDayContainer = selectedDayContainer
        self.disabledSelectedDayContainer = disabledSelectedDayContainer
        self.today = today
        self.todayBorder = todayBorder
        self.dayInRange = dayInRange
        self.dayInRangeContainer = dayInRangeContainer
        self.divider = divider
        self.textField = textField
    }

    func resolved(in scheme: ExpressiveColors) -> DatePickerPalette {
        // `DisabledAlpha`, which Material gives every part of a picker, containers too.
        func disabled(_ color: Color) -> Color { color.opacity(ExpressiveStateOpacity.disabledContent) }
        return DatePickerPalette(
            container: container ?? scheme.surfaceContainerHigh,
            title: title ?? scheme.onSurfaceVariant,
            headline: headline ?? scheme.onSurfaceVariant,
            weekday: weekday ?? scheme.onSurface,
            monthTitle: monthTitle ?? scheme.onSurfaceVariant,
            navigation: navigation ?? scheme.onSurfaceVariant,
            year: year ?? scheme.onSurfaceVariant,
            disabledYear: disabledYear ?? disabled(scheme.onSurfaceVariant),
            currentYear: currentYear ?? scheme.primary,
            selectedYear: selectedYear ?? scheme.onPrimary,
            disabledSelectedYear: disabledSelectedYear ?? disabled(scheme.onPrimary),
            selectedYearContainer: selectedYearContainer ?? scheme.primary,
            disabledSelectedYearContainer: disabledSelectedYearContainer ?? disabled(scheme.primary),
            day: day ?? scheme.onSurface,
            disabledDay: disabledDay ?? disabled(scheme.onSurface),
            selectedDay: selectedDay ?? scheme.onPrimary,
            disabledSelectedDay: disabledSelectedDay ?? disabled(scheme.onPrimary),
            selectedDayContainer: selectedDayContainer ?? scheme.primary,
            disabledSelectedDayContainer: disabledSelectedDayContainer ?? disabled(scheme.primary),
            today: today ?? scheme.primary,
            todayBorder: todayBorder ?? scheme.primary,
            dayInRange: dayInRange ?? scheme.onSecondaryContainer,
            dayInRangeContainer: dayInRangeContainer ?? scheme.secondaryContainer,
            divider: divider ?? scheme.outlineVariant,
            textField: textField
        )
    }
}

extension ExpressiveColors {
    /// What a day or a year is pressed in: the colour that goes with the circle under it, or without one
    /// that of the surroundings. Not the colour of the number, because each is a `Surface` in Compose and
    /// its number is painted inside that. Today is in `primary` and is still pressed in `onSurface`.
    func dayRipple(on container: Color?, in surroundings: Color) -> Color {
        container.flatMap(contentColor(for:)) ?? surroundings
    }
}

/// The overrides over the theme's colours. `DatePickerModalTokens`.
struct DatePickerPalette: Equatable {
    let container, title, headline, weekday, monthTitle, navigation: Color
    let year, disabledYear, currentYear, selectedYear, disabledSelectedYear: Color
    let selectedYearContainer, disabledSelectedYearContainer: Color
    let day, disabledDay, selectedDay, disabledSelectedDay: Color
    let selectedDayContainer, disabledSelectedDayContainer: Color
    let today, todayBorder, dayInRange, dayInRangeContainer: Color
    let divider: Color
    let textField: ExpressiveTextFieldColors

    /// `dayContentColor`. Being chosen counts for more than being in a range, and that for more than
    /// being today.
    func content(of day: DatePickerMonthModel.Day, isEnabled: Bool) -> Color {
        if day.isSelected { return isEnabled ? selectedDay : disabledSelectedDay }
        if !isEnabled { return disabledDay }
        if day.isInRange { return dayInRange }
        return day.isToday ? today : self.day
    }

    /// `dayContainerColor`.
    func container(of day: DatePickerMonthModel.Day, isEnabled: Bool) -> Color {
        guard day.isSelected else { return .clear }
        return isEnabled ? selectedDayContainer : disabledSelectedDayContainer
    }

    /// `yearContentColor`.
    func yearContent(isSelected: Bool, isCurrent: Bool, isEnabled: Bool) -> Color {
        if isSelected { return isEnabled ? selectedYear : disabledSelectedYear }
        guard isEnabled else { return disabledYear }
        return isCurrent ? currentYear : year
    }

    /// `yearContainerColor`.
    func yearContainer(isSelected: Bool, isEnabled: Bool) -> Color {
        guard isSelected else { return .clear }
        return isEnabled ? selectedYearContainer : disabledSelectedYearContainer
    }
}
