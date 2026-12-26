import SwiftUI

// The measuring and placing here are ported from Compose Material3's `Tab.kt` and `TabRow.kt`.

/// The lengths in `Tab.kt` and `TabRow.kt`, and the sums made of them.
enum ExpressiveTabMetrics {
    /// `PrimaryNavigationTabTokens.ContainerHeight`.
    static let smallHeight: CGFloat = 48
    /// `LargeTabHeight`. The token says 64 and no code reads it.
    static let largeHeight: CGFloat = 72
    /// `PrimaryNavigationTabTokens.IconSize`.
    static let iconSize: CGFloat = 24
    /// `HorizontalTextPadding`.
    static let horizontalPadding: CGFloat = 16
    /// `TextDistanceFromLeadingIcon`.
    static let leadingIconToText: CGFloat = 8
    /// `IconDistanceFromBaseline`, in `sp`.
    static let iconToBaseline: CGFloat = 20
    /// `SingleLineTextBaselineWithIcon` and `DoubleLineTextBaselineWithIcon`, each with
    /// `ActiveIndicatorHeight` under it.
    static let oneLineBaselineToBottom: CGFloat = 14 + 3
    static let manyLineBaselineToBottom: CGFloat = 6 + 3
    /// The least an indicator is wide, whatever the tab holds.
    static let minIndicatorWidth: CGFloat = 24

    /// `TabBaselineLayout`'s height. The distance to the icon is counted with or without an icon,
    /// which is why two lines of text alone make a tab 60pt tall.
    static func height(text: CGFloat?, icon: CGFloat?, iconToBaseline: CGFloat) -> CGFloat {
        let least = text != nil && icon != nil ? largeHeight : smallHeight
        return max(least, (icon ?? 0) + (text ?? 0) + iconToBaseline)
    }

    /// `placeTextAndIcon`: the top edges of the text and of the icon above it.
    static func tops(
        height: CGFloat, icon: CGFloat, firstBaseline: CGFloat, lastBaseline: CGFloat, iconToBaseline: CGFloat
    ) -> (text: CGFloat, icon: CGFloat) {
        // Two lines of the same text are never half a point apart.
        let isOneLine = abs(lastBaseline - firstBaseline) < 0.5
        let text = height - lastBaseline - (isOneLine ? oneLineBaselineToBottom : manyLineBaselineToBottom)
        return (text, text - (icon + iconToBaseline - firstBaseline))
    }

    /// `TabPosition.contentWidth`, from the width a tab would take if it could.
    static func contentWidth(ideal: CGFloat, tab: CGFloat) -> CGFloat {
        max(min(ideal, tab) - horizontalPadding * 2, minIndicatorWidth)
    }
}

private extension ProposedViewSize {
    /// The width offered, where there is a real one.
    var finiteWidth: CGFloat? { width.flatMap { $0.isFinite ? $0 : nil } }
    var finiteHeight: CGFloat? { height.flatMap { $0.isFinite ? $0 : nil } }
}

/// `TabBaselineLayout`: the text a set distance from the bottom by its baseline, and the icon a set
/// distance above that. Either one alone is centred.
struct ExpressiveTabBaselineLayout: Layout {
    /// Whether the first of the subviews is the text. The one after it, or the only one, is the icon.
    let hasText: Bool
    let iconToBaseline: CGFloat

    private func parts(_ subviews: Subviews) -> (text: LayoutSubview?, icon: LayoutSubview?) {
        let icon = subviews.count > (hasText ? 1 : 0) ? subviews[hasText ? 1 : 0] : nil
        return (hasText ? subviews.first : nil, icon)
    }

