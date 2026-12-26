// Ported from Compose Material3's `internal/TextFieldImpl.kt`.
// Copyright 2022 The Android Open Source Project, Apache License 2.0.

import SwiftUI

/// Which part of a text field a view is, for ``ExpressiveTextFieldLayout``.
enum ExpressiveTextFieldSlot {
    case container, field, placeholder, label, leading, trailing, prefix, suffix, supporting
}

private struct ExpressiveTextFieldSlotKey: LayoutValueKey {
    static let defaultValue: ExpressiveTextFieldSlot? = nil
}

extension View {
    func expressiveTextFieldSlot(_ slot: ExpressiveTextFieldSlot) -> some View {
        layoutValue(key: ExpressiveTextFieldSlotKey.self, value: slot)
    }
}

/// The line the text is typed on: Material's height, and where the platform's glyphs sit on it.
///
/// A platform text field is a different height from its own text — 21pt for a 16pt font, 22 while it
/// is empty — and does not centre one in the other. So the box comes from the type scale and the
/// field is hung from its baseline.
struct ExpressiveTextFieldLine: Equatable {
    var height: CGFloat
    /// What the font makes of a line on its own.
    var naturalHeight: CGFloat
    /// From the top of that natural line to the baseline.
    var ascent: CGFloat

    init(_ style: ExpressiveTextStyle, scale: CGFloat) {
        height = style.lineHeight * scale
        naturalHeight = style.naturalLineHeight(scale: scale)
        ascent = style.naturalAscent(scale: scale)
    }

    /// The leading to ask for between lines.
    var spacing: CGFloat { max(height - naturalHeight, 0) }
    /// From the top of the box to the first baseline.
    var baseline: CGFloat { (height - naturalHeight) / 2 + ascent }

    /// How far down its box a field goes for its first baseline to land on the line's. A field of
    /// several lines reports none while it is empty, and starts where its text will. A view taller
    /// than a line is not text, and fills the box from the top.
    func offset(forBaseline reported: CGFloat) -> CGFloat {
        if reported < ascent / 2 { return baseline - ascent }
        return reported > height * 1.25 ? 0 : baseline - reported
    }

    /// The height that shows whole lines in a box of `boxHeight`: all of it but the leading that falls
    /// outside the text. The last line is a whole number of points to the platform, and a fraction less
    /// than that has it scroll by a point as soon as the caret gets there.
    func fieldHeight(boxHeight: CGFloat) -> CGFloat {
        max(boxHeight - height, 0) + naturalHeight.rounded(.up)
    }

    /// How many lines a field of `fieldHeight` shows. The spacing falls between lines and not after
    /// the last.
    func count(fieldHeight: CGFloat) -> Int {
        guard height > 0, fieldHeight.isFinite else { return 1 }
        return max(Int(((fieldHeight + spacing) / height).rounded()), 1)
    }

    /// The box of something `viewHeight` tall that is no field: whole lines if it is text, which has no
    /// leading around it and rounds each line up to a point, and what it asks for if it is not.
    func boxHeight(viewHeight: CGFloat) -> CGFloat {
        let count = CGFloat(count(fieldHeight: viewHeight))
        return abs(count * height - spacing - viewHeight) < count ? count * height : max(viewHeight, height)
    }
}

/// Measures and places the parts of a text field. See ``ExpressiveTextFieldGeometry``, which has the
/// arithmetic.
struct ExpressiveTextFieldLayout: Layout {
    var geometry: ExpressiveTextFieldGeometry
    var line: ExpressiveTextFieldLine
    /// The fewest and most lines a field of several shows.
    var lines: ClosedRange<Int>
    /// A field shows what fits in its lines. Anything else is as tall as it is.
    var isField = true

    /// The label's progress, which moves nearly everything. It reaches the geometry on every frame,
    /// so the label is measured as it shrinks rather than slid between two finished layouts.
    var animatableData: CGFloat {
        get { geometry.labelProgress }
        set { geometry.labelProgress = newValue }
    }

    private typealias Parts = [ExpressiveTextFieldSlot: LayoutSubview]

