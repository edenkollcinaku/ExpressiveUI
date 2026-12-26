import SwiftUI

/// The gaps on either side of a chip's label. A port of `ChipArrangement` in Compose's `Chip.kt`.
struct ExpressiveChipArrangement: Equatable {
    var leading: CGFloat
    var trailing: CGFloat

    /// `HorizontalSpacing` and `CompactHorizontalSpacing`.
    static let regular = ExpressiveChipArrangement(spacing: 8)
    static let compact: CGFloat = 4

    init(spacing: CGFloat) {
        self.init(leading: spacing, trailing: spacing)
    }

    init(leading: CGFloat, trailing: CGFloat) {
        self.leading = leading
        self.trailing = trailing
    }

    /// What the expressive chips use: an icon sits 4pt from the label, and a side without one keeps
    /// the 8 it has on any other chip. `FilterChipDefaults.horizontalArrangement(hasLeadingIcon, hasTrailingIcon)`.
    init(hasLeading: Bool, hasTrailing: Bool) {
        switch (hasLeading, hasTrailing) {
        case (true, true): self.init(spacing: Self.compact)
        case (true, false): self.init(leading: Self.compact, trailing: Self.regular.trailing)
        case (false, true): self.init(leading: Self.regular.leading, trailing: Self.compact)
        case (false, false): self = .regular
        }
    }

    /// The room the two gaps are given. It is theirs whether or not there is an icon to be apart
    /// from, which is where a chip's 16pt beside a bare label comes from: 8 of padding and 8 of this.
    var total: CGFloat { leading + trailing }

    /// Where the label starts, after a leading slot of `width`.
    ///
    /// Behind an empty slot it is the *trailing* gap that comes first. With only a trailing icon
    /// that puts the 4 before the label and the 8 between it and the icon, which reads like a slip
    /// in Compose and is what a phone shows.
    func labelOffset(after width: CGFloat) -> CGFloat {
        width > 0 ? width + leading : trailing
    }
}

/// The metrics Compose's four `ChipDefaults` share.
enum ExpressiveChipMetrics {
    static let height: CGFloat = 32
    static let iconSize: CGFloat = 18
    static let avatarSize: CGFloat = 24
    /// `maxChipWidth`, which only the chips that can be selected have.
    static let maximumWidth: CGFloat = 1000

    /// `ContentPadding`.
    static let padding = EdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8)

    /// `InputChipDefaults.contentPadding`. An avatar sits as far from the end of the chip as it does
    /// from the top.
    static func inputPadding(hasAvatar: Bool, hasLeadingIcon: Bool, hasTrailingIcon: Bool) -> EdgeInsets {
        EdgeInsets(
            top: 0,
            leading: hasAvatar || !hasLeadingIcon ? 4 : 8,
            bottom: 0,
            trailing: hasTrailingIcon ? 8 : 4
        )
    }
}

/// A chip's row: a slot, the label, and another slot, each slot open as far as its icon has got.
///
/// The width is laid out again on every frame an icon slides in on, so whatever is beside the chip
/// moves along with it, as it does on Android.
struct ExpressiveChipRow: Layout {
    /// How far open each slot is. Past 1 on a spring that overshoots.
    var leadingShown: CGFloat
    var trailingShown: CGFloat
    let leadingWidth: CGFloat
    let trailingWidth: CGFloat
    let arrangement: ExpressiveChipArrangement
    let padding: EdgeInsets
    let maximumWidth: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(leadingShown, trailingShown) }
        set {
            leadingShown = newValue.first
            trailingShown = newValue.second
        }
    }

    private var leading: CGFloat { max(leadingShown, 0) * leadingWidth }
    private var trailing: CGFloat { max(trailingShown, 0) * trailingWidth }

    /// Everything on the row but the label.
    var fixedWidth: CGFloat {
        padding.leading + leading + arrangement.total + trailing + padding.trailing
    }

    private func labelProposal(_ proposal: ProposedViewSize) -> ProposedViewSize {
        let width = min(proposal.width ?? .infinity, maximumWidth) - fixedWidth
        return ProposedViewSize(width: width.isFinite ? max(width, 0) : nil, height: nil)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let label = subviews[1].sizeThatFits(labelProposal(proposal))
        let tallest = max(
            label.height,
            leadingShown > 0 ? subviews[0].sizeThatFits(ProposedViewSize(width: leading, height: nil)).height : 0,
            trailingShown > 0 ? subviews[2].sizeThatFits(ProposedViewSize(width: trailing, height: nil)).height : 0
        )
        return CGSize(
            width: fixedWidth + label.width,
            height: max(tallest + padding.top + padding.bottom, ExpressiveChipMetrics.height)
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let start = bounds.minX + padding.leading
        let middle = (bounds.minY + padding.top + bounds.maxY - padding.bottom) / 2
        subviews[0].place(
            at: CGPoint(x: start, y: middle), anchor: .leading,
            proposal: ProposedViewSize(width: leading, height: nil)
        )
        subviews[1].place(
            at: CGPoint(x: start + arrangement.labelOffset(after: leading), y: middle), anchor: .leading,
            proposal: labelProposal(proposal)
        )
        subviews[2].place(
            at: CGPoint(x: bounds.maxX - padding.trailing, y: middle), anchor: .trailing,
            proposal: ProposedViewSize(width: trailing, height: nil)
        )
    }

    /// The label's baselines are the chip's, so that a chip can stand in a line of text.
    func explicitAlignment(
        of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) -> CGFloat? {
        guard guide == .firstTextBaseline || guide == .lastTextBaseline else { return nil }
        let label = subviews[1].dimensions(in: labelProposal(proposal))
        return (bounds.minY + padding.top + bounds.maxY - padding.bottom - label.height) / 2 + label[guide]
    }
}

