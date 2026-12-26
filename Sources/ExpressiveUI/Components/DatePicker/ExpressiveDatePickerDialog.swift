import SwiftUI

public extension View {
    /// Asks for a date over the screen: a date picker in a dialog, with a button to take the date and
    /// one to leave it.
    ///
    /// ```swift
    /// .expressiveDatePickerDialog(isPresented: $isChoosing, selection: $date)
    /// ```
    ///
    /// The date changes only when it is confirmed, which cannot be done without one. For other buttons
    /// or a picker of a range, use the modifier with a `content` and `actions`.
    ///
    /// - Parameters:
    ///   - selection: What the picker opens with, and where the chosen date goes: the first moment of
    ///     that day in `timeZone`.
    ///   - displayMode: What the picker begins as, a calendar or a field.
    ///   - yearRange: The Gregorian years there are to choose from.
    ///   - selectableDates: See ``ExpressiveSelectableDates``.
    ///   - timeZone: Whose days these are.
    ///   - showsModeToggle: The button that changes between the calendar and the field.
    ///   - dismissal: What sends the dialog away without a button.
    func expressiveDatePickerDialog(
        isPresented: Binding<Bool>,
        selection: Binding<Date?>,
        displayMode: ExpressiveDatePickerMode = .calendar,
        yearRange: ClosedRange<Int> = ExpressiveDatePickerState.defaultYearRange,
        selectableDates: ExpressiveSelectableDates = .all,
        timeZone: TimeZone = .current,
        showsModeToggle: Bool = true,
        formatter: ExpressiveDatePickerFormatter = ExpressiveDatePickerFormatter(),
        colors: ExpressiveDatePickerColors = ExpressiveDatePickerColors(),
        strings: ExpressiveDatePickerStrings = ExpressiveDatePickerStrings(),
        shape: ExpressiveCornerShape? = nil,
        dismissal: ExpressiveDialogDismissal = .all,
        confirmTitle: LocalizedStringKey = "OK",
        cancelTitle: LocalizedStringKey = "Cancel",
        paneTitle: LocalizedStringKey = "Date picker"
    ) -> some View {
        expressiveDialogWindow(
            isPresented: isPresented, width: DatePickerDialogContent<EmptyView, EmptyView>.width,
            maxHeight: DatePickerMetrics.dialogHeight, dismissal: dismissal, paneTitle: paneTitle
        ) {
            DatePickerDialogDraft(
                selection: selection, displayMode: displayMode, yearRange: yearRange, selectableDates: selectableDates,
                timeZone: timeZone, showsModeToggle: showsModeToggle, formatter: formatter, colors: colors,
                strings: strings, shape: shape, confirmTitle: confirmTitle, cancelTitle: cancelTitle,
                close: { isPresented.wrappedValue = false }
            )
        }
    }

    /// Puts a date picker over the screen, or a date range picker, with buttons under it. Compose's
    /// `DatePickerDialog`.
    ///
    /// ```swift
    /// @StateObject private var state = ExpressiveDateRangePickerState()
    ///
    /// .expressiveDatePickerDialog(isPresented: $isChoosing) {
    ///     ExpressiveDateRangePicker(state: state)
    /// } actions: {
    ///     Button("OK") { book(from: state.start, to: state.end) }
    ///         .disabled(state.end == nil)
    ///     Button("Cancel") {}
    /// }
    /// ```
    ///
    /// It is 360 wide and at most 568 high. The confirming button comes first, and each closes the
    /// dialog after it has done what it does.
    ///
    /// - Parameters:
    ///   - color: What is behind the buttons. Give it the picker's own `container` if that has one.
    ///   - onDismissRequest: A tap outside or an Escape, in place of closing the dialog.
    func expressiveDatePickerDialog<Content: View, Actions: View>(
        isPresented: Binding<Bool>,
        color: Color? = nil,
        shape: ExpressiveCornerShape? = nil,
        dismissal: ExpressiveDialogDismissal = .all,
        paneTitle: LocalizedStringKey = "Date picker",
        onDismissRequest: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder actions: () -> Actions
    ) -> some View {
        let dialog = DatePickerDialogContent(
            color: color, shape: shape, content: content(), actions: actions(),
            close: { isPresented.wrappedValue = false }
        )
        return expressiveDialogWindow(
            isPresented: isPresented, width: DatePickerDialogContent<EmptyView, EmptyView>.width,
            maxHeight: DatePickerMetrics.dialogHeight, dismissal: dismissal, paneTitle: paneTitle,
            onDismissRequest: onDismissRequest
        ) {
            dialog
        }
    }
}

