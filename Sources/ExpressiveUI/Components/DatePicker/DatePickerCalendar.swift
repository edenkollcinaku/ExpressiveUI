// The order of things, the years that open over the days and what the arrow keys do are ported from
// Compose's DatePicker.kt.

import SwiftUI

/// What a picker was made with and what it is showing, handed down to its parts.
struct DatePickerContext {
    let locale: DatePickerLocale
    let strings: ExpressiveDatePickerStrings
    let theme: DatePickerTheme
    let yearRange: ClosedRange<Int>
    let selectableDates: ExpressiveSelectableDates
    let timeZone: TimeZone
    let today: DatePickerDay

    var palette: DatePickerPalette { theme.palette }

    func words(_ resource: LocalizedStringResource) -> String { resource.string(in: locale.locale) }
}

/// The month, the arrows, and the days under them, with the years over those when they are asked for.
/// `DatePickerContent`.
struct DatePickerCalendar: View {
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection

    let context: DatePickerContext
    @Binding var day: DatePickerDay?
    @Binding var month: DatePickerMonth

    @StateObject private var pager: DatePickerPager
    @State private var action = DatePickerAction()
    @State private var showsYears = false
    @FocusState private var focusedDay: DatePickerDay?

    init(context: DatePickerContext, day: Binding<DatePickerDay?>, month: Binding<DatePickerMonth>) {
        self.context = context
        _day = day
        _month = month
        let years = context.yearRange
        let first = month.wrappedValue
        _pager = StateObject(
            wrappedValue: DatePickerPager(index: first.index(in: years), count: DatePickerMonth.count(in: years))
        )
    }

    var body: some View {
        let years = context.yearRange
        let selection = day
        let months = DatePickerMonths { index in
            DatePickerMonthModel(
                DatePickerMonth(index: index, in: years), selection: selection, today: context.today,
                selectableDates: context.selectableDates, timeZone: context.timeZone, locale: context.locale
            )
        }
        action.select = { day = $0 }

        return VStack(spacing: 0) {
            DatePickerNavigation(
                title: context.locale.title(of: month), context: context, showsYears: $showsYears, pager: pager
            )

            VStack(spacing: 0) {
                DatePickerWeekdays(weekdays: context.locale.weekdays, color: context.palette.weekday).equatable()
                DatePickerMonthPages(
                    pager: pager, count: DatePickerMonth.count(in: years), months: months,
                    theme: context.theme, action: action, focus: $focusedDay
                )
                .modifier(DatePickerDayKeys(move: moveFocus))
            }
            .padding(.horizontal, DatePickerMetrics.padding)
            // What the years lie over is not there to be touched, turned or read.
            .allowsHitTesting(!showsYears)
            .scrollDisabled(showsYears)
            .expressiveAccessibilityHidden(showsYears)
            .overlay(alignment: .top) {
                if showsYears {
                    DatePickerYears(context: context, shown: month.year, choose: showYear)
                        .transition(yearsTransition)
                }
            }
            .clipped()
        }
        .dynamicTypeSize(...DatePickerMetrics.largestText)
        .onAppear {
            pager.onTurn = { month = DatePickerMonth(index: $0, in: years) }
            pager.show(month.index(in: years))
        }
        .onChange(of: month) { month in
            // A month set from outside is shown at once. One the finger turned to is there already.
            if !pager.isMoving { pager.show(month.index(in: years)) }
        }
        .onChange(of: showsYears) { isShown in
            if isShown { ExpressiveAnnouncement.post(context.words(context.strings.yearsShown), interrupts: false) }
        }
        .onChange(of: month) { month in
            // `liveRegion`, on the button that has the month on it.
            ExpressiveAnnouncement.post(context.locale.title(of: month), interrupts: false)
        }
    }

    /// `expandVertically` and `shrinkVertically`, which hold on to the bottom of what they uncover: the
    /// years come down from under the row of buttons.
    private var yearsTransition: AnyTransition {
        let slide = reduceMotion ? AnyTransition.identity : .move(edge: .top)
        return .asymmetric(
            insertion: slide.combined(with: .modifier(active: Opacity(0.6), identity: Opacity(1)))
                .animation(motion.defaultEffects),
            removal: slide.animation(motion.defaultEffects)
                .combined(with: .opacity.animation(motion.fastEffects))
        )
    }

    private struct Opacity: ViewModifier {
        let opacity: Double
        init(_ opacity: Double) { self.opacity = opacity }
        func body(content: Content) -> some View { content.opacity(opacity) }
    }

    /// The same month of another year.
    private func showYear(_ year: Int) {
        withAnimation(motion.defaultEffects) { showsYears = false }
        let target = DatePickerMonth(year: year, month: month.month)
        pager.show(target.index(in: context.yearRange))
    }

    // MARK: Keys

    private func moveFocus(_ direction: DatePickerDayKeys.Direction) -> Bool {
        guard let from = focusedDay else { return false }
        // Compose does nothing while a month is on its way in, and neither does this: the day the key
        // would go to is still moving.
        guard !pager.isMoving else { return true }
        switch direction.destination(
            from: from, isRightToLeft: layoutDirection == .rightToLeft, years: context.yearRange, isSelectable: isSelectable
        ) {
        case .nowhere: return true
        case .elsewhere: return false
        case let .day(day):
            let months = day.month.index(in: context.yearRange) - from.month.index(in: context.yearRange)
            if months != 0 { pager.turn(by: months) }
            focusedDay = day
            return true
        }
    }

