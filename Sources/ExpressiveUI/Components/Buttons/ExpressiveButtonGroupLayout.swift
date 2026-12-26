import SwiftUI

// A port of `ButtonGroupMeasurePolicy` in `ButtonGroup.kt`: who fits, how wide everyone is, and who
// pays when one of them is pressed.

/// How far each button of a group is pressed, animated as one value.
///
/// The widths have to be worked out again on every frame, from how far each press has come. Left to
/// itself SwiftUI works out the last frame only and moves every button there on its own. Two of them
/// that set off at different times would overlap on the way, or part.
struct ExpressivePressProgress: VectorArithmetic {
    /// 0 at rest and 1 when held. A spring goes a little past both.
    var values: [Double]

    static var zero: ExpressivePressProgress { ExpressivePressProgress(values: []) }

    subscript(index: Int) -> Double { values.indices.contains(index) ? values[index] : 0 }

    static func + (lhs: Self, rhs: Self) -> Self { combine(lhs, rhs, +) }
    static func - (lhs: Self, rhs: Self) -> Self { combine(lhs, rhs, -) }

    mutating func scale(by factor: Double) {
        for index in values.indices { values[index] *= factor }
    }

    var magnitudeSquared: Double { values.reduce(0) { $0 + $1 * $1 } }

    /// The shorter of the two counts as zeros from where it ends, so a group may gain a button while
    /// another is held.
    private static func combine(_ lhs: Self, _ rhs: Self, _ operation: (Double, Double) -> Double) -> Self {
        let count = max(lhs.values.count, rhs.values.count)
        return Self(values: (0..<count).map { operation(lhs[$0], rhs[$0]) })
    }
}

/// The arithmetic of a group, apart from the views.
struct ExpressiveButtonGroupMetrics: Equatable {
    /// The buttons that fit, at rest.
    var widths: [CGFloat]
    /// How many there are in all. The rest are in the menu.
    var count: Int
    var spacing: CGFloat
    /// The overflow indicator's, if something did not fit. It is narrower than it would like to be when the
    /// gap before it has taken some of its room.
    var indicator: CGFloat?

    /// The width of the whole group.
    var width: CGFloat {
        let buttons = widths.reduce(0, +)
        guard let indicator else { return buttons + spacing * CGFloat(max(widths.count - 1, 0)) }
        return buttons + spacing * CGFloat(widths.count) + indicator
    }

    /// - Parameters:
    ///   - natural: How wide each button would like to be.
    ///   - weights: Its share of what the others leave, for one that has a share.
    ///   - indicator: The width of the overflow indicator, should it be needed.
    ///   - available: What the group is offered. Nil for as much as it likes.
    ///   - pixel: The size of a pixel. Widths are whole pixels, and so are the gaps between them.
    init(
        natural: [CGFloat],
        weights: [CGFloat?],
        spacing: CGFloat,
        indicator: CGFloat,
        available: CGFloat?,
        pixel: CGFloat = 1
    ) {
        self.spacing = spacing
        count = natural.count
        var all = natural.map { Self.roundUp($0, to: pixel) }
        let weights = natural.indices.map { index -> CGFloat? in
            guard weights.indices.contains(index), let weight = weights[index], weight > 0 else { return nil }
            return min(weight, .greatestFiniteMagnitude)
        }
        let gaps = spacing * CGFloat(max(all.count - 1, 0))

        if weights.contains(where: { $0 != nil }) {
            let total = weights.reduce(0) { $0 + ($1 ?? 0) }
            let fixed = all.indices.reduce(0) { $0 + (weights[$1] == nil ? all[$1] : 0) }
            // With no width to share out, a share is worth what the hungriest of them asks for.
            let ideal = all.indices.reduce(0) { max($0, all[$1] / (weights[$1] ?? .infinity)) } * total
            let free = Self.round(max((available ?? fixed + gaps + ideal) - fixed - gaps, 0), to: pixel)
            let shares = weights.map { $0.map { Self.round(free * $0 / total, to: pixel) } }
            // Rounded, the shares can come to a few pixels more or less than there is. The first
            // buttons make up for it, a pixel each.
            var rest = free - shares.reduce(0) { $0 + ($1 ?? 0) }
            for (index, share) in shares.enumerated() {
                guard let share else { continue }
                let correction = abs(rest) > pixel / 2 ? (rest > 0 ? pixel : -pixel) : 0
                rest -= correction
                all[index] = max(share + correction, 0)
            }
        }

        let desired = all.reduce(0, +) + gaps
        guard let available, desired > available + pixel / 2 else {
            widths = all
            self.indicator = nil
            return
        }
        // Buttons go in as long as there is room for them and the indicator, and the first one that
        // has none ends the row.
        var room = available - indicator
        var shown: [CGFloat] = []
        for width in all {
            guard width <= room else { break }
            shown.append(width)
            room -= width + spacing
        }
        widths = shown
        // The gap before the indicator was not asked about, and it can leave the indicator that much less.
        // `overflowMeasurables` are measured in what remains.
        self.indicator = min(indicator, max(room + indicator, 0))
    }

