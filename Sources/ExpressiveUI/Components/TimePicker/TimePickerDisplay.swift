import SwiftUI

// Ported from Compose Material3's `TimePicker.kt`: `ClockDisplayNumbers`, `TimeSelector`,
// `DisplaySeparator`, `HorizontalPeriodToggle`, `VerticalPeriodToggle` and `SideControlColumn`.

/// The hour, a colon and the minute, each drawn by whoever has them. It reads from left to right in every
/// language, so it does not turn round with the layout.
struct TimePickerNumbers<Hour: View, Minute: View, Over: View>: View {
    let metrics: TimePickerMetrics
    let separator: Color
    @ViewBuilder let hour: Hour
    @ViewBuilder let minute: Minute
    /// Drawn over the two of them, from the corner of the hour.
    @ViewBuilder let over: Over

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            hour
            Text(verbatim: ":")
                .timePickerDigits(metrics.textStyle)
                .foregroundStyle(separator)
                .offset(y: -4)
                .frame(width: metrics.separatorWidth, height: metrics.box.height)
                .accessibilityHidden(true)
            minute
        }
        .overlay(alignment: .topLeading) { over }
        .environment(\.layoutDirection, .leftToRight)
        // Read first: AM and PM can be tapped higher up than the hour, and would come before it for that.
        .accessibilityElement(children: .contain)
        .accessibilitySortPriority(1)
    }
}

extension TimePickerNumbers where Over == EmptyView {
    init(
        metrics: TimePickerMetrics, separator: Color, @ViewBuilder hour: () -> Hour, @ViewBuilder minute: () -> Minute
    ) {
        self.init(metrics: metrics, separator: separator, hour: hour, minute: minute, over: { EmptyView() })
    }
}

extension View {
    /// Digits as large as these fill their box as they are. They grow with the reader's text size for as
    /// long as there is room, and no further.
    func timePickerDigits(_ style: KeyPath<ExpressiveTypography, ExpressiveTextStyle>) -> some View {
        expressiveTextStyle(style).lineLimit(1).minimumScaleFactor(0.3)
    }
}

/// Half of the time in a box, and the button to choose it with. `TimeSelector`.
struct TimePickerBox: View {
    @Environment(\.expressiveColors) private var scheme
    @Environment(\.isEnabled) private var isEnabled

    let field: ExpressiveTimePickerSelection
    let value: Int
    let isSelected: Bool
    var isValid = true
    let is24Hour: Bool
    let metrics: TimePickerMetrics
    let palette: TimePickerPalette
    let shape: ExpressiveCornerShape
    let strings: ExpressiveTimePickerStrings
    let action: () -> Void

