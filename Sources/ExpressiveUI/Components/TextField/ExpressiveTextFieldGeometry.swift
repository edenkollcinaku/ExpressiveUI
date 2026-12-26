// The arithmetic of a text field, ported from Compose Material3's `internal/TextFieldImpl.kt`
// (`TextFieldMeasurePolicy`, `OutlinedTextFieldMeasurePolicy`) and `outlineCutout` in
// `OutlinedTextField.kt`. Copyright 2022 The Android Open Source Project, Apache License 2.0.

import SwiftUI

/// The numbers a text field is laid out with, from `TextFieldDefaults` and `TextFieldImpl.kt`.
enum ExpressiveTextFieldMetrics {
    /// `MinWidth`. What a field asks for when it is not told how wide to be.
    static let minWidth: CGFloat = 280
    /// `MinHeight`.
    static let minHeight: CGFloat = 56
    /// `TextFieldPadding`.
    static let padding: CGFloat = 16
    /// `TextFieldWithLabelVerticalPadding`: above the label, and below the text.
    static let verticalPaddingWithLabel: CGFloat = 8
    /// `AboveLabelHorizontalPadding`, `AboveLabelBottomPadding`.
    static let aboveLabelPadding: CGFloat = 4
    /// `SupportingTopPadding`.
    static let supportingTopPadding: CGFloat = 4
    /// `PrefixSuffixTextPadding`.
    static let affixPadding: CGFloat = 2
    /// `MinTextLineHeight`, `MinFocusedLabelLineHeight`, `MinSupportingTextLineHeight`.
    static let minTextLineHeight: CGFloat = 24
    static let minMinimizedLabelHeight: CGFloat = 16
    static let minSupportingTextHeight: CGFloat = 16
    /// `SmallIconButtonTokens.IconSize`, which an icon slot is assumed to hold.
    static let iconSize: CGFloat = 24
    /// `OutlinedTextFieldInnerPadding`: how much wider than the label the gap in the border is, at
    /// either end.
    static let cutoutPadding: CGFloat = 4
    /// `UnfocusedIndicatorThickness`, `FocusedIndicatorThickness`, and the outlined field's two.
    static let unfocusedIndicatorThickness: CGFloat = 1
    static let focusedIndicatorThickness: CGFloat = 2

    /// `contentPaddingWithLabel` and `contentPaddingWithoutLabel`. Only a label *inside* the
    /// container shares the height with the text.
    static func contentPadding(hasLabelInside: Bool) -> EdgeInsets {
        let vertical = hasLabelInside ? verticalPaddingWithLabel : padding
        return EdgeInsets(top: vertical, leading: padding, bottom: vertical, trailing: padding)
    }
}

func expressiveInterpolate(_ start: CGFloat, _ end: CGFloat, _ fraction: CGFloat) -> CGFloat {
    start + (end - start) * fraction
}

/// Where everything in a text field goes, given how big each thing is.
///
/// x runs from the leading edge, so there is no left or right here: SwiftUI mirrors a layout in a
/// right-to-left one, and an alignment is already named by reading direction.
struct ExpressiveTextFieldGeometry {
    /// Where the label is, once it is known to exist.
    enum Label {
        /// In the container with the text, `InsideTextFieldLayout`.
        case inside
        /// In the border, `CutoutTextFieldLayout`.
        case cutout
        /// On top of the container, which `InsideTextFieldLayout` also lays out.
        case above
    }

    /// What was measured. A slot that holds nothing is nil.
    struct Sizes {
        var field = CGSize.zero
        var placeholder: CGSize?
        var label: CGSize?
        var leading: CGSize?
        var trailing: CGSize?
        var prefix: CGSize?
        var suffix: CGSize?
        var supporting: CGSize?
    }

    struct Frames: Equatable {
        var size = CGSize.zero
        var container = CGRect.zero
        var field = CGRect.zero
        var placeholder: CGRect?
        var label: CGRect?
        var leading: CGRect?
        var trailing: CGRect?
        var prefix: CGRect?
        var suffix: CGRect?
        var supporting: CGRect?
    }

    var label: Label = .inside
    /// 0 with the label expanded over the text, 1 with it out of the way. A spring takes it past
    /// both, and everything below extrapolates as Compose does.
    var labelProgress: CGFloat = 1
    var minimizedAlignment: HorizontalAlignment = .leading
    var expandedAlignment: HorizontalAlignment = .leading
    var isSingleLine = true
    var contentPadding = ExpressiveTextFieldMetrics.contentPadding(hasLabelInside: true)
    /// `textFieldHorizontalIconPadding()`: the margin an icon already has inside its slot, which the
    /// content padding on that side is reduced by.
    var iconPadding: CGFloat = 12
    var minHeight: CGFloat = ExpressiveTextFieldMetrics.minHeight
    /// `minimizedLabelHalfHeight()`: half a line of `bodySmall`, at the reader's text size.
    var minimizedLabelHalfHeight: CGFloat = 8
    /// Whether the placeholder and the affixes are there to be seen. Compose leaves a part it has
    /// faded out of the layout, so a long placeholder does not hold an empty field open, and a long
    /// label does not wrap around a prefix nobody can see.
    var showsPlaceholder = true
    var showsAffixes = true

