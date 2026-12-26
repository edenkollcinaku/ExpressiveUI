import SwiftUI

// Ported from `TimePickerState` in Compose Material3's `TimePicker.kt`.

/// Which half of the time is being chosen. Compose's `TimePickerSelectionMode`.
public enum ExpressiveTimePickerSelection: Hashable, Sendable {
    case hour, minute
}

/// The time in a time picker, and which half of it is being chosen. Compose's `TimePickerState`.
///
/// ```swift
/// @StateObject private var time = ExpressiveTimePickerState(hour: 7, minute: 30)
///
/// ExpressiveTimePicker(state: time)
/// ExpressiveTimeInput(state: time)
/// ```
///
/// One state can be shared by a dial, a pair of fields and a pair of wheels, which is how the button in a
/// dialog changes from one to another without losing the time. If all you want is the time, give the
/// picker a binding instead.
@MainActor
public final class ExpressiveTimePickerState: ObservableObject {
    /// 0 to 23, whichever clock is shown. Always a valid hour: see ``hourInput``.
    @Published public var hour: Int {
        didSet {
            // A published property hears of what is set here as well.
            guard 0...23 ~= hour else { hour = min(max(hour, 0), 23); return }
            typedHour = hour
        }
    }

    /// 0 to 59. Always a valid minute: see ``minuteInput``.
    @Published public var minute: Int {
        didSet {
            guard 0...59 ~= minute else { minute = min(max(minute, 0), 59); return }
            typedMinute = minute
        }
    }

    /// What has been typed for the hour, on the 24-hour clock. It need not be an hour: with 45 typed it
    /// is 45, or 57 if it is afternoon on a 12-hour clock, and ``hour`` is what it was before.
    ///
    /// A field of your own sets this. If it is an hour, ``hour`` is that from then on.
    public var hourInput: Int {
        get { typedHour }
        set { if isValid(hour: newValue) { hour = newValue } else { typedHour = newValue } }
    }

    /// What has been typed for the minute, which need not be one either.
    public var minuteInput: Int {
        get { typedMinute }
        set { if 0...59 ~= newValue { minute = newValue } else { typedMinute = newValue } }
    }

    @Published private var typedHour: Int
    @Published private var typedMinute: Int

    /// Whether there are 24 hours on the clock, or 12 and a choice of AM or PM.
    @Published public var is24Hour: Bool {
        // A 15 that was no hour with AM beside it is one now.
        didSet { if typedHour != hour, isHourValid { hour = typedHour } }
    }

    /// Which half of the time is being chosen.
    @Published public var selection: ExpressiveTimePickerSelection

    /// - Parameters:
    ///   - hour: 0 to 23, whichever clock is shown.
    ///   - minute: 0 to 59.
    ///   - is24Hour: Nil for the reader's own setting.
    ///   - selection: Which half is chosen first.
    public init(
        hour: Int, minute: Int, is24Hour: Bool? = nil, selection: ExpressiveTimePickerSelection = .hour
    ) {
        let hour = min(max(hour, 0), 23)
        let minute = min(max(minute, 0), 59)
        self.hour = hour
        self.minute = minute
        typedHour = hour
        typedMinute = minute
        self.is24Hour = is24Hour ?? Locale.autoupdatingCurrent.timePickerHas24Hours
        self.selection = selection
    }

    /// Whether it is noon or later.
    public var isPM: Bool { hour >= 12 }

    /// Whether what has been typed for the hour is one.
    public var isHourValid: Bool { isValid(hour: hourInput) }

    /// Whether what has been typed for the minute is one.
    public var isMinuteValid: Bool { 0...59 ~= minuteInput }

    /// Whether what has been typed is a time. False is a reason to disable the button that accepts it:
    /// ``hour`` and ``minute`` are then still what they were.
    public var isInputValid: Bool { isHourValid && isMinuteValid }
}

extension ExpressiveTimePickerState {
    /// Half a day either way is not among them: a typed 15 is no hour on a 12-hour clock.
    func isValid(hour: Int) -> Bool {
        if is24Hour { return 0...23 ~= hour }
        return isPM ? 12...23 ~= hour : 0...11 ~= hour
    }

    /// The hour as the clock in use writes it.
    var hourForDisplay: Int { Self.hourForDisplay(hour, is24Hour: is24Hour) }

    nonisolated static func hourForDisplay(_ hour: Int, is24Hour: Bool) -> Int {
        if is24Hour { return hour }
        return hour % 12 == 0 ? 12 : hour % 12
    }

    /// What a field says: the time, or in place of it what has been typed, which in the afternoon is 15
    /// for an ``hourInput`` of 27. A field has room for two digits.
    func input(for field: ExpressiveTimePickerSelection) -> Int {
        guard !isValid(field) else { return field == .hour ? hourForDisplay : minute }
        let typed = field == .minute ? minuteInput : !is24Hour && isPM && hourInput > 23 ? hourInput - 12 : hourInput
        return min(max(typed, 0), 99)
    }

    /// Takes over what has been typed. It becomes the time only if it is one.
    func enter(_ value: Int, for field: ExpressiveTimePickerSelection) {
        if field == .hour { hourInput = value } else { minuteInput = value }
    }

    func isValid(_ field: ExpressiveTimePickerSelection) -> Bool {
        field == .hour ? isHourValid : isMinuteValid
    }

    func value(of field: ExpressiveTimePickerSelection) -> Int {
        field == .hour ? hour : minute
    }

    /// Forgets what has been typed that is no time, once there is no field to show it in.
    func discardInvalidInput() {
        if typedHour != hour { typedHour = hour }
        if typedMinute != minute { typedMinute = minute }
    }

    /// Changes from AM to PM or back. A typed hour that is not one has no other half of the day to go to.
    func setPM(_ isPM: Bool) {
        guard isPM != self.isPM, isHourValid else { return }
        hour += isPM ? 12 : -12
    }
}

extension Locale {
    /// The setting under Date & Time counts here as well as the region.
    var timePickerHas24Hours: Bool {
        switch hourCycle {
        case .zeroToTwentyThree, .oneToTwentyFour: return true
        default: return false
        }
    }
}
