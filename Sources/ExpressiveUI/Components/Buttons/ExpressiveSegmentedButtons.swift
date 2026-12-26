import SwiftUI

/// One segment of an ``ExpressiveSegmentedButtons`` row.
public struct ExpressiveSegmentedButtonOption<Value: Hashable>: Identifiable {
    public var id: Value { value }
    public var value: Value
    public var label: LocalizedStringKey
    /// Shown while this segment is *not* selected. Compose's `inactiveContent`. Leave it out and the
    /// segment has no icon until it is selected.
    public var systemImage: String?
    /// Shown while it is. Compose's `activeContent`. Nil keeps `systemImage`, or shows nothing if there
    /// is none.
    public var selectedSystemImage: String?
    public var isEnabled: Bool

    var slots = ExpressiveGroupLabel.Slots()
    var selectedIcon: AnyView?

    public init(
        value: Value,
        label: LocalizedStringKey,
        systemImage: String? = nil,
        selectedSystemImage: String? = "checkmark",
        isEnabled: Bool = true
    ) {
        self.value = value
        self.label = label
        self.systemImage = systemImage
        self.selectedSystemImage = selectedSystemImage
        self.isEnabled = isEnabled
    }

    /// Draws `content` where the label goes. For text that is not a localised key.
    public func labelContent<Content: View>(@ViewBuilder _ content: () -> Content) -> ExpressiveSegmentedButtonOption {
        var option = self
        option.slots.label = AnyView(content())
        return option
    }

    /// Draws `content` in place of `systemImage`. The label makes way for what is wider than 18.
    public func iconContent<Content: View>(@ViewBuilder _ content: () -> Content) -> ExpressiveSegmentedButtonOption {
        var option = self
        option.slots.icon = AnyView(content())
        return option
    }

    /// Draws `content` in place of `selectedSystemImage`.
    public func selectedIconContent<Content: View>(
        @ViewBuilder _ content: () -> Content
    ) -> ExpressiveSegmentedButtonOption {
        var option = self
        option.selectedIcon = AnyView(content())
        return option
    }

    var restingIconView: AnyView? {
        slots.icon ?? systemImage.map { AnyView(ExpressiveSegmentSymbol(name: $0)) }
    }

    var selectedIconView: AnyView? {
        selectedIcon ?? selectedSystemImage.map { AnyView(ExpressiveSegmentSymbol(name: $0)) }
    }
}

/// Material 3's segmented button: outlined segments in a single row, sharing their borders, with a
/// checkmark that grows into the selected one.
///
/// One choice out of a set, Compose's `SingleChoiceSegmentedButtonRow`:
///
/// ```swift
/// ExpressiveSegmentedButtons(selection: $range, options: [
///     .init(value: .day, label: "Day"),
///     .init(value: .week, label: "Week"),
///     .init(value: .month, label: "Month")
/// ])
/// ```
///
/// Any number of choices, `MultiChoiceSegmentedButtonRow`. Pass a `Set` and each segment toggles
/// on its own. Material asks for between two and five of them; past that it wants chips.
///
/// ```swift
/// ExpressiveSegmentedButtons(selection: $modes, options: modes)
/// ```
///
/// This is not ``ExpressiveConnectedButtonGroup``. Both put choices in a row, but a segmented button
/// is outlined, shares one border line between neighbours, and marks its selection with a checkmark;
/// the connected group is filled, keeps its segments 2pt apart, and marks selection by turning the
/// chosen one into a pill. Segmented buttons came first; the connected group is what Expressive
/// reaches for now.
public struct ExpressiveSegmentedButtons<Value: Hashable>: View {
    @Environment(\.displayScale) private var displayScale
    @Environment(\.expressiveMinimumInteractiveSize) private var minimumInteractiveSize

    private let selection: ExpressiveGroupSelection<Value>
    private let fillsWidth: Bool
    private let shape: ExpressiveCornerShape?
    private let options: [ExpressiveSegmentedButtonOption<Value>]
    private let look: ExpressiveSegmentLook