    // MARK: Room

    func startPadding(_ sizes: Sizes) -> CGFloat {
        sizes.leading == nil ? contentPadding.leading : max(contentPadding.leading - iconPadding, 0)
    }

    func endPadding(_ sizes: Sizes) -> CGFloat {
        sizes.trailing == nil ? contentPadding.trailing : max(contentPadding.trailing - iconPadding, 0)
    }

    /// The most room an affix has: what the icons, and a prefix the suffix, have left of the width.
    /// Longer ones wrap, and the text is left with nothing.
    func prefixRoom(_ sizes: Sizes, width: CGFloat) -> CGFloat {
        let icons = (sizes.leading?.width ?? 0) + (sizes.trailing?.width ?? 0)
        return max(width - icons - startPadding(sizes) - ExpressiveTextFieldMetrics.affixPadding, 0)
    }

    func suffixRoom(_ sizes: Sizes, width: CGFloat) -> CGFloat {
        let icons = (sizes.leading?.width ?? 0) + (sizes.trailing?.width ?? 0)
        return max(width - icons - prefixWidth(sizes) - ExpressiveTextFieldMetrics.affixPadding - endPadding(sizes), 0)
    }

    private func prefixWidth(_ sizes: Sizes) -> CGFloat {
        guard let prefix = sizes.prefix else { return 0 }
        return startPadding(sizes) + prefix.width + ExpressiveTextFieldMetrics.affixPadding
    }

    private func suffixWidth(_ sizes: Sizes) -> CGFloat {
        guard let suffix = sizes.suffix else { return 0 }
        return ExpressiveTextFieldMetrics.affixPadding + suffix.width + endPadding(sizes)
    }

    /// The parts that take up room, which are the ones there are to be seen.
    private func seen(_ sizes: Sizes) -> Sizes {
        var sizes = sizes
        if !showsPlaceholder { sizes.placeholder = nil }
        if !showsAffixes {
            sizes.prefix = nil
            sizes.suffix = nil
        }
        return sizes
    }

    private func occupiedWidth(_ sizes: Sizes) -> CGFloat {
        let sizes = seen(sizes)
        return (sizes.leading?.width ?? 0) + (sizes.trailing?.width ?? 0) + prefixWidth(sizes) + suffixWidth(sizes)
    }

    /// Where the text starts and how much room it has, once the icons and affixes are measured.
    func fieldSpan(_ sizes: Sizes, width: CGFloat) -> (x: CGFloat, width: CGFloat) {
        let start = (sizes.leading?.width ?? 0) + (sizes.prefix == nil ? startPadding(sizes) : prefixWidth(sizes))
        let end = (sizes.trailing?.width ?? 0) + (sizes.suffix == nil ? endPadding(sizes) : suffixWidth(sizes))
        return (start, max(width - start - end, 0))
    }

    /// The most room the label has. In the border it is not held in by the icons, so it gains width
    /// on its way up.
    func labelWidth(_ sizes: Sizes, width: CGFloat) -> CGFloat {
        let room: CGFloat
        switch label {
        case .inside:
            room = width - occupiedWidth(sizes) - startPadding(sizes) - endPadding(sizes)
        case .cutout:
            let padding = contentPadding.leading + contentPadding.trailing
            room = width - expressiveInterpolate(occupiedWidth(sizes) + padding, padding, labelProgress)
        case .above:
            room = width - 2 * ExpressiveTextFieldMetrics.aboveLabelPadding
        }
        return max(room, 0)
    }

    /// The least the label may be tall: it shrinks from a line of `bodyLarge` to one of `bodySmall`.
    var minLabelHeight: CGFloat {
        expressiveInterpolate(
            ExpressiveTextFieldMetrics.minTextLineHeight, ExpressiveTextFieldMetrics.minMinimizedLabelHeight, labelProgress
        )
    }

