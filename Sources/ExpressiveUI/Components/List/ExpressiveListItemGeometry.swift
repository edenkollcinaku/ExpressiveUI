import SwiftUI

/// Where everything in a list item goes. A port of the two measure policies in androidx's
/// `ListItem.kt`, `InteractiveListItemMeasurePolicy` and `ListItemMeasurePolicy`.
struct ExpressiveListItemGeometry: Equatable {
    /// Compose's `ListItemType`. How many lines an item *counts as*, which is what its least height
    /// goes by. A headline that wraps does not change it.
    enum Lines: Equatable {
        case one, two, three

        init(hasOverline: Bool, hasSupporting: Bool, isSupportingMultiline: Bool) {
            if (hasOverline && hasSupporting) || isSupportingMultiline {
                self = .three
            } else {
                self = hasOverline || hasSupporting ? .two : .one
            }
        }

        /// `ItemOneLineContainerHeight` and its siblings.
        var minimumHeight: CGFloat {
            switch self {
            case .one: return 56
            case .two: return 72
            case .three: return 88
            }
        }
    }

    enum Alignment: Equatable {
        case top, center, bottom
    }

    let padding: EdgeInsets
    /// Between the leading slot and the text, and between the text and the trailing one.
    /// `ItemBetweenSpace`, or `LeadingContentEndPadding` in the baseline layout.
    let spacing: CGFloat
    let lines: Lines
    private let isBaseline: Bool
    private let fixedAlignment: Alignment?

    init(layout: ExpressiveListItemLayout, lines: Lines) {
        self.lines = lines
        isBaseline = layout.isBaseline
        spacing = layout.isBaseline ? 16 : 12

        var padding = layout.contentPadding
        if layout.isBaseline {
            // `ListItemVerticalPadding` and `ListItemThreeLineVerticalPadding`.
            padding.top = lines == .three ? 12 : 8
            padding.bottom = padding.top
        }
        self.padding = padding

        fixedAlignment = layout.verticalAlignment.map {
            switch $0 {
            case .top: return .top
            case .bottom: return .bottom
            default: return .center
            }
        }
    }

    /// The item's height around contents of these heights.
    func height(leading: CGFloat, text: CGFloat, trailing: CGFloat) -> CGFloat {
        max(lines.minimumHeight, padding.top + padding.bottom + max(leading, text, trailing))
    }

    /// `InteractiveListVerticalAlignmentBreakpoint`: halfway between a two-line and a three-line
    /// item, less the default padding. An item with more room than this inside it reads from the top.
    static let alignmentBreakpoint: CGFloat = (88 + 72) / 2 - 10 - 10

    /// How the slots line up in an item of `height`.
    func alignment(in height: CGFloat) -> Alignment {
        if let fixedAlignment { return fixedAlignment }
        if isBaseline { return lines == .three ? .top : .center }
        return height - padding.top - padding.bottom < Self.alignmentBreakpoint ? .center : .top
    }

    /// The top of something `contentHeight` tall in an item of `height`.
    func y(of contentHeight: CGFloat, in height: CGFloat) -> CGFloat {
        let room = height - padding.top - padding.bottom
        switch alignment(in: height) {
        case .top: return padding.top
        case .center: return padding.top + (room - contentHeight) / 2
        case .bottom: return padding.top + room - contentHeight
        }
    }
}

/// Lays out an item's five slots, which it is given in the order they are read out: leading,
/// overline, headline, supporting, trailing. A slot with nothing in it has no size, and takes no
/// spacing either.
struct ExpressiveListItemSlots: Layout {
    let layout: ExpressiveListItemLayout

    private struct Measured {
        var geometry: ExpressiveListItemGeometry
        var sizes: [CGSize]
        /// The width each slot was offered. It is placed with the same one, because a text offered
        /// exactly the width it said it needs can still round itself into an ellipsis.
        var widths: [CGFloat?]
        var textX: CGFloat

        var textHeight: CGFloat { sizes[1].height + sizes[2].height + sizes[3].height }
        var height: CGFloat {
            geometry.height(leading: sizes[0].height, text: textHeight, trailing: sizes[4].height)
        }
    }

    /// The leading slot is measured first and the trailing one with what it leaves, so of two that
    /// want too much it is the trailing one that gives way, and the text gives way to both.
    ///
    /// Either takes the size of its own that it has. Only one that is too wide for the item is
    /// offered what there is, which in SwiftUI is not the same question: a `Toggle` would say yes to
    /// all of it and leave the text nothing.
    private func measure(_ subviews: Subviews, width: CGFloat?) -> Measured {
        let sides = layout.contentPadding.leading + layout.contentPadding.trailing
        let spacing = ExpressiveListItemGeometry(layout: layout, lines: .one).spacing
        func span(_ size: CGSize) -> CGFloat { size == .zero ? 0 : size.width + spacing }
        func fit(_ index: Int, _ width: CGFloat?) -> CGSize {
            subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil))
        }

        func fitEnd(_ index: Int, _ available: CGFloat?) -> (size: CGSize, width: CGFloat?) {
            let ideal = fit(index, nil)
            guard let available, ideal.width > available else { return (ideal, nil) }
            return (fit(index, available), available)
        }

        let available = width.map { max($0 - sides, 0) }
        let (leading, leadingWidth) = fitEnd(0, available)
        let afterLeading = available.map { max($0 - span(leading), 0) }
        let (trailing, trailingWidth) = fitEnd(4, afterLeading)
        let text = afterLeading.map { max($0 - span(trailing), 0) }

        let overline = fit(1, text)
        let headline = fit(2, text)
        let supporting = subviews[3].dimensions(in: ProposedViewSize(width: text, height: nil))
        let supportingSize = CGSize(width: supporting.width, height: supporting.height)

        return Measured(
            geometry: ExpressiveListItemGeometry(
                layout: layout,
                lines: .init(
                    hasOverline: overline != .zero,
                    hasSupporting: supportingSize != .zero,
                    isSupportingMultiline: supportingSize != .zero
                        && supporting[.lastTextBaseline] - supporting[.firstTextBaseline] > 1
                )
            ),
            sizes: [leading, overline, headline, supportingSize, trailing],
            widths: [leadingWidth, text, text, text, trailingWidth],
            textX: layout.contentPadding.leading + span(leading)
        )
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        // As wide as it may be. Asked for its own width, as in a horizontal scroll view, it is as
        // wide as its contents.
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let measured = measure(subviews, width: width)
        if let width { return CGSize(width: width, height: measured.height) }

        let text = measured.sizes[1...3].map(\.width).max() ?? 0
        let trailing = measured.sizes[4] == .zero ? 0 : measured.sizes[4].width + measured.geometry.spacing
        return CGSize(
            width: measured.textX + text + trailing + layout.contentPadding.trailing,
            height: measured.height
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let measured = measure(subviews, width: bounds.width)

        func place(_ index: Int, x: CGFloat, y: CGFloat) {
            subviews[index].place(
                at: CGPoint(x: bounds.minX + x, y: bounds.minY + y),
                proposal: ProposedViewSize(width: measured.widths[index], height: nil)
            )
        }
        func y(of height: CGFloat) -> CGFloat { measured.geometry.y(of: height, in: bounds.height) }

        place(0, x: layout.contentPadding.leading, y: y(of: measured.sizes[0].height))
        place(
            4, x: bounds.width - layout.contentPadding.trailing - measured.sizes[4].width,
            y: y(of: measured.sizes[4].height)
        )
        var line = y(of: measured.textHeight)
        for index in 1...3 {
            place(index, x: measured.textX, y: line)
            line += measured.sizes[index].height
        }
    }
}