    /// One choice out of the set.
    ///
    /// - Parameters:
    ///   - fillsWidth: Whether the row takes all the width it is offered. By itself it is as wide as its
    ///     widest segment asks for, times the number of them.
    ///   - colors: Replaces some or all of the colours.
    ///   - borderWidth: The width of the outline, which is also how far one segment lies over the next.
    ///   - shape: The corners of the whole row. Nil for full ones.
    ///   - contentPadding: The space around each label. Nil for `SegmentedButtonDefaults.ContentPadding`.
    public init(
        selection: Binding<Value>,
        fillsWidth: Bool = false,
        colors: ExpressiveSegmentedButtonColors = ExpressiveSegmentedButtonColors(),
        borderWidth: CGFloat = 1,
        shape: ExpressiveCornerShape? = nil,
        contentPadding: EdgeInsets? = nil,
        options: [ExpressiveSegmentedButtonOption<Value>]
    ) {
        self.selection = .single(selection)
        self.fillsWidth = fillsWidth
        self.shape = shape
        self.options = options
        look = ExpressiveSegmentLook(colors: colors, borderWidth: borderWidth, contentPadding: contentPadding)
    }

    /// Any number of choices, including none.
    public init(
        selection: Binding<Set<Value>>,
        fillsWidth: Bool = false,
        colors: ExpressiveSegmentedButtonColors = ExpressiveSegmentedButtonColors(),
        borderWidth: CGFloat = 1,
        shape: ExpressiveCornerShape? = nil,
        contentPadding: EdgeInsets? = nil,
        options: [ExpressiveSegmentedButtonOption<Value>]
    ) {
        self.selection = .multiple(selection)
        self.fillsWidth = fillsWidth
        self.shape = shape
        self.options = options
        look = ExpressiveSegmentLook(colors: colors, borderWidth: borderWidth, contentPadding: contentPadding)
    }

