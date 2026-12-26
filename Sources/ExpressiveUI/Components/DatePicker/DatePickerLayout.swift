// The band behind a range is ported from drawRangeBackground in Compose's DateRangePicker.kt.

import SwiftUI

/// The measurements of a date picker. `DatePickerModalTokens`, and the constants at the end of
/// `DatePicker.kt`.
enum DatePickerMetrics {
    /// `ContainerWidth`. A picker takes the width it is offered, and asks for this when it is offered
    /// none.
    static let width: CGFloat = 360
    /// `ContainerHeight`, of a dialog with its buttons.
    static let dialogHeight: CGFloat = 568
    /// `RecommendedSizeForAccessibility`: a day, and the row it is in.
    static let cell: CGFloat = 48
    /// `DateStateLayerWidth`, the circle in the middle of that.
    static let circle: CGFloat = 40
    /// `DatePickerHorizontalPadding`.
    static let padding: CGFloat = 12
    /// `MonthYearHeight`.
    static let navigationHeight: CGFloat = 56
    /// `HeaderContainerHeight`.
    static let headerHeight: CGFloat = 120
    /// `RangeSelectionHeaderContainerHeight`, less the 60 `DateRangePicker` takes from it for a sheet's
    /// own bar.
    static let rangeHeaderHeight: CGFloat = 68
    static var monthHeight: CGFloat { cell * CGFloat(DatePickerMonthModel.rows) }
    /// `SelectionYearContainerWidth`, `SelectionYearContainerHeight` and `YearsVerticalPadding`.
    static let year = CGSize(width: 72, height: 36)
    static let yearSpacing: CGFloat = 16
    static let yearColumns = 3
    /// The largest text in the calendar, 26 for a day. More would not go into the circles, which do not
    /// grow, and Android's largest is no larger.
    static let largestText = DynamicTypeSize.accessibility1
    /// How far up the calendar goes as it makes way for the field.
    static let modeOffset: CGFloat = 48
}

/// Where the seven columns are in a width. `Arrangement.SpaceEvenly`, with the space at the two sides
/// too.
struct DatePickerColumns: Equatable {
    let width: CGFloat
    /// 48, or a seventh of the width where that is less. Compose cuts the last column off instead.
    let cell: CGFloat
    let gap: CGFloat

    init(width: CGFloat) {
        let width = width.isFinite ? max(width, 0) : 0
        self.width = width
        cell = min(DatePickerMetrics.cell, width / 7)
        gap = max((width - 7 * cell) / 8, 0)
    }

    /// The leading edge of a column, from 0 to 6.
    func leading(of column: Int) -> CGFloat { gap + CGFloat(column) * (cell + gap) }

    /// The band behind a range, as one rectangle for each week it runs through. `drawRangeBackground`.
    ///
    /// It begins and ends in the middle of the two days that are chosen, whose circles make the round
    /// ends. In between it goes to the edges of the picker, so that it reads as going on.
    func band(_ band: DatePickerMonthModel.Band) -> [CGRect] {
        // Compose works the band out from the gap there would be without any at the sides.
        let stride = width / 7
        let inset = (stride - cell) / 2
        let first = band.cells.lowerBound, last = band.cells.upperBound
        let start = CGFloat(first % 7) * stride + inset + (band.isStart ? cell / 2 : 0)
        let end = CGFloat(last % 7) * stride + inset + (band.isEnd ? cell / 2 : cell)

        return (first / 7...last / 7).map { row in
            let leading = row == first / 7 ? start : 0
            let trailing = row == last / 7 ? end : width
            return CGRect(
                x: leading,
                y: CGFloat(row) * DatePickerMetrics.cell + (DatePickerMetrics.cell - DatePickerMetrics.circle) / 2,
                width: max(trailing - leading, 0),
                height: DatePickerMetrics.circle
            )
        }
    }
}

/// Seven columns and as many rows as it is told, each view in the cell it says it is in.
struct DatePickerGrid: Layout {
    let rows: Int

    struct Cell: LayoutValueKey {
        static let defaultValue = 0
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(
            width: proposal.replacingUnspecifiedDimensions(
                by: CGSize(width: DatePickerMetrics.width - 2 * DatePickerMetrics.padding, height: 0)
            ).width,
            height: CGFloat(rows) * rowHeight(of: subviews)
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let columns = DatePickerColumns(width: bounds.width)
        let height = bounds.height / CGFloat(rows)
        for subview in subviews {
            let cell = subview[Cell.self]
            subview.place(
                at: CGPoint(
                    x: bounds.minX + columns.leading(of: cell % 7) + columns.cell / 2,
                    y: bounds.minY + (CGFloat(cell / 7) + 0.5) * height
                ),
                anchor: .center,
                proposal: ProposedViewSize(width: columns.cell, height: height)
            )
        }
    }

    /// The initials of the weekdays may outgrow their row with the largest text. Days are in a circle
    /// that does not grow, and are the size they are.
    private func rowHeight(of subviews: Subviews) -> CGFloat {
        guard rows == 1 else { return DatePickerMetrics.cell }
        return subviews.reduce(DatePickerMetrics.cell) { max($0, $1.sizeThatFits(.unspecified).height) }
    }
}

/// The band behind a range.
struct DatePickerBand: View {
    let band: DatePickerMonthModel.Band
    let color: Color

    var body: some View {
        Rows(band: band) {
            ForEach(band.cells.lowerBound / 7...band.cells.upperBound / 7, id: \.self) { _ in color }
        }
        .accessibilityHidden(true)
    }

    /// Placed rather than drawn, so that a right-to-left layout turns it round.
    private struct Rows: Layout {
        let band: DatePickerMonthModel.Band

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            proposal.replacingUnspecifiedDimensions()
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            for (subview, row) in zip(subviews, DatePickerColumns(width: bounds.width).band(band)) {
                subview.place(
                    at: CGPoint(x: bounds.minX + row.minX, y: bounds.minY + row.minY),
                    proposal: ProposedViewSize(row.size)
                )
            }
        }
    }
}
