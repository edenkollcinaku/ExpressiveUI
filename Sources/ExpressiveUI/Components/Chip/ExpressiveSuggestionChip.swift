import SwiftUI

/// Material 3's suggestion chip: something the reader may want to say or do next, put there by the
/// app. A reply, a search.
///
/// ```swift
/// ExpressiveSuggestionChip("Sounds good") { reply("Sounds good") }
/// ```
public struct ExpressiveSuggestionChip<ChipLabel: View, Icon: View>: View {
    private let variant: ExpressiveChipVariant
    private let shape: ExpressiveCornerShape?
    private let options: ExpressiveChipOptions
    private let action: () -> Void
    private let label: ChipLabel
    private let icon: Icon

    /// A suggestion chip around a label and an icon of your own. It has no trailing icon. The
    /// parameters are ``ExpressiveAssistChip``'s.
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
        @ViewBuilder icon: () -> Icon = { EmptyView() }
    ) {
        self.variant = variant
        self.shape = shape
        options = ExpressiveChipOptions(
            colors: colors, elevation: elevation, outlineWidth: outlineWidth,
            spacing: spacing, contentPadding: contentPadding, isDragged: isDragged
        )
        self.action = action
        self.label = label()
        self.icon = icon()
    }

    public var body: some View {
        ExpressiveChipBody(
            kind: .suggestion, variant: variant,
            hasLeading: !icon.isEmptySlot, hasTrailing: false,
            shapes: .fixed(shape), options: options,
            action: action, label: label, leading: icon, trailing: EmptyView()
        )
    }
}

public extension ExpressiveSuggestionChip where ChipLabel == Text, Icon == ExpressiveChipIcon? {
    init(
        _ title: LocalizedStringKey,
        systemImage: String? = nil,
        variant: ExpressiveChipVariant = .flat,
        shape: ExpressiveCornerShape? = nil,
        colors: ExpressiveChipColors = ExpressiveChipColors(),
        elevation: ExpressiveStateElevation? = nil,
        action: @escaping () -> Void
    ) {
        self.init(
            variant, shape: shape, colors: colors, elevation: elevation, action: action,
            label: { Text(title) },
            icon: { systemImage.map(ExpressiveChipIcon.init) }
        )
    }
}