    private func textProposal(_ width: CGFloat?) -> ProposedViewSize {
        ProposedViewSize(width: width.map { max($0 - ExpressiveTabMetrics.horizontalPadding * 2, 0) }, height: nil)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let (text, icon) = parts(subviews)
        let textSize = text?.sizeThatFits(textProposal(proposal.finiteWidth))
        let iconSize = icon?.sizeThatFits(.unspecified)
        return CGSize(
            width: max(textSize.map { $0.width + ExpressiveTabMetrics.horizontalPadding * 2 } ?? 0, iconSize?.width ?? 0),
            height: ExpressiveTabMetrics.height(
                text: textSize?.height, icon: iconSize?.height, iconToBaseline: iconToBaseline
            )
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (text, icon) = parts(subviews)
        guard let text, let icon else {
            (text ?? icon)?.place(
                at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center,
                proposal: text == nil ? .unspecified : textProposal(bounds.width)
            )
            return
        }
        let textBox = text.dimensions(in: textProposal(bounds.width))
        let tops = ExpressiveTabMetrics.tops(
            height: bounds.height,
            icon: icon.sizeThatFits(.unspecified).height,
            firstBaseline: textBox[.firstTextBaseline],
            lastBaseline: textBox[.lastTextBaseline],
            iconToBaseline: iconToBaseline
        )
        text.place(
            at: CGPoint(x: bounds.midX, y: bounds.minY + tops.text), anchor: .top,
            proposal: textProposal(bounds.width)
        )
        icon.place(
            at: CGPoint(x: bounds.midX, y: bounds.minY + tops.icon), anchor: .top, proposal: .unspecified
        )
    }
}

/// Fills the place the row gives a tab, with the tab's content in the middle of it and two rulers over
/// that: one as wide as the indicator should be and one as wide as the tab.
struct ExpressiveTabFrame: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let content = subviews.first else { return .zero }
        let size = content.sizeThatFits(ProposedViewSize(width: proposal.finiteWidth, height: nil))
        return CGSize(
            width: proposal.finiteWidth ?? size.width,
            height: max(proposal.finiteHeight ?? 0, size.height)
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let content = subviews.first else { return }
        let middle = CGPoint(x: bounds.midX, y: bounds.midY)
        content.place(at: middle, anchor: .center, proposal: ProposedViewSize(width: bounds.width, height: nil))
        guard subviews.count == 3 else { return }
        let width = ExpressiveTabMetrics.contentWidth(
            ideal: content.sizeThatFits(.unspecified).width, tab: bounds.width
        )
        subviews[1].place(at: middle, anchor: .center, proposal: ProposedViewSize(width: width, height: bounds.height))
        subviews[2].place(at: middle, anchor: .center, proposal: ProposedViewSize(bounds.size))
    }
}

/// `TabRowImpl`'s measure policy: every tab the same width, and as tall as the tallest.
struct ExpressiveFixedTabsLayout: Layout {
    private func height(_ subviews: Subviews, tabWidth: CGFloat) -> CGFloat {
        subviews.map { $0.sizeThatFits(ProposedViewSize(width: tabWidth, height: nil)).height }.max() ?? 0
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return CGSize(width: proposal.finiteWidth ?? 0, height: 0) }
        let count = CGFloat(subviews.count)
        let width = proposal.finiteWidth
            ?? (subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0) * count
        return CGSize(width: width, height: height(subviews, tabWidth: width / count))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else { return }
        let width = bounds.width / CGFloat(subviews.count)
        for (index, tab) in subviews.enumerated() {
            tab.place(
                at: CGPoint(x: bounds.minX + width * CGFloat(index), y: bounds.minY),
                proposal: ProposedViewSize(width: width, height: bounds.height)
            )
        }
    }
}

/// `ScrollableTabRowImpl`'s measure policy: every tab as wide as it wants and no less than
/// `minTabWidth`.
struct ExpressiveScrollingTabsLayout: Layout {
    let edgePadding: CGFloat
    let minTabWidth: CGFloat

    private func measure(_ subviews: Subviews) -> (widths: [CGFloat], height: CGFloat) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        return (sizes.map { max($0.width, minTabWidth) }, sizes.map(\.height).max() ?? 0)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let (widths, height) = measure(subviews)
        return CGSize(width: widths.reduce(edgePadding * 2, +), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX + edgePadding
        for (tab, width) in zip(subviews, measure(subviews).widths) {
            tab.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: width, height: bounds.height))
            x += width
        }
    }
}

/// `TabIndicatorOffsetNode` and the placement around it.
///
/// The leading edge and the width are on a spring. The width of the tab the indicator is centred in
/// is not, so between two tabs of different widths the indicator sets off half the difference away
/// from where it was. That step is Compose's, and it can only be seen in a scrolling row, where the
/// widths differ.
struct ExpressiveTabIndicatorLayout: Layout {
    var leading: CGFloat
    var width: CGFloat
    let tabWidth: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(leading, width) }
        set { (leading, width) = (newValue.first, newValue.second) }
    }

    /// The indicator's own leading edge.
    var indicatorLeading: CGFloat { leading + (tabWidth - width) / 2 }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(
            at: CGPoint(x: bounds.minX + indicatorLeading, y: bounds.maxY), anchor: .bottomLeading,
            proposal: ProposedViewSize(width: max(width, 0), height: bounds.height)
        )
    }
}
