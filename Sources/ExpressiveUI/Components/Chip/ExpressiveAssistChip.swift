import SwiftUI

/// Material 3's assist chip: a smart or automated action that can span several apps, such as
/// adding an event to the calendar from a message.
///
/// ```swift
/// ExpressiveAssistChip("Add to calendar", systemImage: "calendar") { addEvent() }
/// ```
public struct ExpressiveAssistChip<ChipLabel: View, LeadingIcon: View, TrailingIcon: View>: View {
    private let variant: ExpressiveChipVariant
    private let shape: ExpressiveCornerShape?
    private let options: ExpressiveChipOptions
    private let action: () -> Void
    private let label: ChipLabel
    private let leadingIcon: LeadingIcon
    private let trailingIcon: TrailingIcon

    /// An assist chip around a label and icons of your own. Icons are drawn in an 18pt box and in
    /// the chip's icon colour; hide one that only repeats the label from VoiceOver.
    ///
    /// - Parameters:
    ///   - shape: `small` on the corner scale unless you say otherwise.
    ///   - outlineWidth: `FlatOutlineWidth` is 1.
    ///   - spacing: The gap on each side of the label, 8 unless you say otherwise. It is there with
    ///     no icon as well, added to the padding.
    ///   - contentPadding: 8 at each end.
    ///   - isDragged: Set while your own gesture is moving the chip, to lift it and tint it.
    public init(
        _ variant: ExpressiveChipVariant = .flat,
        shape: ExpressiveCornerShape? = nil,
        colors: ExpressiveChipColors = ExpressiveChipColors(),
        elevation: ExpressiveStateElevation? = nil,
        outlineWidth: CGFloat = 1,
        spacing: CGFloat? = nil,
        contentPadding: EdgeInsets? = nil,
        isDragged: Bool = false,
        action: @escaping () -> Void,
        @ViewBuilder label: () -> ChipLabel,
        @ViewBuilder leadingIcon: () -> LeadingIcon = { EmptyView() },
        @ViewBuilder trailingIcon: () -> TrailingIcon = { EmptyView() }
    ) {
        self.variant = variant
        self.shape = shape
        options = ExpressiveChipOptions(
            colors: colors, elevation: elevation, outlineWidth: outlineWidth,
            spacing: spacing, contentPadding: contentPadding, isDragged: isDragged
        )
        self.action = action
        self.label = label()
        self.leadingIcon = leadingIcon()
        self.trailingIcon = trailingIcon()
    }

    public var body: some View {
        ExpressiveChipBody(
            kind: .assist, variant: variant,
            hasLeading: !leadingIcon.isEmptySlot, hasTrailing: !trailingIcon.isEmptySlot,
            shapes: .fixed(shape), options: options,
            action: action, label: label, leading: leadingIcon, trailing: trailingIcon
        )
    }
}

public extension ExpressiveAssistChip
where ChipLabel == Text, LeadingIcon == ExpressiveChipIcon?, TrailingIcon == ExpressiveChipIcon? {
    init(
        _ title: LocalizedStringKey,
        systemImage: String? = nil,
        trailingSystemImage: String? = nil,
        variant: ExpressiveChipVariant = .flat,
        shape: ExpressiveCornerShape? = nil,
        colors: ExpressiveChipColors = ExpressiveChipColors(),
        elevation: ExpressiveStateElevation? = nil,
        action: @escaping () -> Void
    ) {
        self.init(
            variant, shape: shape, colors: colors, elevation: elevation, action: action,
            label: { Text(title) },
            leadingIcon: { systemImage.map(ExpressiveChipIcon.init) },
            trailingIcon: { trailingSystemImage.map(ExpressiveChipIcon.init) }
        )
    }
}
