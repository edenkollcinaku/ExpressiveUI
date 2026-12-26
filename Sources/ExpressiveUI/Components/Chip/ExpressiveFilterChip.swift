import SwiftUI

/// Material 3's filter chip: a tag that narrows what is on the screen, on or off.
///
/// ```swift
/// ExpressiveFilterChip("Vegetarian", selectedSystemImage: "checkmark", isSelected: $vegetarian)
/// ```
///
/// The colours change at once and the check slides in, taking whatever stands beside the chip along
/// with it. That is Compose's split, and it is why nothing here fades from one state to the other.
public struct ExpressiveFilterChip<ChipLabel: View, LeadingIcon: View, TrailingIcon: View>: View {
    private let variant: ExpressiveChipVariant
    @Binding private var isSelected: Bool
    private let shapes: ExpressiveChipShapes
    private let options: ExpressiveChipOptions
    private let label: ChipLabel
    private let leadingIcon: LeadingIcon
    private let trailingIcon: TrailingIcon

    /// A filter chip around a label and icons of your own. Draw an icon only some of the time by
    /// writing an `if` in its slot, and it will slide:
    ///
    /// ```swift
    /// ExpressiveFilterChip(isSelected: $isOn) {
    ///     Text("Vegetarian")
    /// } leadingIcon: {
    ///     if isOn { Image(systemName: "checkmark").accessibilityHidden(true) }
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - shapes: ``ExpressiveChipShapes/morphing`` is the expressive chip.
    ///   - outlineWidth: `FlatUnselectedOutlineWidth` is 1.
    ///   - spacing: The gap on each side of the label. 8, or 4 beside an icon on a morphing chip.
    ///     It is there with no icon as well, added to the padding.
    ///   - contentPadding: 8 at each end.
    ///   - isDragged: Set while your own gesture is moving the chip, to lift it and tint it.
    public init(
        _ variant: ExpressiveChipVariant = .flat,
        isSelected: Binding<Bool>,
        shapes: ExpressiveChipShapes = .fixed(),
        colors: ExpressiveChipColors = ExpressiveChipColors(),
        elevation: ExpressiveStateElevation? = nil,
        outlineWidth: CGFloat = 1,
        spacing: CGFloat? = nil,
        contentPadding: EdgeInsets? = nil,
        isDragged: Bool = false,
        @ViewBuilder label: () -> ChipLabel,
        @ViewBuilder leadingIcon: () -> LeadingIcon = { EmptyView() },
        @ViewBuilder trailingIcon: () -> TrailingIcon = { EmptyView() }
    ) {
        self.variant = variant
        _isSelected = isSelected
        self.shapes = shapes
        options = ExpressiveChipOptions(
            colors: colors, elevation: elevation, outlineWidth: outlineWidth,
            spacing: spacing, contentPadding: contentPadding, isDragged: isDragged
        )
        self.label = label()
        self.leadingIcon = leadingIcon()
        self.trailingIcon = trailingIcon()
    }

    public var body: some View {
        ExpressiveChipBody(
            kind: .filter, variant: variant, isSelected: isSelected,
            hasLeading: !leadingIcon.isEmptySlot, hasTrailing: !trailingIcon.isEmptySlot,
            shapes: shapes, options: options,
            action: { isSelected.toggle() },
            label: label, leading: leadingIcon, trailing: trailingIcon
        )
    }
}

public extension ExpressiveFilterChip
where ChipLabel == Text, LeadingIcon == ExpressiveChipIcon?, TrailingIcon == ExpressiveChipIcon? {
    /// - Parameters:
    ///   - systemImage: The icon while the chip is off.
    ///   - selectedSystemImage: The icon while it is on, usually `"checkmark"`. Leave it out to keep
    ///     `systemImage` in both states.
    init(
        _ title: LocalizedStringKey,
        systemImage: String? = nil,
        selectedSystemImage: String? = nil,
        trailingSystemImage: String? = nil,
        isSelected: Binding<Bool>,
        variant: ExpressiveChipVariant = .flat,
        shapes: ExpressiveChipShapes = .fixed(),
        colors: ExpressiveChipColors = ExpressiveChipColors(),
        elevation: ExpressiveStateElevation? = nil
    ) {
        let leading = isSelected.wrappedValue ? selectedSystemImage ?? systemImage : systemImage
        self.init(
            variant, isSelected: isSelected, shapes: shapes, colors: colors, elevation: elevation,
            label: { Text(title) },
            leadingIcon: { leading.map(ExpressiveChipIcon.init) },
            trailingIcon: { trailingSystemImage.map(ExpressiveChipIcon.init) }
        )
    }
}
