// The layout of the header is ported from Compose's DatePicker.kt and DateRangePicker.kt.

import SwiftUI

/// What the header's own words are made from, for a title or a headline in a slot. There is always one
/// inside a picker.
struct DatePickerSummary {
    enum Selection {
        case day(DatePickerDay?)
        case range(DatePickerRange)
    }

    let context: DatePickerContext
    let mode: ExpressiveDatePickerMode
    let selection: Selection
}

private struct DatePickerSummaryKey: EnvironmentKey {
    static let defaultValue: DatePickerSummary? = nil
}

extension EnvironmentValues {
    var datePickerSummary: DatePickerSummary? {
        get { self[DatePickerSummaryKey.self] }
        set { self[DatePickerSummaryKey.self] = newValue }
    }
}

/// The words over the headline: "Select date". What a picker has for a title unless it is given one,
/// here for a slot that wants something beside it. `DatePickerDefaults.DatePickerTitle` and
/// `DateRangePickerDefaults.DateRangePickerTitle`.
public struct ExpressiveDatePickerTitle: View {
    @Environment(\.datePickerSummary) private var summary

    public init() {}

    public var body: some View {
        if let summary {
            Text(verbatim: summary.context.words(title(in: summary)))
        }
    }

    private func title(in summary: DatePickerSummary) -> LocalizedStringResource {
        let strings = summary.context.strings
        let isInput = summary.mode == .input
        switch summary.selection {
        case .day: return isInput ? strings.inputTitle : strings.title
        case .range: return isInput ? strings.rangeInputTitle : strings.rangeTitle
        }
    }
}

/// The date that is chosen, or the two of a range. What a picker has for a headline unless it is given
/// one. `DatePickerDefaults.DatePickerHeadline` and `DateRangePickerDefaults.DateRangePickerHeadline`.
///
/// VoiceOver reads the date out in full, and says so when it changes.
public struct ExpressiveDatePickerHeadline: View {
    @Environment(\.datePickerSummary) private var summary

    public init() {}

    public var body: some View {
        if let summary {
            content(summary)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: Self.description(of: summary)))
                // `LiveRegionMode.Polite`.
                .onChange(of: Self.description(of: summary)) { ExpressiveAnnouncement.post($0, interrupts: false) }
        }
    }

    @ViewBuilder private func content(_ summary: DatePickerSummary) -> some View {
        let context = summary.context
        switch summary.selection {
        case let .day(day):
            let nothing = summary.mode == .input ? context.strings.inputHeadline : context.strings.headline
            Text(verbatim: day.map(context.locale.date) ?? context.words(nothing))
                .lineLimit(1)
                // Compose cuts off what does not fit.
                .minimumScaleFactor(0.5)
        case let .range(range):
            DateRangeHeadlineLayout {
                Text(verbatim: range.start.map(context.locale.date) ?? context.words(context.strings.startDate))
                Text(verbatim: "-")
                Text(verbatim: range.end.map(context.locale.date) ?? context.words(context.strings.endDate))
            }
        }
    }

    static func description(of summary: DatePickerSummary) -> String {
        let context = summary.context, strings = summary.context.strings
        func spoken(_ day: DatePickerDay?) -> String {
            day.map(context.locale.spokenDate) ?? context.words(strings.noDate)
        }
        switch summary.selection {
        case let .day(day):
            let sentence = summary.mode == .input ? strings.inputDescription : strings.selectionDescription
            return context.words(sentence(spoken(day)))
        case let .range(range):
            return "\(context.words(strings.startDate)): \(spoken(range.start)), "
                + "\(context.words(strings.endDate)): \(spoken(range.end))"
        }
    }
}