    /// `calculateWidth`: how wide the field would be if nobody said, which is its content but never
    /// less than 280.
    func idealWidth(_ sizes: Sizes) -> CGFloat {
        let sizes = seen(sizes)
        let affixes = prefixWidth(sizes) + suffixWidth(sizes)
        let start = sizes.prefix == nil ? startPadding(sizes) : 0
        let end = sizes.suffix == nil ? endPadding(sizes) : 0
        let text = max(sizes.field.width, sizes.placeholder?.width ?? 0) + affixes + start + end
        let icons = (sizes.leading?.width ?? 0) + (sizes.trailing?.width ?? 0)
        let labelWidth = sizes.label?.width ?? 0

        let content: CGFloat
        switch label {
        case .inside:
            content = icons + max(text, labelWidth + startPadding(sizes) + endPadding(sizes))
        case .cutout:
            let padding = contentPadding.leading + contentPadding.trailing
            content = max(
                icons + max(text, expressiveInterpolate(labelWidth, 0, labelProgress)),
                (labelWidth + padding) * labelProgress
            )
        case .above:
            content = icons + text
        }
        return max(content, ExpressiveTextFieldMetrics.minWidth)
    }

    // MARK: Frames

    func frames(_ sizes: Sizes, width: CGFloat) -> Frames {
        let labelHeight = sizes.label.map { max($0.height, minLabelHeight) } ?? 0
        let isAbove = label == .above && sizes.label != nil
        let isCutout = label == .cutout
        /// The label's own strip on top: all of it above the container, or the half that stands out
        /// of the border, which `topPaddingForLabelCutout` reserves outside the minimum height.
        let aboveHeight = isAbove
            ? max(sizes.label?.height ?? 0, ExpressiveTextFieldMetrics.minMinimizedLabelHeight - ExpressiveTextFieldMetrics.aboveLabelPadding)
                + ExpressiveTextFieldMetrics.aboveLabelPadding
            : 0
        let overhang = isCutout && sizes.label != nil ? minimizedLabelHalfHeight : 0
        let supportingHeight = sizes.supporting.map {
            max($0.height + ExpressiveTextFieldMetrics.supportingTopPadding, ExpressiveTextFieldMetrics.minSupportingTextHeight)
        } ?? 0

        let inner = isCutout
            ? cutoutHeight(sizes, labelHeight: labelHeight)
            : insideHeight(sizes, labelHeight: isAbove ? 0 : labelHeight)
        let total = max(aboveHeight + inner + supportingHeight, minHeight)
        let height = total - supportingHeight - aboveHeight
        let top = overhang + aboveHeight

        /// A line of text with nothing over it is centred; several start at the padding.
        func restingY(_ size: CGSize) -> CGFloat {
            isSingleLine ? (height - size.height) / 2 : contentPadding.top
        }

        func textY(_ size: CGSize) -> CGFloat {
            guard sizes.label != nil else { return restingY(size) }
            switch label {
            case .inside: return contentPadding.top + labelHeight
            case .cutout: return max(restingY(size), labelHeight / 2)
            case .above: return contentPadding.top
            }
        }

        var frames = Frames()
        frames.size = CGSize(width: width, height: overhang + total)
        frames.container = CGRect(x: 0, y: top, width: width, height: height)

        let span = fieldSpan(sizes, width: width)
        // A line of small type is centred in the least height a line has.
        let line = CGSize(width: span.width, height: max(sizes.field.height, ExpressiveTextFieldMetrics.minTextLineHeight))
        frames.field = CGRect(
            x: span.x, y: top + textY(line) + (line.height - sizes.field.height) / 2,
            width: span.width, height: sizes.field.height
        )
        frames.placeholder = sizes.placeholder.map {
            CGRect(x: span.x, y: top + textY($0), width: span.width, height: $0.height)
        }
        frames.leading = sizes.leading.map {
            CGRect(origin: CGPoint(x: 0, y: top + (height - $0.height) / 2), size: $0)
        }
        frames.trailing = sizes.trailing.map {
            CGRect(origin: CGPoint(x: width - $0.width, y: top + (height - $0.height) / 2), size: $0)
        }
        frames.prefix = sizes.prefix.map {
            CGRect(origin: CGPoint(x: (sizes.leading?.width ?? 0) + startPadding(sizes), y: top + textY($0)), size: $0)
        }
        frames.suffix = sizes.suffix.map {
            let x = width - (sizes.trailing?.width ?? 0) - endPadding(sizes) - $0.width
            return CGRect(origin: CGPoint(x: x, y: top + textY($0)), size: $0)
        }
        frames.supporting = sizes.supporting.map {
            CGRect(
                x: ExpressiveTextFieldMetrics.padding,
                y: top + height + ExpressiveTextFieldMetrics.supportingTopPadding,
                width: max(width - 2 * ExpressiveTextFieldMetrics.padding, 0),
                height: $0.height
            )
        }
        frames.label = sizes.label.map { size in
            labelFrame(size, sizes, height: labelHeight, containerHeight: height, top: top, width: width)
        }
        return frames
    }

    /// The text and whatever stands on its line.
    private func inputHeight(_ sizes: Sizes) -> CGFloat {
        let sizes = seen(sizes)
        return max(
            sizes.field.height, ExpressiveTextFieldMetrics.minTextLineHeight,
            sizes.placeholder?.height ?? 0, sizes.prefix?.height ?? 0, sizes.suffix?.height ?? 0
        )
    }