    private func parts(_ subviews: Subviews) -> Parts {
        var parts = Parts()
        for view in subviews {
            guard let slot = view[ExpressiveTextFieldSlotKey.self] else { continue }
            parts[slot] = view
        }
        return parts
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let parts = parts(subviews)
        guard let width = proposal.width else {
            let width = idealWidth(parts)
            return measure(parts, width: width, height: proposal.height).frames.size
        }
        // Asked how far it can stretch, a field answers as far as you like. It is laid out at a
        // finite width all the same, or a long label would have no lines to break into.
        let finite = width.isFinite ? max(width, 0) : 10_000
        var size = measure(parts, width: finite, height: proposal.height).frames.size
        size.width = width.isFinite ? finite : width
        return size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let parts = parts(subviews)
        let (_, frames) = measure(parts, width: bounds.width, height: bounds.height)

        func place(_ slot: ExpressiveTextFieldSlot, in frame: CGRect?, anchor: UnitPoint = .leading) {
            guard let view = parts[slot], let frame else { return }
            view.place(
                at: CGPoint(
                    x: bounds.minX + frame.minX + anchor.x * frame.width,
                    y: bounds.minY + frame.minY + anchor.y * frame.height
                ),
                anchor: anchor,
                proposal: ProposedViewSize(frame.size)
            )
        }

        place(.container, in: frames.container)
        place(.leading, in: frames.leading)
        place(.trailing, in: frames.trailing)
        place(.prefix, in: frames.prefix)
        place(.suffix, in: frames.suffix)
        place(.placeholder, in: frames.placeholder)
        place(.label, in: frames.label)
        place(.supporting, in: frames.supporting, anchor: .topLeading)

        if let field = parts[.field] {
            let proposal = fieldProposal(frames.field)
            let size = field.dimensions(in: proposal)
            var offset = line.offset(forBaseline: size[.firstTextBaseline])
            // What is as tall as its box has no room to be hung in.
            if !isField { offset = min(max(offset, 0), max(frames.field.height - size.height, 0)) }
            field.place(
                at: CGPoint(x: bounds.minX + frames.field.minX, y: bounds.minY + frames.field.minY + offset),
                proposal: proposal
            )
        }
    }

    // MARK: Measuring

    private func fieldProposal(_ frame: CGRect) -> ProposedViewSize {
        ProposedViewSize(width: frame.width, height: isField ? line.fieldHeight(boxHeight: frame.height) : frame.height)
    }

    private func measure(
        _ parts: Parts, width: CGFloat, height: CGFloat?
    ) -> (sizes: ExpressiveTextFieldGeometry.Sizes, frames: ExpressiveTextFieldGeometry.Frames) {
        var sizes = ExpressiveTextFieldGeometry.Sizes()

        func size(_ slot: ExpressiveTextFieldSlot, width: CGFloat? = nil) -> CGSize? {
            parts[slot]?.sizeThatFits(ProposedViewSize(width: width, height: nil))
        }
        /// As wide as it likes, unless there is less room than that.
        func size(_ slot: ExpressiveTextFieldSlot, upTo room: CGFloat) -> CGSize? {
            size(slot).flatMap { $0.width > room ? size(slot, width: room) : $0 }
        }
        func affix(_ slot: ExpressiveTextFieldSlot, upTo room: CGFloat) -> CGSize? {
            size(slot, upTo: room).map {
                CGSize(width: $0.width, height: max($0.height, ExpressiveTextFieldMetrics.minTextLineHeight))
            }
        }

        sizes.leading = size(.leading, upTo: width)
        sizes.trailing = size(.trailing, upTo: max(width - (sizes.leading?.width ?? 0), 0))
        sizes.prefix = affix(.prefix, upTo: geometry.prefixRoom(sizes, width: width))
        sizes.suffix = affix(.suffix, upTo: geometry.suffixRoom(sizes, width: width))
        sizes.label = size(.label, width: geometry.labelWidth(sizes, width: width))
        sizes.supporting = size(.supporting, width: max(width - 2 * ExpressiveTextFieldMetrics.padding, 0))

        let room = geometry.fieldSpan(sizes, width: width).width
        sizes.placeholder = size(.placeholder, width: room).map {
            CGSize(width: $0.width, height: max($0.height, ExpressiveTextFieldMetrics.minTextLineHeight))
        }
        sizes.field = CGSize(width: room, height: fieldHeight(parts, width: room))

        var frames = geometry.frames(sizes, width: width)
        // Given less height than it wants, a field of several lines gives up lines and scrolls, down
        // to the one it needs.
        if let height, height.isFinite, height < frames.size.height, !geometry.isSingleLine {
            sizes.field.height = max(sizes.field.height - (frames.size.height - height), line.height)
            if let placeholder = sizes.placeholder {
                let least = max(sizes.field.height, ExpressiveTextFieldMetrics.minTextLineHeight)
                sizes.placeholder?.height = min(placeholder.height, least)
            }
            frames = geometry.frames(sizes, width: width)
        }
        return (sizes, frames)
    }

    private func fieldHeight(_ parts: Parts, width: CGFloat) -> CGFloat {
        guard let field = parts[.field], !(isField && geometry.isSingleLine) else { return line.height }
        let natural = field.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        guard isField else {
            let height = line.boxHeight(viewHeight: natural)
            guard !geometry.isSingleLine else { return height }
            return min(max(height, CGFloat(lines.lowerBound) * line.height), CGFloat(lines.upperBound) * line.height)
        }
        let count = min(max(line.count(fieldHeight: natural), lines.lowerBound), lines.upperBound)
        return CGFloat(count) * line.height
    }

    private func idealWidth(_ parts: Parts) -> CGFloat {
        var sizes = ExpressiveTextFieldGeometry.Sizes()
        for (slot, view) in parts {
            let size = view.sizeThatFits(.unspecified)
            switch slot {
            case .leading: sizes.leading = size
            case .trailing: sizes.trailing = size
            case .prefix: sizes.prefix = size
            case .suffix: sizes.suffix = size
            case .label: sizes.label = size
            case .placeholder: sizes.placeholder = size
            case .field: sizes.field = size
            case .container, .supporting: break
            }
        }
        return geometry.idealWidth(sizes)
    }
}