/// The date being thought about, which is only the app's once it has been confirmed.
private struct DatePickerDialogDraft: View {
    let selection: Binding<Date?>
    let showsModeToggle: Bool
    let formatter: ExpressiveDatePickerFormatter
    let colors: ExpressiveDatePickerColors
    let strings: ExpressiveDatePickerStrings
    let shape: ExpressiveCornerShape?
    let confirmTitle: LocalizedStringKey
    let cancelTitle: LocalizedStringKey
    let close: () -> Void

    @StateObject private var state: ExpressiveDatePickerState

    init(
        selection: Binding<Date?>, displayMode: ExpressiveDatePickerMode, yearRange: ClosedRange<Int>,
        selectableDates: ExpressiveSelectableDates, timeZone: TimeZone, showsModeToggle: Bool,
        formatter: ExpressiveDatePickerFormatter, colors: ExpressiveDatePickerColors,
        strings: ExpressiveDatePickerStrings, shape: ExpressiveCornerShape?,
        confirmTitle: LocalizedStringKey, cancelTitle: LocalizedStringKey, close: @escaping () -> Void
    ) {
        self.selection = selection
        self.showsModeToggle = showsModeToggle
        self.formatter = formatter
        self.colors = colors
        self.strings = strings
        self.shape = shape
        self.confirmTitle = confirmTitle
        self.cancelTitle = cancelTitle
        self.close = close
        _state = StateObject(
            wrappedValue: ExpressiveDatePickerState(
                selection: selection.wrappedValue, yearRange: yearRange, displayMode: displayMode,
                selectableDates: selectableDates, timeZone: timeZone
            )
        )
    }

    var body: some View {
        DatePickerDialogContent(
            color: colors.container, shape: shape,
            content: ExpressiveDatePicker(
                state: state, showsModeToggle: showsModeToggle, formatter: formatter, colors: colors, strings: strings
            ),
            actions: Group {
                Button(confirmTitle) { selection.wrappedValue = state.selection }
                    .disabled(state.selection == nil)
                Button(cancelTitle) {}
            },
            close: close
        )
    }
}

/// The picker over the buttons, without the window.
struct DatePickerDialogContent<Content: View, Actions: View>: View {
    @Environment(\.expressiveColors) private var themeColors

    var color: Color?
    var shape: ExpressiveCornerShape?
    /// False only for a still: `ImageRenderer` cannot draw a scroll view.
    var scrolls = true
    let content: Content
    let actions: Actions
    var close: () -> Void = {}

    /// `requiredWidth(ContainerWidth)`, though never wider than the screen.
    static var width: ExpressiveDialogWidth {
        ExpressiveDialogWidth(min: DatePickerMetrics.width, max: DatePickerMetrics.width, followsPlatform: false)
    }

    var body: some View {
        ExpressiveDialogContainer(color: color, shape: shape) {
            DatePickerDialogLayout {
                content.environment(\.datePickerScrollsIfNeeded, scrolls)
                ExpressiveDialogButtons { ExpressiveDismissingButtons(dismiss: close) { actions } }
                    // `DialogTokens.ActionLabelTextColor`.
                    .expressiveContentColor(themeColors.primary)
                    // Larger ones take the last week of a month, like a larger header.
                    .dynamicTypeSize(...DatePickerMetrics.largestText)
            }
        }
    }
}

/// The picker with what the buttons leave it, and the buttons at the end of the bottom.
private struct DatePickerDialogLayout: Layout {
    /// `DialogButtonsPadding`.
    private static let padding = (trailing: CGFloat(6), bottom: CGFloat(8))

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.count == 2 else { return .zero }
        let width = proposal.width ?? DatePickerMetrics.width
        let height = subviews[0].sizeThatFits(ProposedViewSize(width: width, height: nil)).height
            + buttons(subviews[1], width: width).height + Self.padding.bottom
        return CGSize(width: width, height: min(height, proposal.height ?? .infinity))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else { return }
        let buttons = buttons(subviews[1], width: bounds.width)
        let left = max(bounds.height - buttons.height - Self.padding.bottom, 0)
        subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: left))
        subviews[1].place(
            at: CGPoint(x: bounds.maxX - Self.padding.trailing, y: bounds.maxY - Self.padding.bottom),
            anchor: .bottomTrailing, proposal: ProposedViewSize(buttons)
        )
    }

    private func buttons(_ subview: LayoutSubview, width: CGFloat) -> CGSize {
        subview.sizeThatFits(ProposedViewSize(width: max(width - Self.padding.trailing, 0), height: nil))
    }
}

private struct DatePickerScrollsIfNeededKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Whether a picker of one date is to scroll where there is not the height for it: in a dialog on a
    /// phone on its side. Compose leaves it to the app to put a `verticalScroll` round it.
    var datePickerScrollsIfNeeded: Bool {
        get { self[DatePickerScrollsIfNeededKey.self] }
        set { self[DatePickerScrollsIfNeededKey.self] = newValue }
    }
}
