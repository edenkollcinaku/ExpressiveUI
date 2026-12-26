import Foundation

/// Every word a time picker says or shows. Compose's `m3c_time_picker_…` strings.
///
/// ```swift
/// var strings = ExpressiveTimePickerStrings()
/// strings.title = "Wake me at"
/// ```
///
/// Each of them is looked up in the app's own string catalogue, so translating it there is enough.
public struct ExpressiveTimePickerStrings: Sendable {
    /// Over the dial in a dialog, and over the wheels.
    public var title: LocalizedStringResource = "Select Time"
    /// Over the fields.
    public var inputTitle: LocalizedStringResource = "Enter Time"

    /// Nil for the locale's own.
    public var am: LocalizedStringResource?
    /// Nil for the locale's own.
    public var pm: LocalizedStringResource?

    /// Under the field for the hour.
    public var hour: LocalizedStringResource = "Hour"
    /// Under the field for the minute.
    public var minute: LocalizedStringResource = "Minute"

    // MARK: What is wrong with a time

    /// On a 12-hour clock.
    public var invalidHour: LocalizedStringResource = "Hour must be 1–12"
    /// On a 24-hour clock.
    public var invalidHour24: LocalizedStringResource = "Hour must be 0–23"
    public var invalidMinute: LocalizedStringResource = "Minute must be 0–59"

    // MARK: For VoiceOver

    /// An hour on a 12-hour clock.
    public var hourValue: @Sendable (_ hour: Int) -> LocalizedStringResource = { "\($0) o'clock" }
    /// An hour on a 24-hour clock.
    public var hourValue24: @Sendable (_ hour: Int) -> LocalizedStringResource = { "\($0) hours" }
    public var minuteValue: @Sendable (_ minute: Int) -> LocalizedStringResource = { "\($0) minutes" }
    public var selectHour: LocalizedStringResource = "Select hour"
    public var selectMinute: LocalizedStringResource = "Select minutes"
    /// The field the hour is typed in.
    public var hourField: LocalizedStringResource = "for hour"
    /// The field the minute is typed in.
    public var minuteField: LocalizedStringResource = "for minutes"
    public var selectPeriod: LocalizedStringResource = "Select AM or PM"
    public var switchToInput: LocalizedStringResource = "Switch to text input mode"
    public var switchToClock: LocalizedStringResource = "Switch to clock mode"
    public var switchToScroll: LocalizedStringResource = "Switch to scroll mode"

    public init() {}
}

extension ExpressiveTimePickerStrings {
    func value(_ value: Int, of field: ExpressiveTimePickerSelection, is24Hour: Bool) -> LocalizedStringResource {
        guard field == .hour else { return minuteValue(value) }
        return is24Hour ? hourValue24(value) : hourValue(value)
    }

    func error(in field: ExpressiveTimePickerSelection, is24Hour: Bool) -> LocalizedStringResource {
        guard field == .hour else { return invalidMinute }
        return is24Hour ? invalidHour24 : invalidHour
    }
}