/// An icon's place on the row. The icon keeps its size and its outer edge while the slot opens over
/// it. Compose's `expandHorizontally` and `fadeIn`, and their way back.
struct ExpressiveChipSlot<Icon: View>: View {
    let icon: Icon
    let isShown: Bool
    let size: CGFloat
    let color: Color
    let alignment: Alignment
    let fade: Animation?
    /// Everything about the chip that changes at once. An icon that stays takes its new colour with
    /// the rest.
    let state: ExpressiveChipState

    @State private var last = Last()

    var body: some View {
        kept
            .animation(nil, value: state)
            .modifier(Fade(shown: isShown ? 1 : 0))
            .animation(fade, value: isShown)
            .frame(minWidth: 0, maxWidth: .infinity, alignment: alignment)
            .modifier(Curtain(shown: isShown ? 1 : 0, state: state))
    }

    private var kept: some View {
        if isShown {
            last.icon = icon
            last.color = color
        }
        return last.icon
            .expressiveIconSize(size)
            .expressiveContentColor(last.color ?? color)
    }

    /// The icon that was last in the slot and the colour it had, to fade out once the app has taken
    /// it away. Compose's `rememberRetainedState`. SwiftUI's own transitions leave a view where it
    /// stood, and here the slot moves and closes around it.
    private final class Last {
        var icon: Icon?
        var color: Color?
    }

    /// Once the icon has faded it is gone, and is not kept running unseen.
    private struct Fade: ViewModifier, Animatable {
        var shown: Double

        var animatableData: Double {
            get { shown }
            set { shown = newValue }
        }

        func body(content: Content) -> some View {
            ZStack {
                if shown > 0 { content.opacity(shown) }
            }
        }
    }

    /// Clips while the slot is less than the icon, and not otherwise: some symbols are a little
    /// wider than Material's box.
    private struct Curtain: ViewModifier, Animatable {
        var shown: CGFloat
        let state: ExpressiveChipState

        var animatableData: CGFloat {
            get { shown }
            set { shown = newValue }
        }

        func body(content: Content) -> some View {
            // The row is laid out again on every frame, and the clip has to be where the slot is.
            // Left alone it travels to its new place by itself. And while a slot closes, SwiftUI
            // measures the clip from the start of the row, unless it is drawn as one with the icon.
            content
                .clipShape(Sides(isOpen: shown >= 1))
                .compositingGroup()
                .animation(nil, value: state)
        }
    }

    private struct Sides: Shape {
        let isOpen: Bool

        func path(in rect: CGRect) -> Path {
            Path(rect.insetBy(dx: isOpen ? -100 : 0, dy: -100))
        }
    }
}

/// What a chip changes on from one frame to the next. None of it animates by itself.
struct ExpressiveChipState: Equatable {
    var isSelected: Bool
    var isEnabled: Bool
    var hasLeading: Bool
    var hasTrailing: Bool
}

/// A slot with nothing in it, told apart from one with something. Compose has a null lambda for it.
/// Here it is an `EmptyView`, or an `if` that is not true.
protocol ExpressiveEmptySlot {
    var isEmptySlot: Bool { get }
}

extension EmptyView: ExpressiveEmptySlot {
    var isEmptySlot: Bool { true }
}

extension Optional: ExpressiveEmptySlot {
    var isEmptySlot: Bool {
        guard let self else { return true }
        return (self as? ExpressiveEmptySlot)?.isEmptySlot ?? false
    }
}

extension View {
    var isEmptySlot: Bool { (self as? ExpressiveEmptySlot)?.isEmptySlot ?? false }
}