    var body: some View {
        let box = palette.box(isSelected: isSelected, isValid: isValid, in: scheme)
        Button(changingLabel: action) {
            Text(value, format: .number.precision(.integerLength(2...)).grouping(.never))
                .timePickerDigits(metrics.textStyle)
        }
        .buttonStyle(ExpressivePressStyle { label, isPressed in
            label
                .foregroundStyle(box.content)
                .frame(width: metrics.box.width, height: metrics.box.height)
                .background(box.container, in: shape)
                .overlay {
                    if let border = box.border {
                        shape.strokeBorder(border, lineWidth: 2)
                    }
                }
                .contentShape(shape)
                // `LocalContentColor` in a surface goes by its container, whatever the digits are drawn in.
                .expressiveStateLayer(
                    scheme.contentColor(for: box.container) ?? box.content, in: shape, isPressed: isPressed,
                    isEnabled: isEnabled
                )
        })
        .accessibilityLabel(Text(field == .hour ? strings.selectHour : strings.selectMinute))
        .accessibilityValue(Text(strings.value(value, of: field, is24Hour: is24Hour)))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// AM and PM. `PeriodToggleImpl`.
struct TimePickerPeriodToggle: View {
    @ObservedObject var state: ExpressiveTimePickerState
    let axis: Axis
    let size: CGSize
    let gap: CGFloat
    let palette: TimePickerPalette
    let strings: ExpressiveTimePickerStrings
    var focus: FocusState<TimePickerFocus?>.Binding?

    var body: some View {
        let item = axis == .vertical
            ? CGSize(width: size.width, height: (size.height - gap) / 2)
            : CGSize(width: (size.width - gap) / 2, height: size.height)
        // The two of them may be under 48pt with less than that between them, so what they are short of is
        // added on the outside, where there is nothing else to tap.
        let missing = max(48 - item.height, 0)
        let top = axis == .vertical ? EdgeInsets(top: missing, leading: 0, bottom: 0, trailing: 0) : nil
        let bottom = axis == .vertical ? EdgeInsets(top: 0, leading: 0, bottom: missing, trailing: 0) : nil
        let around = EdgeInsets(top: missing / 2, leading: 0, bottom: missing / 2, trailing: 0)

        let layout = axis == .vertical ? AnyLayout(VStackLayout(spacing: gap)) : AnyLayout(HStackLayout(spacing: gap))
        layout {
            TimePickerPeriodButton(
                state: state, isPM: false, size: item, reach: top ?? around, palette: palette, strings: strings
            )
            .modifier(TimePickerFocused(focus: focus, field: .period))
            TimePickerPeriodButton(
                state: state, isPM: true, size: item, reach: bottom ?? around, palette: palette, strings: strings
            )
        }
        .frame(width: size.width, height: size.height)
        // Side by side they are under the time, which does not turn round either.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .contain)
        // Before a dial that is beside it.
        .accessibilitySortPriority(0.5)
        .accessibilityLabel(Text(strings.selectPeriod))
    }
}

/// `focused(_:equals:)` where there is a focus to keep.
struct TimePickerFocused: ViewModifier {
    let focus: FocusState<TimePickerFocus?>.Binding?
    let field: TimePickerFocus

    func body(content: Content) -> some View {
        if let focus {
            content.focused(focus, equals: field)
        } else {
            content
        }
    }
}

/// One of the two: a toggle button that squares up when it is the one. `ToggleItem`, and `SideControlItem`
/// where it makes its own width.
private struct TimePickerPeriodButton: View {
    @Environment(\.expressiveColors) private var scheme
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.locale) private var locale

    @ObservedObject var state: ExpressiveTimePickerState
    let isPM: Bool
    /// Nil for a button that is 40 high and as wide as its text, or 40 if that is less.
    let size: CGSize?
    /// How far it can be tapped outside itself.
    var reach = EdgeInsets()
    let palette: TimePickerPalette
    let strings: ExpressiveTimePickerStrings

    private var isOn: Bool { state.isPM == isPM }

    var body: some View {
        Button(changingLabel: { state.setPM(isPM) }) {
            name
                .expressiveTextStyle(\.titleMedium)
                .fontWeight(isOn ? .bold : nil)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .buttonStyle(ExpressivePressStyle { label, isPressed in
            sized(label)
                .modifier(
                    ExpressiveButtonContainer(
                        shape: isOn || isPressed ? ExpressiveCornerShape(12) : ExpressiveCornerShape(.full),
                        palette: ExpressiveToggleButtonStyle.Variant.filled.palette(
                            in: scheme, isEnabled: isEnabled, isOn: isOn, overriding: palette.period
                        ),
                        borderWidth: 0,
                        elevation: ExpressiveToggleButtonStyle.Variant.filled.elevation,
                        isPressed: isPressed,
                        isOn: isOn,
                        morph: \.fastSpatial
                    )
                )
                .expressiveMinimumInteractiveSize(0)
                .padding(reach)
                .contentShape(Rectangle())
                .padding(EdgeInsets(
                    top: -reach.top, leading: -reach.leading, bottom: -reach.bottom, trailing: -reach.trailing
                ))
        })
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    @ViewBuilder
    private func sized(_ label: some View) -> some View {
        if let size {
            label.frame(width: size.width, height: size.height)
        } else {
            label
                .fixedSize()
                .padding(.horizontal, 4)
                .frame(minWidth: TimePickerMetrics.sideItemHeight)
                .frame(height: TimePickerMetrics.sideItemHeight)
        }
    }

    private var name: Text {
        if let own = isPM ? strings.pm : strings.am { return Text(own) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        return Text(verbatim: isPM ? calendar.pmSymbol : calendar.amSymbol)
    }
}

/// AM and PM over a button of the caller's, in a column beside fields or wheels that stand on their own:
/// `SideControlColumn`. Each of the three has 48pt to be tapped in.
struct TimePickerSideColumn<Accessory: View>: View {
    @ObservedObject var state: ExpressiveTimePickerState
    let palette: TimePickerPalette
    let strings: ExpressiveTimePickerStrings
    @ViewBuilder let accessory: Accessory

    var body: some View {
        ZStack(alignment: .top) {
            if !state.is24Hour {
                VStack(spacing: 8) {
                    TimePickerPeriodButton(
                        state: state, isPM: false, size: nil,
                        reach: EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4), palette: palette, strings: strings
                    )
                    TimePickerPeriodButton(
                        state: state, isPM: true, size: nil,
                        reach: EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4), palette: palette, strings: strings
                    )
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text(strings.selectPeriod))
            }
            accessory
                // The icon ends where the fields do: under PM, or at the foot of them.
                .frame(minWidth: 48, minHeight: 48)
                .offset(y: state.is24Hour ? 84 : 92)
        }
        .frame(minWidth: 48)
        .fixedSize()
        .frame(height: TimePickerMetrics.sideColumnHeight, alignment: .top)
    }
}