    /// `TextFieldMeasurePolicy.calculateHeight`, for the container alone.
    private func insideHeight(_ sizes: Sizes, labelHeight: CGFloat) -> CGFloat {
        let hasLabel = labelHeight > 0
        let input = max(inputHeight(sizes), hasLabel ? expressiveInterpolate(labelHeight, 0, labelProgress) : 0)
        // The label goes from lying over the text to standing on it, so what it adds grows as it
        // rises. A line of it is counted from the start, which keeps the common field one height.
        let eased = labelProgress < 1
            ? CGFloat(ExpressiveEasing.emphasizedAccelerate(Double(labelProgress)))
            : labelProgress
        let raised = hasLabel ? max(2 * minimizedLabelHalfHeight, labelHeight * eased) : 0
        let middle = contentPadding.top + contentPadding.bottom + raised + input
        return max(middle, sizes.leading?.height ?? 0, sizes.trailing?.height ?? 0)
    }

    /// `OutlinedTextFieldMeasurePolicy.calculateHeight`, likewise.
    private func cutoutHeight(_ sizes: Sizes, labelHeight: CGFloat) -> CGFloat {
        let input = max(inputHeight(sizes), expressiveInterpolate(labelHeight, 0, labelProgress))
        let top = expressiveInterpolate(contentPadding.top, max(contentPadding.top, labelHeight / 2), labelProgress)
        return max(top + input + contentPadding.bottom, sizes.leading?.height ?? 0, sizes.trailing?.height ?? 0)
    }

    private func labelFrame(
        _ size: CGSize, _ sizes: Sizes, height: CGFloat, containerHeight: CGFloat, top: CGFloat, width: CGFloat
    ) -> CGRect {
        let leading = sizes.leading?.width ?? 0
        let trailing = sizes.trailing?.width ?? 0
        let middle = (containerHeight - height) / 2

        switch label {
        case .above:
            let padding = ExpressiveTextFieldMetrics.aboveLabelPadding
            let x = padding + minimizedAlignment.offset(of: size.width, in: width - 2 * padding)
            return CGRect(x: x, y: 0, width: size.width, height: size.height)

        case .inside:
            let start = leading + startPadding(sizes)
            let space = width - start - trailing - endPadding(sizes)
            let x = expressiveInterpolate(
                start + expandedAlignment.offset(of: size.width, in: space),
                start + minimizedAlignment.offset(of: size.width, in: space),
                labelProgress
            )
            let y = expressiveInterpolate(
                isSingleLine ? middle : contentPadding.top + minimizedLabelHalfHeight, contentPadding.top, labelProgress
            )
            return CGRect(x: x, y: top + y, width: size.width, height: height)

        case .cutout:
            let start = sizes.leading == nil ? contentPadding.leading : leading + startPadding(sizes)
            let end = sizes.trailing == nil ? contentPadding.trailing : trailing + endPadding(sizes)
            let x = expressiveInterpolate(
                start + expandedAlignment.offset(of: size.width, in: width - start - end),
                contentPadding.leading + minimizedAlignment.offset(
                    of: size.width, in: width - contentPadding.leading - contentPadding.trailing
                ),
                labelProgress
            )
            let y = expressiveInterpolate(isSingleLine ? middle : contentPadding.top, -height / 2, labelProgress)
            return CGRect(x: x, y: top + y, width: size.width, height: height)
        }
    }

    /// `outlineCutout`: the part of the container the border and the fill are left out of, in the
    /// container's own space, or nil while there is no gap yet. It opens from the label's edge as
    /// the label rises, so the line is broken before the label gets there.
    func cutout(labelSize: CGSize, containerWidth: CGFloat) -> CGRect? {
        let width = labelSize.width * labelProgress
        guard label == .cutout, width > 0 else { return nil }
        let space = containerWidth - contentPadding.leading - contentPadding.trailing
        let x = contentPadding.leading + minimizedAlignment.offset(of: width, in: space)
        let left = max(x - ExpressiveTextFieldMetrics.cutoutPadding, 0)
        let right = min(x + width + ExpressiveTextFieldMetrics.cutoutPadding, containerWidth)
        let height = max(labelSize.height, minLabelHeight) * labelProgress
        return CGRect(x: left, y: -height / 2, width: max(right - left, 0), height: height)
    }
}

extension HorizontalAlignment {
    /// `Alignment.Horizontal.align`, measured from the leading edge.
    func offset(of size: CGFloat, in space: CGFloat) -> CGFloat {
        switch self {
        case .center: return (space - size) / 2
        case .trailing: return space - size
        default: return 0
        }
    }
}