    public var body: some View {
        // Two neighbours' borders land on the same line rather than beside each other. Compose's `space`.
        ExpressiveSegmentedRow(
            overlap: look.borderWidth,
            fillsWidth: fillsWidth,
            minimumHeight: minimumInteractiveSize,
            pixel: 1 / max(displayScale, 1)
        ) {
            ForEach(Array(options.enumerated()), id: \.element.id) { index, option in
                ExpressiveSegment(
                    selection: selection,
                    option: option,
                    look: look,
                    shape: look.base(shape).segment(index, of: options.count),
                    touchHeight: minimumInteractiveSize
                )
                .disabled(!option.isEnabled)
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// Replacements for a segmented button's colours. What is left nil comes from the theme. Compose's
/// `SegmentedButtonColors`.
public struct ExpressiveSegmentedButtonColors: Equatable, Sendable {
    public var activeContainer: Color?
    /// The label, the icon and the ripple of a selected segment.
    public var activeContent: Color?
    public var activeBorder: Color?
    public var inactiveContainer: Color?
    public var inactiveContent: Color?
    public var inactiveBorder: Color?
    public var disabledActiveContainer: Color?
    public var disabledActiveContent: Color?
    public var disabledActiveBorder: Color?
    public var disabledInactiveContainer: Color?
    public var disabledInactiveContent: Color?
    public var disabledInactiveBorder: Color?

    public init(
        activeContainer: Color? = nil,
        activeContent: Color? = nil,
        activeBorder: Color? = nil,
        inactiveContainer: Color? = nil,
        inactiveContent: Color? = nil,
        inactiveBorder: Color? = nil,
        disabledActiveContainer: Color? = nil,
        disabledActiveContent: Color? = nil,
        disabledActiveBorder: Color? = nil,
        disabledInactiveContainer: Color? = nil,
        disabledInactiveContent: Color? = nil,
        disabledInactiveBorder: Color? = nil
    ) {
        self.activeContainer = activeContainer
        self.activeContent = activeContent
        self.activeBorder = activeBorder
        self.inactiveContainer = inactiveContainer
        self.inactiveContent = inactiveContent
        self.inactiveBorder = inactiveBorder
        self.disabledActiveContainer = disabledActiveContainer
        self.disabledActiveContent = disabledActiveContent
        self.disabledActiveBorder = disabledActiveBorder
        self.disabledInactiveContainer = disabledInactiveContainer
        self.disabledInactiveContent = disabledInactiveContent
        self.disabledInactiveBorder = disabledInactiveBorder
    }

    /// `SegmentedButtonDefaults.colors`.
    func palette(in theme: ExpressiveColors, isEnabled: Bool, isSelected: Bool) -> ExpressiveButtonPalette {
        // `DisabledOutlineOpacity`. The role stays `outline`: only the label goes over to `onSurface`.
        let disabledBorder = theme.outline.opacity(0.12)
        let disabledContent = theme.onSurface.opacity(ExpressiveStateOpacity.disabledContent)
        switch (isEnabled, isSelected) {
        case (true, true):
            return ExpressiveButtonPalette(
                container: activeContainer ?? theme.secondaryContainer,
                content: activeContent ?? theme.onSecondaryContainer,
                border: activeBorder ?? theme.outline
            )
        case (true, false):
            return ExpressiveButtonPalette(
                container: inactiveContainer ?? .clear,
                content: inactiveContent ?? theme.onSurface,
                border: inactiveBorder ?? theme.outline
            )
        case (false, true):
            // A disabled choice is still the choice, so it keeps its fill.
            return ExpressiveButtonPalette(
                container: disabledActiveContainer ?? theme.secondaryContainer,
                content: disabledActiveContent ?? disabledContent,
                border: disabledActiveBorder ?? disabledBorder
            )
        case (false, false):
            return ExpressiveButtonPalette(
                container: disabledInactiveContainer ?? .clear,
                content: disabledInactiveContent ?? disabledContent,
                border: disabledInactiveBorder ?? disabledBorder
            )
        }
    }
}

// MARK: - A segment

/// What every segment of a row has in common.
struct ExpressiveSegmentLook {
    let colors: ExpressiveSegmentedButtonColors
    let borderWidth: CGFloat
    let contentPadding: EdgeInsets

    /// `OutlinedSegmentedButtonTokens.IconSize`.
    static let iconSize: CGFloat = 18
    /// `SegmentedButtonDefaults.IconSpacing`.
    static let iconSpacing: CGFloat = 8

    init(colors: ExpressiveSegmentedButtonColors, borderWidth: CGFloat, contentPadding: EdgeInsets?) {
        self.colors = colors
        self.borderWidth = max(borderWidth, 0)
        self.contentPadding = contentPadding ?? EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
    }

    /// `SegmentedButtonDefaults.baseShape`, which is full, but never so round that it would cut into a
    /// label of several lines.
    func base(_ shape: ExpressiveCornerShape?) -> ExpressiveCornerShape {
        if let shape { return shape }
        var full = ExpressiveCornerShape(.full)
        let (side, top) = (contentPadding.leading, contentPadding.top)
        full.maximumRadius = side + top + (2 * side * top).squareRoot()
        return full
    }
}

extension ExpressiveCornerShape {
    /// The part of this shape that one of `count` segments in a row has. `SegmentedButtonDefaults.itemShape`.
    func segment(_ index: Int, of count: Int) -> ExpressiveCornerShape {
        var shape = self
        if index > 0 { (shape.topLeading, shape.bottomLeading) = (.none, .none) }
        if index < count - 1 { (shape.topTrailing, shape.bottomTrailing) = (.none, .none) }
        return shape
    }
}

private struct ExpressiveSegment<Value: Hashable>: View {
    /// Presses and focus. `interactionCountAsState`.
    @State private var interactions = 0

    let selection: ExpressiveGroupSelection<Value>
    let option: ExpressiveSegmentedButtonOption<Value>
    let look: ExpressiveSegmentLook
    let shape: ExpressiveCornerShape
    let touchHeight: CGFloat

    var body: some View {
        let isSelected = selection.contains(option.value)
        ExpressiveGroupChoice(selection: selection, value: option.value) {
            if let label = option.slots.label { label } else { Text(option.label) }
        } draw: { label, isPressed in
            ExpressiveSegmentContainer(
                look: look, shape: shape,
                restingIcon: option.restingIconView, selectedIcon: option.selectedIconView,
                label: label, isSelected: isSelected, isPressed: isPressed
            )
            .modifier(ExpressiveSegmentInteractionCounter(isPressed: isPressed, count: $interactions))
            .expressiveTouchHeight(touchHeight)
        }
        // The row reserves the 48, once for all of them.
        .expressiveMinimumInteractiveSize(0)
        // A selected segment draws over its neighbours, so that its border is the one on the shared line.
        // So does one that is pressed or has the focus. `CheckedZIndexFactor`.
        .zIndex(Double(interactions) + (isSelected ? 5 : 0))
    }
}

private struct ExpressiveSegmentInteractionCounter: ViewModifier {
    @Environment(\.isFocused) private var isFocused

    let isPressed: Bool
    @Binding var count: Int

    func body(content: Content) -> some View {
        content.onChange(of: (isPressed ? 1 : 0) + (isFocused ? 1 : 0)) { count = $0 }
    }
}

private struct ExpressiveSegmentContainer: View {
    @Environment(\.expressiveColors) private var theme
    @Environment(\.isEnabled) private var isEnabled

    let look: ExpressiveSegmentLook
    let shape: ExpressiveCornerShape
    let restingIcon: AnyView?
    let selectedIcon: AnyView?
    let label: AnyView
    let isSelected: Bool
    let isPressed: Bool

    var body: some View {
        ExpressiveSegmentContent(
            restingIcon: restingIcon, selectedIcon: selectedIcon, label: label, isSelected: isSelected
        )
        .padding(look.contentPadding)
        // The row decides how wide a segment is, and gives the short ones the height of the tallest.
        .frame(maxWidth: .infinity, minHeight: ExpressiveButtonStyle.Size.small.height, maxHeight: .infinity)
        .modifier(
            ExpressiveButtonContainer(
                shape: shape,
                palette: look.colors.palette(in: theme, isEnabled: isEnabled, isSelected: isSelected),
                borderWidth: look.borderWidth,
                isPressed: isPressed,
                isOn: isSelected,
                // The shape is the same in every state.
                morph: \.defaultEffects
            )
        )
    }
}

/// The icon and the label. `SegmentedButtonContentMeasurePolicy`: there is always room for an icon, so a
/// segment is as wide selected as not, and the label stands in the middle of it while there is none.
private struct ExpressiveSegmentContent: View {
    @Environment(\.expressiveMotion) private var motion

    let restingIcon: AnyView?
    let selectedIcon: AnyView?
    let label: AnyView
    let isSelected: Bool

    var body: some View {
        let hasIcon = isSelected ? (selectedIcon ?? restingIcon) != nil : restingIcon != nil
        ExpressiveSegmentContentLayout(iconShare: hasIcon ? 1 : 0) {
            ExpressiveSegmentIcon(resting: restingIcon, selected: selectedIcon, isSelected: isSelected)
                .accessibilityHidden(true)
            label
                .expressiveSlotTextStyle(\.labelLarge)
                .multilineTextAlignment(.leading)
        }
        .animation(motion.fastSpatial, value: hasIcon)
    }
}

/// `SegmentedButtonDefaults.Icon`.
private struct ExpressiveSegmentIcon: View {
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.layoutDirection) private var layoutDirection

    let resting: AnyView?
    let selected: AnyView?
    let isSelected: Bool

    var body: some View {
        ZStack {
            if let resting, let selected {
                // `Crossfade`.
                resting
                    .opacity(isSelected ? 0 : 1)
                    .animation(motion.defaultEffects, value: isSelected)
                selected
                    .opacity(isSelected ? 1 : 0)
                    .animation(motion.defaultEffects, value: isSelected)
            } else if let selected {
                // `fadeIn() + scaleIn()` out of the corner at the bottom, away from the label, and
                // `ExitTransition.None`.
                selected
                    .scaleEffect(
                        isSelected ? 1 : 0.001,
                        anchor: UnitPoint(x: layoutDirection == .rightToLeft ? 1 : 0, y: 1)
                    )
                    .animation(isSelected ? motion.fastSpatial : nil, value: isSelected)
                    .opacity(isSelected ? 1 : 0)
                    .animation(isSelected ? motion.defaultEffects : nil, value: isSelected)
            } else {
                resting
            }
        }
    }
}

private struct ExpressiveSegmentSymbol: View {
    let name: String

    var body: some View { Image(systemName: name).expressiveIconSize(ExpressiveSegmentLook.iconSize) }
}

// MARK: - Layouts

/// An icon and a label. `iconShare` is 1 with an icon and 0 without, and on its way in between.
struct ExpressiveSegmentContentLayout: Layout {
    var iconShare: CGFloat

    var animatableData: CGFloat {
        get { iconShare }
        set { iconShare = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.count == 2 else { return .zero }
        let icon = iconSpace(subviews)
        let label = subviews[1].sizeThatFits(labelProposal(proposal, icon: icon))
        // An icon taller than the label goes over the padding, and does not make the segment taller.
        return CGSize(width: icon + label.width, height: label.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else { return }
        let icon = iconSpace(subviews)
        subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading, proposal: .unspecified)
        subviews[1].place(
            at: CGPoint(x: bounds.minX + Self.labelOffset(icon: icon, share: iconShare), y: bounds.midY),
            anchor: .leading, proposal: labelProposal(proposal, icon: icon)
        )
    }

    static func labelOffset(icon: CGFloat, share: CGFloat) -> CGFloat { icon * (1 + share) / 2 }

    /// The icon and the gap after it.
    private func iconSpace(_ subviews: Subviews) -> CGFloat {
        max(subviews[0].sizeThatFits(.unspecified).width, ExpressiveSegmentLook.iconSize) + ExpressiveSegmentLook.iconSpacing
    }

    private func labelProposal(_ proposal: ProposedViewSize, icon: CGFloat) -> ProposedViewSize {
        ProposedViewSize(width: proposal.width.map { max($0 - icon, 0) }, height: nil)
    }
}

/// Segments of equal width, each lying over the last by the width of the border.
struct ExpressiveSegmentedRow: Layout {
    let overlap: CGFloat
    let fillsWidth: Bool
    /// What the row takes up at the least. The segments are in the middle of it.
    let minimumHeight: CGFloat
    let pixel: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let frames = frames(in: proposal.width, subviews)
        guard let last = frames.last else { return .zero }
        return CGSize(width: last.maxX, height: max(height(of: subviews, frames), minimumHeight))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames = frames(in: proposal.width, subviews)
        let height = height(of: subviews, frames)
        for (subview, frame) in zip(subviews, frames) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.midY - height / 2),
                proposal: ProposedViewSize(width: frame.width, height: height)
            )
        }
    }