    /// The widths while buttons are pressed.
    ///
    /// A pressed button takes `ratio` of its width from the ones that touch it, half from either side,
    /// and no more than either of them can give. So the group's own width never changes.
    ///
    /// - Parameter limits: The most each button gives up: the padding after its label. Nil for one that
    ///   takes no part.
    func squeezed(
        by progress: ExpressivePressProgress, ratio: CGFloat, limits: [CGFloat?], pixel: CGFloat = 1
    ) -> [CGFloat] {
        var result = widths
        // Compose allows a ratio of 0 and more. This leaves out what is not a number as well.
        guard ratio > 0 else { return result }
        func limit(_ index: Int) -> CGFloat { limits.indices.contains(index) ? limits[index] ?? 0 : 0 }

        for index in widths.indices {
            let pressed = CGFloat(progress[index])
            guard pressed != 0, limits.indices.contains(index), limits[index] != nil else { continue }
            let neighbours = [index - 1, index + 1].filter(widths.indices.contains)
            // Compose lets the only button shown grow over the gap before the overflow indicator. There
            // is nobody to pay for that, so here it stays as it is.
            guard !neighbours.isEmpty else { continue }
            let wanted = ratio * result[index] / CGFloat(neighbours.count)
            let growth = Self.round(pressed * neighbours.map(limit).reduce(wanted, min), to: pixel)
            for neighbour in neighbours {
                let paid = min(growth, result[neighbour])
                result[neighbour] -= paid
                result[index] += paid
            }
        }
        return result
    }

    private static func round(_ value: CGFloat, to pixel: CGFloat) -> CGFloat {
        guard pixel > 0 else { return value }
        return (value / pixel).rounded() * pixel
    }

    private static func roundUp(_ value: CGFloat, to pixel: CGFloat) -> CGFloat {
        guard pixel > 0, value.isFinite else { return max(value, 0) }
        // A width that is whole already may be a hair over it.
        return max(((value / pixel) - 0.01).rounded(.up) * pixel, 0)
    }
}

// MARK: - The layout

/// Lays out the buttons of a group in a row. The last view is the overflow indicator.
///
/// Every view is given exactly the width that is meant for it, as Compose does with fixed constraints,
/// and says how it is laid out with ``ExpressiveButtonGroupCell/Traits``. A view that has no place gets
/// no width at all.
struct ExpressiveButtonGroupLayout: Layout {
    var progress: ExpressivePressProgress
    let spacing: CGFloat
    let ratio: CGFloat
    let alignment: VerticalAlignment
    let pixel: CGFloat
    let widths: ExpressiveButtonGroupWidths

    var animatableData: ExpressivePressProgress {
        get { progress }
        set { progress = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let metrics = metrics(for: proposal.width, subviews) else { return .zero }
        let rows = extents(of: metrics, subviews)
        return CGSize(width: metrics.width, height: rows.above + rows.below)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let metrics = metrics(for: proposal.width, subviews) else { return }
        let baseline = bounds.minY + extents(of: metrics, subviews).above
        let limits = subviews.dropLast().map { $0[ExpressiveButtonGroupCell.Traits.self].limit }
        let widths = metrics.squeezed(by: progress, ratio: ratio, limits: limits, pixel: pixel)
        self.widths.place(filled(widths, for: subviews), atRest: filled(metrics.widths, for: subviews))

        var x = bounds.minX
        for (index, subview) in subviews.dropLast().enumerated() {
            guard widths.indices.contains(index) else {
                subview.place(at: bounds.origin, proposal: ProposedViewSize(width: 0, height: 0))
                continue
            }
            let proposal = ProposedViewSize(width: widths[index], height: nil)
            let guide = subview.dimensions(in: proposal)[alignment]
            subview.place(at: CGPoint(x: x, y: baseline - guide), proposal: proposal)
            x += widths[index] + spacing
        }
        guard let last = subviews.last else { return }
        let proposal = ProposedViewSize(width: metrics.indicator ?? 0, height: nil)
        let y = metrics.indicator == nil ? bounds.minY : baseline - last.dimensions(in: proposal)[alignment]
        last.place(at: CGPoint(x: metrics.indicator == nil ? bounds.minX : x, y: y), proposal: proposal)
    }

    private func metrics(for available: CGFloat?, _ subviews: Subviews) -> ExpressiveButtonGroupMetrics? {
        guard let indicator = subviews.last else { return nil }
        let buttons = subviews.dropLast()
        let traits = buttons.map { $0[ExpressiveButtonGroupCell.Traits.self] }
        func natural(_ subview: LayoutSubview) -> CGFloat { subview.sizeThatFits(.unspecified).width }
        // Offered no end of room, a button with a share would take no end of it.
        let isEndless = available.map { !$0.isFinite } ?? true
        return ExpressiveButtonGroupMetrics(
            natural: buttons.map(natural),
            weights: traits.map(\.weight),
            spacing: spacing,
            indicator: natural(indicator),
            available: isEndless ? nil : available,
            pixel: pixel
        )
    }

    /// With no width at all for the buttons that there is no room for.
    private func filled(_ widths: [CGFloat], for subviews: Subviews) -> [CGFloat] {
        widths + Array(repeating: 0, count: max(subviews.count - 1 - widths.count, 0))
    }

    /// How far the row reaches above and below the line that the buttons are aligned on.
    private func extents(
        of metrics: ExpressiveButtonGroupMetrics, _ subviews: Subviews
    ) -> (above: CGFloat, below: CGFloat) {
        widths.measure(filled(metrics.widths, for: subviews))
        var shown = zip(subviews.dropLast(), metrics.widths).map {
            $0.dimensions(in: ProposedViewSize(width: $1, height: nil))
        }
        if let indicator = metrics.indicator, let last = subviews.last {
            shown.append(last.dimensions(in: ProposedViewSize(width: indicator, height: nil)))
        }
        let above = shown.map { $0[alignment] }.max() ?? 0
        let below = shown.map { $0.height - $0[alignment] }.max() ?? 0
        return (above, below)
    }
}
