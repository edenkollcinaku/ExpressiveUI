import Foundation

/// Every word a date picker says or shows, for one date and for a range. Compose's `m3c_date_…` strings.
///
/// ```swift
/// var strings = ExpressiveDatePickerStrings()
/// strings.title = "Day of departure"
/// ```
///
/// The names of days and months are not among them: they come from the locale. Each of the others is
/// looked up in the app's own string catalogue, so translating it there is enough.
public struct ExpressiveDatePickerStrings: Sendable {
    // MARK: One date

    /// Over the headline of the calendar.
    public var title: LocalizedStringResource = "Select date"
    /// Over the headline of the field.
    public var inputTitle: LocalizedStringResource = "Select date"
    /// The headline of the calendar while there is no date.
    public var headline: LocalizedStringResource = "Selected date"
    /// The headline of the field while there is no date.
    public var inputHeadline: LocalizedStringResource = "Entered date"
    /// The label of the field.
    public var date: LocalizedStringResource = "Date"

    // MARK: A range

    public var rangeTitle: LocalizedStringResource = "Select dates"
    public var rangeInputTitle: LocalizedStringResource = "Enter dates"
    /// In the headline while there is no first day, and the label of its field.
    public var startDate: LocalizedStringResource = "Start date"
    /// In the headline while there is no last day, and the label of its field.
    public var endDate: LocalizedStringResource = "End date"

    // MARK: What is wrong with a date

    /// Takes the pattern, like `MM/DD/YYYY`.
    public var invalidPattern: @Sendable (_ pattern: String) -> LocalizedStringResource = {
        "Date does not match expected pattern: \($0)"
    }
    public var invalidYear: @Sendable (_ first: String, _ last: String) -> LocalizedStringResource = {
        "Date out of expected year range \($0) - \($1)"
    }
    /// For a date that cannot be selected.
    public var notAllowed: @Sendable (_ date: String) -> LocalizedStringResource = { "Date not allowed: \($0)" }
    /// For a last day before the first.
    public var invalidRange: LocalizedStringResource = "Invalid date range input"

    // MARK: For VoiceOver

    public var selectionDescription: @Sendable (_ date: String) -> LocalizedStringResource = {
        "Current selection: \($0)"
    }
    public var inputDescription: @Sendable (_ date: String) -> LocalizedStringResource = { "Entered date: \($0)" }
    /// The date there is not.
    public var noDate: LocalizedStringResource = "None"
    public var today: LocalizedStringResource = "Today"
    /// A day between the two ends of a range.
    public var inRange: LocalizedStringResource = "In range"
    public var switchToInput: LocalizedStringResource = "Switch to text input mode"
    public var switchToCalendar: LocalizedStringResource = "Switch to calendar input mode"
    public var showYears: LocalizedStringResource = "Activate to change the year"
    public var hideYears: LocalizedStringResource = "Activate to change month and date"
    public var yearsShown: LocalizedStringResource = "Year picker visible"
    public var goToYear: @Sendable (_ year: String) -> LocalizedStringResource = { "Navigate to year \($0)" }
    public var previousMonth: LocalizedStringResource = "Change to previous month"
    public var nextMonth: LocalizedStringResource = "Change to next month"
    public var scrollToPreviousMonth: LocalizedStringResource = "Scroll to show the previous month"
    public var scrollToNextMonth: LocalizedStringResource = "Scroll to show the next month"

    public init() {}
}

extension LocalizedStringResource {
    /// The words themselves, in the language of the view rather than of the app.
    func string(in locale: Locale) -> String {
        var resource = self
        resource.locale = locale
        return String(localized: resource)
    }
}
