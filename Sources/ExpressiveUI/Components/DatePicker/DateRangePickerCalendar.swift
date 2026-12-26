import SwiftUI

/// The months of a range one under the other, scrolling freely. `VerticalMonthsList`.
struct DateRangePickerCalendar: View {
    let context: DatePickerContext
    @Binding var range: DatePickerRange
    @Binding var month: DatePickerMonth

    @State private var action = DatePickerAction()
    /// The month at the top of the list, which is not always the one it was last asked to show.
    @State private var top: DatePickerMonth?

    var body: some View {
        action.select = { range = range.tapping($0) }

        return VStack(spacing: 0) {
            DatePickerWeekdays(weekdays: context.locale.weekdays, color: context.palette.weekday).equatable()
            ScrollViewReader { list in
                ScrollView(.vertical, showsIndicators: false) {
                    months
                }
                .coordinateSpace(name: Self.space)
                .onAppear { list.scrollTo(month.index(in: context.yearRange), anchor: .top) }
                .onChange(of: month) { month in
                    // It got there by itself if the finger moved it.
                    guard month != top else { return }
                    list.scrollTo(month.index(in: context.yearRange), anchor: .top)
                }
            }
            // As much as there is, and a dialog's worth where nobody says how much that is.
            .frame(idealHeight: DatePickerMetrics.dialogHeight, maxHeight: .infinity)
        }
        .padding(.horizontal, DatePickerMetrics.padding)
        .dynamicTypeSize(...DatePickerMetrics.largestText)
    }

    private static let space = "DateRangePickerCalendar"

    private var months: some View {
        LazyVStack(spacing: 0) {
            ForEach(0..<DatePickerMonth.count(in: context.yearRange), id: \.self) { index in
                DateRangePickerMonth(
                    month: DatePickerMonth(index: index, in: context.yearRange),
                    context: context, range: range, action: action, show: { month = $0 }
                )
                .background { Place(isAtTop: { scrolled(to: index) }) }
            }
        }
    }

    private func scrolled(to index: Int) {
        let month = DatePickerMonth(index: index, in: context.yearRange)
        // Before the list has gone to where it is to begin, it is at the first month there is.
        guard top != month, top != nil || index > 0 || self.month == month else { return }
        top = month
        if self.month != month { self.month = month }
    }

    /// Says when a month comes to the top of the list. Each month says so for itself: how far down the
    /// whole list is cannot be told to a point in two hundred years of them.
    private struct Place: View {
        let isAtTop: () -> Void

        var body: some View {
            GeometryReader { month in
                let frame = month.frame(in: .named(DateRangePickerCalendar.space))
                // A point, so that a month that is exactly at the top is not taken for the one before.
                let isHere = frame.minY < 1 && frame.maxY >= 1
                Color.clear
                    .onAppear { if isHere { isAtTop() } }
                    .onChange(of: isHere) { if $0 { isAtTop() } }
            }
        }
    }
}

/// The name of a month and its days.
struct DateRangePickerMonth: View {
    let month: DatePickerMonth
    let context: DatePickerContext
    let range: DatePickerRange
    let action: DatePickerAction
    let show: (DatePickerMonth) -> Void

    var body: some View {
        let index = month.index(in: context.yearRange)
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: context.locale.title(of: month))
                .expressiveTextStyle(\.titleSmall)
                .foregroundStyle(context.palette.monthTitle)
                // `CalendarMonthSubheadPadding`.
                .padding(EdgeInsets(top: 20, leading: 24, bottom: 8, trailing: 0))
                .accessibilityAddTraits(.isHeader)
                .accessibilityActions {
                    if index > 0 {
                        Button(context.words(context.strings.scrollToPreviousMonth)) {
                            show(DatePickerMonth(index: index - 1, in: context.yearRange))
                        }
                    }
                    if index < DatePickerMonth.count(in: context.yearRange) - 1 {
                        Button(context.words(context.strings.scrollToNextMonth)) {
                            show(DatePickerMonth(index: index + 1, in: context.yearRange))
                        }
                    }
                }
            DatePickerMonthView(
                model: DatePickerMonthModel(
                    month, range: range, today: context.today,
                    selectableDates: context.selectableDates, timeZone: context.timeZone, locale: context.locale
                ),
                theme: context.theme, action: action
            )
            .equatable()
        }
    }
}