    private func isSelectable(_ day: DatePickerDay) -> Bool {
        context.selectableDates.allows(day.year) && context.selectableDates.allows(day, in: context.timeZone)
    }
}

/// The arrow keys, on whatever has the focus in here.
struct DatePickerDayKeys: ViewModifier {
    enum Direction {
        case left, right, up, down

        enum Destination: Equatable {
            case day(DatePickerDay)
            /// Out of the days, which the platform finds its own way with.
            case elsewhere
            case nowhere
        }

        /// `dayOnKeyEvent`: left and right go from day to day, and on into the next month. Up and down go
        /// by a week, within the month. Days that cannot be chosen are passed over.
        func destination(
            from day: DatePickerDay, isRightToLeft: Bool, years: ClosedRange<Int>, isSelectable: (DatePickerDay) -> Bool
        ) -> Destination {
            let step: Int
            switch self {
            case .left: step = isRightToLeft ? 1 : -1
            case .right: step = isRightToLeft ? -1 : 1
            case .up: step = -7
            case .down: step = 7
            }
            var target = day + step
            while years.contains(target.year), !isSelectable(target) {
                // A year nobody may choose from is a long way to go through day by day.
                if abs(target.number - day.number) > 366 { return .nowhere }
                target = target + step
            }
            if abs(step) > 1, target.month != day.month { return .elsewhere }
            return years.contains(target.year) ? .day(target) : .nowhere
        }
    }

    /// Whether there was anywhere to go.
    let move: (Direction) -> Bool

    func body(content: Content) -> some View {
        if #available(iOS 17.0, macOS 14.0, *) {
            content.onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow], phases: [.down, .repeat]) { press in
                let direction: Direction
                switch press.key {
                case .leftArrow: direction = .left
                case .rightArrow: direction = .right
                case .upArrow: direction = .up
                default: direction = .down
                }
                return move(direction) ? .handled : .ignored
            }
        } else {
            content
        }
    }
}

// MARK: - The row of buttons

/// The month, which opens the years, and the arrows. `MonthsNavigation`.
private struct DatePickerNavigation: View {
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.expressiveContentColor) private var contentColor

    let title: String
    let context: DatePickerContext
    @Binding var showsYears: Bool
    @ObservedObject var pager: DatePickerPager

    var body: some View {
        HStack(spacing: 0) {
            Button(changingLabel: toggleYears) {
                HStack(spacing: 8) {
                    Text(verbatim: title)
                        .foregroundStyle(context.palette.navigation)
                    DatePickerDropDownArrow()
                        .fill(contentColor)
                        .frame(width: 24, height: 24)
                        .rotationEffect(showsYears ? .degrees(180) : .zero)
                        // It is up or down, and does not turn.
                        .animation(nil, value: showsYears)
                }
            }
            .buttonStyle(ExpressiveSlotButtonStyle())
            .lineLimit(1)
            .accessibilityLabel(Text(verbatim: title))
            .accessibilityHint(
                Text(verbatim: context.words(showsYears ? context.strings.hideYears : context.strings.showYears))
            )

            Spacer(minLength: 0)

            // Hidden rather than taken away, so that the row stays as it is.
            if !showsYears {
                HStack(spacing: 0) {
                    arrow("chevron.backward", context.strings.previousMonth, isEnabled: pager.canGoBack, months: -1)
                    arrow("chevron.forward", context.strings.nextMonth, isEnabled: pager.canGoForward, months: 1)
                }
                .transition(.identity)
            }
        }
        .padding(.horizontal, DatePickerMetrics.padding)
        .frame(minHeight: DatePickerMetrics.navigationHeight)
    }

    private func toggleYears() {
        withAnimation(motion.defaultEffects) { showsYears.toggle() }
    }

    private func arrow(
        _ symbol: String, _ name: LocalizedStringResource, isEnabled: Bool, months: Int
    ) -> some View {
        DatePickerIconButton(
            // A chevron fills its box, and `KeyboardArrowLeft` only half of it.
            symbol: symbol, size: 18, weight: .semibold,
            name: context.words(name), color: context.palette.navigation
        ) {
            pager.turn(by: months)
        }
        .disabled(!isEnabled)
    }
}

/// A standard icon button that says in a tooltip what it is for. `IconButtonWithTooltip`.
struct DatePickerIconButton: View {
    let symbol: String
    var size: CGFloat = 24
    var weight = Font.Weight.regular
    let name: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(changingLabel: action) {
            Image(systemName: symbol)
                .expressiveIconSize(size, weight: weight)
                .accessibilityLabel(Text(verbatim: name))
        }
        .buttonStyle(
            .expressiveIcon(
                .standard,
                // Compose's plain `IconButton`, the one without `IconButtonShapes`: round when held too.
                shape: .custom(ExpressiveCornerShape(.full), pressed: ExpressiveCornerShape(.full)),
                colors: ExpressiveButtonColors(
                    content: color, disabledContent: color.opacity(ExpressiveStateOpacity.disabledContent)
                )
            )
        )
        .expressiveTooltip(Text(verbatim: name))
    }
}

/// `Icons.Filled.ArrowDropDown`, a triangle in the middle of 24.
struct DatePickerDropDownArrow: Shape {
    func path(in rect: CGRect) -> Path {
        let unit = min(rect.width, rect.height) / 24
        var path = Path()
        path.move(to: CGPoint(x: rect.midX - 5 * unit, y: rect.midY - 2 * unit))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.midY + 3 * unit))
        path.addLine(to: CGPoint(x: rect.midX + 5 * unit, y: rect.midY - 2 * unit))
        path.closeSubpath()
        return path
    }
}
