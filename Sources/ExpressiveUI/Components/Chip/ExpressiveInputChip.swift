import SwiftUI

/// Material 3's input chip: something the reader typed or picked, kept as one piece. A person in a
/// *To* field, a tag.
///
/// ```swift
/// ExpressiveInputChip("Ada Lovelace", onRemove: { remove(ada) }) {
///     Image("ada").resizable()
/// }
/// ```
///
/// Give it `isSelected` to make a tap select it, or an `action` to make a tap do something else.
public struct ExpressiveInputChip<ChipLabel: View, Avatar: View, LeadingIcon: View, TrailingIcon: View>: View {
    @Environment(\.isEnabled) private var isEnabled

    private let isSelected: Binding<Bool>?
    private let shapes: ExpressiveChipShapes
    private let options: ExpressiveChipOptions
    private let onRemove: (() -> Void)?
    private let removeLabel: LocalizedStringKey
    private let action: (() -> Void)?
    private let label: ChipLabel
    private let avatar: Avatar
    private let leadingIcon: LeadingIcon
    private let trailingIcon: TrailingIcon

    /// An input chip around a label, a picture and icons of your own.
    ///
    /// - Parameters:
    ///   - isSelected: Left out, the chip is a button and is not read out as something with a state.
    ///   - shapes: ``ExpressiveChipShapes/morphing`` is the expressive chip.
    ///   - outlineWidth: `UnselectedOutlineWidth` is 1.
    ///   - spacing: The gap on each side of the label. 8, or 4 beside an icon on a morphing chip.
    ///   - contentPadding: 8 at an end with an icon, and 4 at one with an avatar or nothing.
    ///   - isDragged: Set while your own gesture is moving the chip, to lift it and tint it.
    ///   - action: What a tap does, in place of changing `isSelected`.
    ///   - onRemove: Draws a cross at the end of the chip, or whatever is in `trailingIcon`, as a
    ///     button of its own.
    ///   - removeLabel: What VoiceOver calls that button.
    ///   - avatar: A 24pt picture, clipped to a circle. It is drawn instead of `leadingIcon`.
    public init(
        isSelected: Binding<Bool>? = nil,
        shapes: ExpressiveChipShapes = .fixed(),
        colors: ExpressiveChipColors = ExpressiveChipColors(),
        elevation: ExpressiveStateElevation? = nil,
        outlineWidth: CGFloat = 1,
        spacing: CGFloat? = nil,
        contentPadding: EdgeInsets? = nil,
        isDragged: Bool = false,
        action: (() -> Void)? = nil,
        onRemove: (() -> Void)? = nil,
        removeLabel: LocalizedStringKey = "Remove",
        @ViewBuilder label: () -> ChipLabel,
        @ViewBuilder avatar: () -> Avatar = { EmptyView() },
        @ViewBuilder leadingIcon: () -> LeadingIcon = { EmptyView() },
        @ViewBuilder trailingIcon: () -> TrailingIcon = { EmptyView() }
    ) {
        self.isSelected = isSelected
        self.shapes = shapes
        options = ExpressiveChipOptions(
            colors: colors, elevation: elevation, outlineWidth: outlineWidth,
            spacing: spacing, contentPadding: contentPadding, isDragged: isDragged
        )
        self.onRemove = onRemove
        self.removeLabel = removeLabel
        self.action = action
        self.label = label()
        self.avatar = avatar()
        self.leadingIcon = leadingIcon()
        self.trailingIcon = trailingIcon()
    }

    private var hasAvatar: Bool { !avatar.isEmptySlot }
    private var hasTrailingIcon: Bool { onRemove != nil || !trailingIcon.isEmptySlot }

