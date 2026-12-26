import SwiftUI

/// What everything in a picker needs to know, gathered once by the picker. Plain values, so a part that
/// is given the same again is not drawn again.
struct DatePickerTheme: Equatable {
    let palette: DatePickerPalette
    let words: Words

    /// What the days are called, looked up once for all of them.
    struct Words: Equatable {
        let today, inRange, startDate, endDate: String

        init(_ strings: ExpressiveDatePickerStrings, in locale: Locale) {
            today = strings.today.string(in: locale)
            inRange = strings.inRange.string(in: locale)
            startDate = strings.startDate.string(in: locale)
            endDate = strings.endDate.string(in: locale)
        }

        /// "Start date, Today, Saturday, August 15, 2026". `dayContentDescription`.
        func description(of day: DatePickerMonthModel.Day) -> String {
            var parts: [String] = []
            switch day.end {
            case .start?: parts.append(startDate)
            case .end?: parts.append(endDate)
            case nil: if day.isInRange { parts.append(inRange) }
            }
            if day.isToday { parts.append(today) }
            return (parts + [day.spokenDate]).joined(separator: ", ")
        }
    }
}

/// What a tapped day does. By reference, so that a month is not drawn again for having been handed a
/// new closure, and does not hold on to an old one either.
final class DatePickerAction {
    var select: (DatePickerDay) -> Void = { _ in }
}

/// Six weeks of days, whatever the month needs. `Month`.
struct DatePickerMonthView: View, Equatable {
    let model: DatePickerMonthModel
    let theme: DatePickerTheme
    let action: DatePickerAction
    /// Which day the keyboard is at. Nil for a range, whose months are in a plain list.
    var focus: FocusState<DatePickerDay?>.Binding?

    var body: some View {
        DatePickerGrid(rows: DatePickerMonthModel.rows) {
            ForEach(model.days) { day in
                DatePickerDayButton(day: day, theme: theme, action: action, focus: focus)
                    .layoutValue(key: DatePickerGrid.Cell.self, value: day.cell)
            }
        }
        .background {
            if let band = model.band {
                DatePickerBand(band: band, color: theme.palette.dayInRangeContainer)
            }
        }
        // Nothing in here moves by itself, and a day must not slide to its new place in the next month.
        .animation(nil, value: model.month)
    }

    /// The action is left out: a picker has one, and keeps it.
    nonisolated static func == (left: DatePickerMonthView, right: DatePickerMonthView) -> Bool {
        left.model == right.model && left.theme == right.theme
    }
}

/// `Day`.
private struct DatePickerDayButton: View {
    let day: DatePickerMonthModel.Day
    let theme: DatePickerTheme
    let action: DatePickerAction
    let focus: FocusState<DatePickerDay?>.Binding?

    var body: some View {
        let button = Button {
            action.select(day.day)
        } label: {
            Text(verbatim: day.number)
        }
        .buttonStyle(ExpressivePressStyle { label, isPressed in
            Face(label: label, isPressed: isPressed, day: day, palette: theme.palette)
        })
        .disabled(!day.isEnabled)
        .accessibilityLabel(Text(verbatim: theme.words.description(of: day)))
        .accessibilityAddTraits(day.isSelected ? .isSelected : [])

        if let focus {
            button.focused(focus, equals: day.day)
        } else {
            button
        }
    }

    private struct Face<Label: View>: View {
        @Environment(\.expressiveMotion) private var motion
        @Environment(\.expressiveColors) private var scheme
        @Environment(\.expressiveContentColor) private var surroundings
        @Environment(\.dynamicTypeSize) private var textSize
        @Environment(\.isEnabled) private var isEnabled

        let label: Label
        let isPressed: Bool
        let day: DatePickerMonthModel.Day
        let palette: DatePickerPalette

        var body: some View {
            let content = palette.content(of: day, isEnabled: isEnabled)
            let container = day.isSelected ? palette.container(of: day, isEnabled: isEnabled) : nil
            let shape = ExpressiveCornerShape(.full)
            label
                .expressiveTextStyle(\.bodyLarge)
                .lineLimit(1)
                // Large text in a narrow column.
                .minimumScaleFactor(textSize.isAccessibilitySize ? 0.4 : 1)
                .foregroundStyle(content)
                // `dayContentColor`: a day that comes into a range or leaves it changes at once, with
                // the band behind it.
                .animation(nil, value: day.isInRange)
                .animation(motion.defaultEffects, value: content)
                // From nothing, or a line of large text makes the circle higher than it is wide.
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                .background {
                    // It is there or it is not: Compose has nothing to animate from either.
                    if let container { shape.fill(container).transition(.identity) }
                }
                .expressiveStateLayer(
                    scheme.dayRipple(on: container, in: surroundings), underOutlineOf: shape,
                    isPressed: isPressed, isEnabled: isEnabled
                )
                .overlay {
                    if day.isToday && !day.isSelected {
                        // `DateTodayContainerOutlineWidth`.
                        shape.strokeBorder(palette.todayBorder, lineWidth: 1)
                    }
                }
                .expressiveFocusRing(in: shape)
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: DatePickerMetrics.circle, maxHeight: DatePickerMetrics.circle)
                .padding((DatePickerMetrics.cell - DatePickerMetrics.circle) / 2)
                // All of the cell can be tapped.
                .contentShape(Rectangle())
        }
    }
}

/// The initials over the columns. `WeekDays`.
struct DatePickerWeekdays: View, Equatable {
    let weekdays: [DatePickerLocale.Weekday]
    let color: Color

    var body: some View {
        DatePickerGrid(rows: 1) {
            ForEach(Array(weekdays.enumerated()), id: \.element.number) { column, weekday in
                Text(verbatim: weekday.initial)
                    .expressiveTextStyle(\.bodyLarge)
                    .foregroundStyle(color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .accessibilityLabel(Text(verbatim: weekday.name))
                    .layoutValue(key: DatePickerGrid.Cell.self, value: column)
            }
        }
    }
}
