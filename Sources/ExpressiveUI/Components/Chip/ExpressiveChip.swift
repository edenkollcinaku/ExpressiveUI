import SwiftUI

/// What the four chips have in common, which is nearly everything. Compose's private `Chip` and
/// `SelectableChip`.
struct ExpressiveChipBody<ChipLabel: View, Leading: View, Trailing: View>: View {
    @Environment(\.expressiveColors) private var theme
    @Environment(\.expressiveCorners) private var corners
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.expressiveContentColor) private var surrounding
    @Environment(\.isEnabled) private var isEnabled

    let kind: ExpressiveChipKind
    let variant: ExpressiveChipVariant
    /// Nil for a chip that is only a button.
    var isSelected: Bool?
    let hasLeading: Bool
    let hasTrailing: Bool
    let shapes: ExpressiveChipShapes
    let options: ExpressiveChipOptions
    var padding = ExpressiveChipMetrics.padding
    var leadingSize = ExpressiveChipMetrics.iconSize
    /// An avatar is drawn in the label's colour. Any other leading icon has one of its own.
    var leadingIsAvatar = false
    /// The remove button, laid over the trailing icon as a target of its own.
    var remove: ExpressiveChipRemoval?
    let action: () -> Void
    let label: ChipLabel
    let leading: Leading
    let trailing: Trailing

    private var state: ExpressiveChipState {
        ExpressiveChipState(
            isSelected: isSelected ?? false, isEnabled: isEnabled,
            hasLeading: hasLeading, hasTrailing: hasTrailing
        )
    }

    private var look: ExpressiveChipLook {
        ExpressiveChipLook(
            kind: kind, variant: variant, colors: options.colors, theme: theme, surrounding: surrounding,
            isSelected: isSelected ?? false, isMorphing: shapes.isMorphing, isEnabled: isEnabled,
            outlineWidth: options.outlineWidth
        )
    }

    private var arrangement: ExpressiveChipArrangement {
        if let spacing = options.spacing { return ExpressiveChipArrangement(spacing: spacing) }
        guard shapes.isMorphing else { return .regular }
        return ExpressiveChipArrangement(hasLeading: hasLeading, hasTrailing: hasTrailing)
    }

    var body: some View {
        // A chip that is selected as the row is put in a new order slides there with the row.
        target.expressiveMovesAsOne()
    }

    @ViewBuilder
    private var target: some View {
        if let isSelected {
            chip
                .accessibilityRepresentation {
                    Toggle(isOn: Binding(get: { isSelected }, set: { _ in action() })) {
                        HStack { leading; label; trailing }
                    }
                }
                .overlay(alignment: .trailing) { removeButton }
        } else {
            chip
                .overlay(alignment: .trailing) { removeButton }
        }
    }

    private var chip: some View {
        Button(changingLabel: action) { row }
            .buttonStyle(
                ExpressivePressStyle { row, isPressed in
                    row
                        .expressiveSurface(
                            shapes.shape(isSelected: isSelected ?? false, isPressed: isPressed, corners: corners),
                            paint: look.surface,
                            elevation: options.elevation ?? variant.elevation(of: kind),
                            isPressed: isPressed,
                            isDragged: options.isDragged,
                            shapeAnimation: shapes.isMorphing ? motion.fastSpatial : nil
                        )
                        .expressiveInteractiveSize()
                }
            )
    }

    private var row: some View {
        ExpressiveChipRow(
            leadingShown: hasLeading ? 1 : 0,
            trailingShown: hasTrailing ? 1 : 0,
            leadingWidth: leadingSize,
            trailingWidth: ExpressiveChipMetrics.iconSize,
            arrangement: arrangement,
            padding: options.contentPadding ?? padding,
            maximumWidth: isSelected == nil ? .infinity : ExpressiveChipMetrics.maximumWidth
        ) {
            ExpressiveChipSlot(
                icon: leading, isShown: hasLeading, size: leadingSize,
                color: leadingIsAvatar ? look.label : look.leadingIcon,
                alignment: .leading, fade: fade(in: hasLeading), state: state
            )
            text
                .expressiveContentColor(look.label)
                .animation(nil, value: state)
            ExpressiveChipSlot(
                icon: trailing, isShown: hasTrailing, size: ExpressiveChipMetrics.iconSize,
                color: look.trailingIcon,
                alignment: .trailing, fade: fade(in: hasTrailing), state: state
            )
        }
        .animation(slide(open: hasLeading), value: hasLeading)
        .animation(slide(open: hasTrailing), value: hasTrailing)
    }

    /// A label that is a run of text stands on the role's lines, which tells once it wraps. One that
    /// is anything else keeps its own height, and is a row, as in Compose: the layout counts on one
    /// view here, and a slot can hold none or several.
    @ViewBuilder
    private var text: some View {
        if let text = label as? Text {
            text.expressiveTextStyle(\.labelLarge)
        } else {
            HStack(spacing: 0) { label }.expressiveFont(\.labelLarge)
        }
    }

    /// `expandSpec` and `shrinkSpec`. An icon on a chip that cannot be selected is simply there or
    /// not, from one frame to the next.
    private func slide(open: Bool) -> Animation? {
        guard isSelected != nil else { return nil }
        return open || shapes.isMorphing ? motion.fastSpatial : motion.defaultEffects
    }

    /// `fadeInSpec` and `fadeOutSpec`.
    private func fade(in isShown: Bool) -> Animation? {
        guard isSelected != nil else { return nil }
        if shapes.isMorphing { return motion.defaultEffects }
        return isShown ? motion.slowEffects : motion.fastEffects
    }

    @ViewBuilder
    private var removeButton: some View {
        if let remove {
            let padding = options.contentPadding ?? padding
            Button(action: remove.action) {
                Color.clear
                    .frame(width: ExpressiveChipMetrics.iconSize, height: ExpressiveChipMetrics.iconSize)
            }
            .buttonStyle(
                ExpressivePressStyle { icon, isPressed in
                    icon
                        .expressiveStateLayer(
                            look.trailingIcon, radius: ExpressiveChipRemoval.stateLayerRadius,
                            isPressed: isPressed, isEnabled: isEnabled
                        )
                        .padding(.leading, arrangement.trailing)
                        .padding(.trailing, padding.trailing)
                        .frame(maxHeight: .infinity)
                        .contentShape(Rectangle())
                }
            )
            .accessibilityLabel(Text(remove.label))
        }
    }
}

/// What a tap on an input chip's remove button does, and what it is called.
struct ExpressiveChipRemoval {
    let label: LocalizedStringKey
    let action: () -> Void

    /// Compose leaves what is in the trailing slot to the app and gives no size for this. It is
    /// two thirds of the icon's 18, which is what Material's own web chip has.
    static let stateLayerRadius: CGFloat = 12
}

/// The settings every chip takes and hardly any use.
struct ExpressiveChipOptions {
    var colors = ExpressiveChipColors()
    var elevation: ExpressiveStateElevation?
    var outlineWidth: CGFloat = 1
    var spacing: CGFloat?
    var contentPadding: EdgeInsets?
    var isDragged = false
}

/// An icon the chip was given by name. Compose's `Icon` with a null description: the label already
/// says what the chip is.
public struct ExpressiveChipIcon: View {
    let systemName: String

    public var body: some View {
        Image(systemName: systemName).accessibilityHidden(true)
    }
}