    public var body: some View {
        let hasLeadingIcon = !leadingIcon.isEmptySlot
        // With neither, the slot may be on its way shut, and it shuts from the size it was.
        let leadingIsAvatar = hasAvatar || (!hasLeadingIcon && Avatar.self != EmptyView.self)

        ExpressiveChipBody(
            kind: .input, variant: .flat, isSelected: isSelected?.wrappedValue,
            hasLeading: hasAvatar || hasLeadingIcon, hasTrailing: hasTrailingIcon,
            shapes: shapes, options: options,
            padding: ExpressiveChipMetrics.inputPadding(
                hasAvatar: hasAvatar, hasLeadingIcon: hasLeadingIcon, hasTrailingIcon: hasTrailingIcon
            ),
            leadingSize: leadingIsAvatar ? ExpressiveChipMetrics.avatarSize : ExpressiveChipMetrics.iconSize,
            leadingIsAvatar: leadingIsAvatar,
            remove: onRemove.map { ExpressiveChipRemoval(label: removeLabel, action: $0) },
            action: action ?? { isSelected?.wrappedValue.toggle() },
            label: label, leading: leading, trailing: trailing
        )
    }

    @ViewBuilder
    private var leading: some View {
        if hasAvatar {
            avatar
                .frame(width: ExpressiveChipMetrics.avatarSize, height: ExpressiveChipMetrics.avatarSize)
                .clipShape(Circle())
                // `DisabledAvatarOpacity`. A picture has no disabled colour of its own.
                .opacity(isEnabled ? 1 : 0.38)
        } else {
            leadingIcon
        }
    }

    @ViewBuilder
    private var trailing: some View {
        if onRemove == nil {
            trailingIcon
        } else {
            // The button over it speaks for it.
            Group {
                if trailingIcon.isEmptySlot { Image(systemName: "xmark") } else { trailingIcon }
            }
            .accessibilityHidden(true)
        }
    }
}

public extension ExpressiveInputChip
where ChipLabel == Text, LeadingIcon == ExpressiveChipIcon?, TrailingIcon == ExpressiveChipIcon? {
    /// An input chip with a picture. The other parameters are those of the one above.
    init(
        _ title: LocalizedStringKey,
        trailingSystemImage: String? = nil,
        isSelected: Binding<Bool>? = nil,
        shapes: ExpressiveChipShapes = .fixed(),
        colors: ExpressiveChipColors = ExpressiveChipColors(),
        elevation: ExpressiveStateElevation? = nil,
        action: (() -> Void)? = nil,
        onRemove: (() -> Void)? = nil,
        removeLabel: LocalizedStringKey = "Remove",
        @ViewBuilder avatar: () -> Avatar
    ) {
        self.init(
            isSelected: isSelected, shapes: shapes, colors: colors, elevation: elevation,
            action: action, onRemove: onRemove, removeLabel: removeLabel,
            label: { Text(title) },
            avatar: avatar,
            leadingIcon: { nil as ExpressiveChipIcon? },
            trailingIcon: { trailingSystemImage.map(ExpressiveChipIcon.init) }
        )
    }
}

public extension ExpressiveInputChip
where ChipLabel == Text, Avatar == EmptyView, LeadingIcon == ExpressiveChipIcon?, TrailingIcon == ExpressiveChipIcon? {
    /// An input chip with an icon, or with nothing but its label.
    init(
        _ title: LocalizedStringKey,
        systemImage: String? = nil,
        trailingSystemImage: String? = nil,
        isSelected: Binding<Bool>? = nil,
        shapes: ExpressiveChipShapes = .fixed(),
        colors: ExpressiveChipColors = ExpressiveChipColors(),
        elevation: ExpressiveStateElevation? = nil,
        action: (() -> Void)? = nil,
        onRemove: (() -> Void)? = nil,
        removeLabel: LocalizedStringKey = "Remove"
    ) {
        self.init(
            isSelected: isSelected, shapes: shapes, colors: colors, elevation: elevation,
            action: action, onRemove: onRemove, removeLabel: removeLabel,
            label: { Text(title) },
            leadingIcon: { systemImage.map(ExpressiveChipIcon.init) },
            trailingIcon: { trailingSystemImage.map(ExpressiveChipIcon.init) }
        )
    }
}