    private func frames(in available: CGFloat?, _ subviews: Subviews) -> [CGRect] {
        Self.frames(
            count: subviews.count,
            widest: subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0,
            overlap: overlap, fillsWidth: fillsWidth, available: available, pixel: pixel
        )
    }

    private func height(of subviews: Subviews, _ frames: [CGRect]) -> CGFloat {
        zip(subviews, frames).map { $0.sizeThatFits(ProposedViewSize(width: $1.width, height: nil)).height }.max() ?? 0
    }

    /// `width(IntrinsicSize.Min)` around segments with a weight of 1 each: as many times the widest as
    /// there are segments, but no more than there is.
    static func frames(
        count: Int, widest: CGFloat, overlap: CGFloat, fillsWidth: Bool, available: CGFloat?, pixel: CGFloat
    ) -> [CGRect] {
        guard count > 0 else { return [] }
        func snap(_ value: CGFloat) -> CGFloat { pixel > 0 ? (value / pixel).rounded() * pixel : value }
        let shared = overlap * CGFloat(count - 1)
        // Up to a whole pixel, or the widest label would be a fraction short.
        let widest = pixel > 0 ? (widest / pixel - 0.01).rounded(.up) * pixel : widest
        let ideal = max(widest, ExpressiveButtonStyle.minimumWidth) * CGFloat(count) - shared
        var total = ideal
        if let available, available.isFinite { total = fillsWidth ? max(available, 0) : min(ideal, max(available, 0)) }
        // From one shared line to the next, on whole pixels, so that a row of thirds has no seam.
        let step = (total - overlap) / CGFloat(count)
        return (0..<count).map { index in
            let (start, end) = (snap(CGFloat(index) * step), snap(CGFloat(index + 1) * step))
            return CGRect(x: start, y: 0, width: max(end - start + overlap, 0), height: 0)
        }
    }
}