/// The two dates and what stands between them. Whoever comes first takes the room they need and the last
/// one what is left, on as many lines as that takes. Compose's `Row`; a stack would share the room out
/// and wrap all of them.
///
/// With large text there may be next to nothing left. Compose then writes the last date a letter or two
/// to the line, and here it goes under the others.
struct DateRangeHeadlineLayout: Layout {
    private static let spacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let frames = frames(of: subviews, width: proposal.width ?? .infinity)
        return CGSize(width: frames.map(\.maxX).max() ?? 0, height: frames.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, frames(of: subviews, width: bounds.width)) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    private func frames(of subviews: Subviews, width: CGFloat) -> [CGRect] {
        var x: CGFloat = 0
        var frames = subviews.map { subview -> CGRect in
            let size = subview.sizeThatFits(ProposedViewSize(width: max(width - x, 0), height: nil))
            defer { x += size.width + Self.spacing }
            return CGRect(origin: CGPoint(x: x, y: 0), size: size)
        }
        guard let last = subviews.last, let place = frames.last else { return [] }
        var row = frames.indices
        if frames.count > 1, width - place.minX < last.sizeThatFits(.unspecified).width / 2 {
            row = 0..<frames.count - 1
            let size = last.sizeThatFits(ProposedViewSize(width: width, height: nil))
            frames[row.upperBound] = CGRect(origin: CGPoint(x: 0, y: frames[row].map(\.height).max() ?? 0), size: size)
        }
        let height = frames[row].map(\.height).max() ?? 0
        for index in row { frames[index].origin.y = (height - frames[index].height) / 2 }
        return frames
    }
}

/// The title, the headline and the button that changes the mode, with a line under them.
/// `DateEntryContainer` and `DatePickerHeader`.
struct DatePickerHeader<Title: View, Headline: View>: View {
    let summary: DatePickerSummary
    /// Nil hides the button.
    let toggleMode: (() -> Void)?
    let title: Title
    let headline: Headline

    private var hasTitle: Bool { !expressiveIsEmpty(title) }
    private var hasHeadline: Bool { !expressiveIsEmpty(headline) }

    var body: some View {
        // The room a sheet's close button takes over a range is left free at the start.
        let isRange: Bool = { if case .range = summary.selection { return true } else { return false } }()
        let palette = summary.context.palette
        let leading: CGFloat = isRange ? 64 : 24

        if hasTitle || hasHeadline || toggleMode != nil {
            DatePickerHeaderLayout(
                minHeight: !hasTitle ? 0 : isRange ? DatePickerMetrics.rangeHeaderHeight : DatePickerMetrics.headerHeight
            ) {
                title
                    .expressiveSlotTextStyle(\.labelLarge)
                    .foregroundStyle(palette.title)
                    .padding(EdgeInsets(top: hasTitle && !isRange ? 16 : 0, leading: leading, bottom: 0, trailing: 12))
                    .frame(maxWidth: .infinity, alignment: .leading)

                // The line is part of the height the header has at least.
                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        headline
                            .expressiveSlotTextStyle(isRange ? \.titleLarge : \.headlineLarge)
                            .multilineTextAlignment(.leading)
                            .foregroundStyle(palette.headline)
                            .padding(EdgeInsets(top: 0, leading: leading, bottom: hasHeadline ? 12 : 0, trailing: 12))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if let toggleMode {
                            modeButton(toggleMode)
                                // `DatePickerModeTogglePadding`.
                                .padding([.trailing, .bottom], DatePickerMetrics.padding)
                        }
                    }
                    ExpressiveDivider(color: palette.divider)
                }
            }
            .environment(\.datePickerSummary, summary)
        }
    }

    /// `DisplayModeToggleButton`.
    private func modeButton(_ action: @escaping () -> Void) -> some View {
        let context = summary.context
        let isInput = summary.mode == .input
        return DatePickerIconButton(
            symbol: isInput ? "calendar" : "pencil",
            // A pencil is drawn smaller and thinner than `Edit`, and a calendar is not.
            size: isInput ? 24 : 28, weight: isInput ? .regular : .semibold,
            name: context.words(isInput ? context.strings.switchToCalendar : context.strings.switchToInput),
            color: context.palette.headline,
            action: action
        )
    }
}

/// The first view at the top and the second at the bottom, at least so far apart.
private struct DatePickerHeaderLayout: Layout {
    let minHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? DatePickerMetrics.width
        let heights = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
        return CGSize(width: width, height: max(heights.reduce(0, +), minHeight))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let proposal = ProposedViewSize(width: bounds.width, height: nil)
        subviews.first?.place(at: bounds.origin, proposal: proposal)
        guard subviews.count > 1 else { return }
        subviews[1].place(at: CGPoint(x: bounds.minX, y: bounds.maxY), anchor: .bottomLeading, proposal: proposal)
    }
}
