import SwiftUI

/// Every year there is, three to a row, over the days. `YearPicker`.
struct DatePickerYears: View {
    let context: DatePickerContext
    /// The year of the month on show.
    let shown: Int
    let choose: (Int) -> Void

    @FocusState private var focusedYear: Int?

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { list in
                ScrollView(.vertical, showsIndicators: false) {
                    DatePickerYearGrid(context: context, shown: shown, focus: $focusedYear, choose: choose)
                }
                .onAppear {
                    // One row of earlier years over the one that is chosen.
                    list.scrollTo(DatePickerYearGrid.firstYear(showing: shown, in: context.yearRange), anchor: .top)
                    // So that the arrow keys begin where the reader is.
                    focusedYear = shown
                }
            }
            .padding(.horizontal, DatePickerMetrics.padding)
            ExpressiveDivider(color: context.palette.divider)
        }
        .frame(height: DatePickerMetrics.monthHeight + DatePickerMetrics.cell)
        .background(context.palette.container)
        .accessibilityElement(children: .contain)
    }
}

/// The years without what scrolls them.
struct DatePickerYearGrid: View {
    let context: DatePickerContext
    let shown: Int
    var focus: FocusState<Int?>.Binding?
    let choose: (Int) -> Void

    /// Compose starts the list three years before, which is one row, and a grid can only start with a row.
    static func firstYear(showing year: Int, in years: ClosedRange<Int>) -> Int {
        let index = max(year - years.lowerBound - 3, 0)
        return years.lowerBound + index / DatePickerMetrics.yearColumns * DatePickerMetrics.yearColumns
    }

    var body: some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: DatePickerMetrics.yearColumns),
            spacing: DatePickerMetrics.yearSpacing
        ) {
            ForEach(context.yearRange, id: \.self) { year in
                let button = DatePickerYearButton(
                    year: year,
                    number: context.locale.year(year),
                    isSelected: year == shown,
                    isCurrent: year == context.today.year,
                    context: context,
                    choose: choose
                )
                .disabled(!context.selectableDates.allows(year))

                if let focus {
                    button.focused(focus, equals: year)
                } else {
                    button
                }
            }
        }
    }
}

/// `Year`.
private struct DatePickerYearButton: View {
    let year: Int
    let number: String
    let isSelected: Bool
    let isCurrent: Bool
    let context: DatePickerContext
    let choose: (Int) -> Void

    var body: some View {
        Button { choose(year) } label: { Text(verbatim: number) }
            .buttonStyle(ExpressivePressStyle { label, isPressed in
                Face(
                    label: label, isPressed: isPressed, isSelected: isSelected, isCurrent: isCurrent,
                    palette: context.palette
                )
            })
            .accessibilityLabel(Text(verbatim: context.words(context.strings.goToYear(number))))
            .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private struct Face<Label: View>: View {
        @Environment(\.expressiveMotion) private var motion
        @Environment(\.expressiveColors) private var scheme
        @Environment(\.expressiveContentColor) private var surroundings
        @Environment(\.isEnabled) private var isEnabled

        let label: Label
        let isPressed: Bool
        let isSelected: Bool
        let isCurrent: Bool
        let palette: DatePickerPalette

        var body: some View {
            let content = palette.yearContent(isSelected: isSelected, isCurrent: isCurrent, isEnabled: isEnabled)
            let container = palette.yearContainer(isSelected: isSelected, isEnabled: isEnabled)
            let shape = ExpressiveCornerShape(.full)
            label
                .expressiveTextStyle(\.bodyLarge)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(content)
                .frame(width: DatePickerMetrics.year.width, height: DatePickerMetrics.year.height)
                .background(container, in: shape)
                .animation(motion.defaultEffects, value: isSelected)
                .expressiveStateLayer(
                    scheme.dayRipple(on: isSelected ? container : nil, in: surroundings), underOutlineOf: shape,
                    isPressed: isPressed, isEnabled: isEnabled
                )
                .overlay {
                    if isCurrent && !isSelected {
                        shape.strokeBorder(palette.todayBorder, lineWidth: 1)
                    }
                }
                .expressiveFocusRing(in: shape)
                // 48 to a finger, though the rows are 52 apart whatever that comes to.
                .contentShape(Rectangle().inset(by: (DatePickerMetrics.year.height - DatePickerMetrics.cell) / 2))
        }
    }
}
