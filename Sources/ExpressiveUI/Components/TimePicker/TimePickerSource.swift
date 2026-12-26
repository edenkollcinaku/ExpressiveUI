import SwiftUI

/// Where a picker keeps its time: with the caller, whole or in part.
enum TimePickerSource {
    case state(ExpressiveTimePickerState)
    case date(Binding<Date>, is24Hour: Bool?)
    case parts(hour: Binding<Int>, minute: Binding<Int>, is24Hour: Bool?)
}

/// An hour and a minute.
struct TimePickerTime: Equatable {
    var hour: Int
    var minute: Int

    init(hour: Int, minute: Int) {
        self.hour = hour
        self.minute = minute
    }

    init(_ date: Date, in calendar: Calendar) {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        self.init(hour: parts.hour ?? 0, minute: parts.minute ?? 0)
    }

    /// The same day at this time, to the minute. A time that the clocks skip on that day is the first one
    /// after it.
    func date(on day: Date, in calendar: Calendar) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }
}

/// Gives a picker its state, and keeps the caller's bindings and that state the same.
struct TimePickerSourceReader<Content: View>: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.timeZone) private var timeZone
    @Environment(\.locale) private var locale

    let source: TimePickerSource
    @ViewBuilder let content: (ExpressiveTimePickerState) -> Content

    var body: some View {
        switch source {
        case let .state(state):
            // Another time is another picker: the hand and what is being typed belong to this one.
            content(state).id(ObjectIdentifier(state))
        case let .date(date, is24Hour):
            let calendar = calendar.timePickerCalendar(in: timeZone)
            bound(
                Binding(
                    get: { TimePickerTime(date.wrappedValue, in: calendar) },
                    set: { date.wrappedValue = $0.date(on: date.wrappedValue, in: calendar) }
                ),
                is24Hour
            )
        case let .parts(hour, minute, is24Hour):
            bound(
                Binding(
                    get: { TimePickerTime(hour: hour.wrappedValue, minute: minute.wrappedValue) },
                    set: {
                        if hour.wrappedValue != $0.hour { hour.wrappedValue = $0.hour }
                        if minute.wrappedValue != $0.minute { minute.wrappedValue = $0.minute }
                    }
                ),
                is24Hour
            )
        }
    }

    private func bound(_ time: Binding<TimePickerTime>, _ is24Hour: Bool?) -> some View {
        TimePickerBound(time: time, is24Hour: is24Hour ?? locale.timePickerHas24Hours, content: content)
    }
}

extension Calendar {
    /// The environment has the two apart, and the calendar in it has a time zone of its own.
    func timePickerCalendar(in timeZone: TimeZone) -> Calendar {
        var calendar = self
        calendar.timeZone = timeZone
        return calendar
    }
}

private struct TimePickerBound<Content: View>: View {
    let time: Binding<TimePickerTime>
    let is24Hour: Bool
    let content: (ExpressiveTimePickerState) -> Content

    @StateObject private var state: ExpressiveTimePickerState

    init(
        time: Binding<TimePickerTime>, is24Hour: Bool,
        @ViewBuilder content: @escaping (ExpressiveTimePickerState) -> Content
    ) {
        self.time = time
        self.is24Hour = is24Hour
        self.content = content
        _state = StateObject(wrappedValue: ExpressiveTimePickerState(
            hour: time.wrappedValue.hour, minute: time.wrappedValue.minute, is24Hour: is24Hour
        ))
    }

    var body: some View {
        content(state)
            .onChange(of: time.wrappedValue) { time in
                if state.hour != time.hour { state.hour = time.hour }
                if state.minute != time.minute { state.minute = time.minute }
            }
            .onChange(of: TimePickerTime(hour: state.hour, minute: state.minute)) { new in
                if time.wrappedValue != new { time.wrappedValue = new }
            }
            .onChange(of: is24Hour) { state.is24Hour = $0 }
    }
}
