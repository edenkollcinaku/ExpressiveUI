import SwiftUI

/// Whether a chip is drawn as an outline on the page or as a surface above it.
public enum ExpressiveChipVariant: Sendable {
    case flat
    /// For a chip over a picture, or anything else an outline would be lost on.
    case elevated
}

/// Colours to use in place of the theme's. Nil is the theme's.
///
/// Compose has one of these for the chips that can be selected and a shorter one for those that
/// cannot. Here an assist and a suggestion chip leave the selected half unread.
public struct ExpressiveChipColors: Equatable, Sendable {
    public var container: Color?
    public var label: Color?
    public var leadingIcon: Color?
    public var trailingIcon: Color?
    /// Set on an elevated chip, this gives it an outline too.
    public var outline: Color?

    public var selectedContainer: Color?
    public var selectedLabel: Color?
    public var selectedLeadingIcon: Color?
    public var selectedTrailingIcon: Color?
    /// A selected chip has no outline until this is set.
    public var selectedOutline: Color?

    public var disabledContainer: Color?
    public var disabledSelectedContainer: Color?
    public var disabledLabel: Color?
    public var disabledLeadingIcon: Color?
    public var disabledTrailingIcon: Color?
    public var disabledOutline: Color?
    public var disabledSelectedOutline: Color?

    public init(
        container: Color? = nil,
        label: Color? = nil,
        leadingIcon: Color? = nil,
        trailingIcon: Color? = nil,
        outline: Color? = nil,
        selectedContainer: Color? = nil,
        selectedLabel: Color? = nil,
        selectedLeadingIcon: Color? = nil,
        selectedTrailingIcon: Color? = nil,
        selectedOutline: Color? = nil,
        disabledContainer: Color? = nil,
        disabledSelectedContainer: Color? = nil,
        disabledLabel: Color? = nil,
        disabledLeadingIcon: Color? = nil,
        disabledTrailingIcon: Color? = nil,
        disabledOutline: Color? = nil,
        disabledSelectedOutline: Color? = nil
    ) {
        self.container = container
        self.label = label
        self.leadingIcon = leadingIcon
        self.trailingIcon = trailingIcon
        self.outline = outline
        self.selectedContainer = selectedContainer
        self.selectedLabel = selectedLabel
        self.selectedLeadingIcon = selectedLeadingIcon
        self.selectedTrailingIcon = selectedTrailingIcon
        self.selectedOutline = selectedOutline
        self.disabledContainer = disabledContainer
        self.disabledSelectedContainer = disabledSelectedContainer
        self.disabledLabel = disabledLabel
        self.disabledLeadingIcon = disabledLeadingIcon
        self.disabledTrailingIcon = disabledTrailingIcon
        self.disabledOutline = disabledOutline
        self.disabledSelectedOutline = disabledSelectedOutline
    }
}

/// The corners a filter or an input chip has in each state.
///
/// ```swift
/// ExpressiveFilterChip("Vegetarian", isSelected: $vegetarian, shapes: .morphing)
/// ```
///
/// Compose has two of each of those chips. The older one keeps its corners, and is still the
/// default. The expressive one takes a `ChipShapes`, moves between the three on a spring, and sits
/// its icons closer to the label; ``morphing`` is that one.
public struct ExpressiveChipShapes: Equatable, Sendable {
    /// Nil is the theme's.
    var resting: ExpressiveCornerShape?
    var selected: ExpressiveCornerShape?
    var pressed: ExpressiveCornerShape?
    var isMorphing: Bool

    /// One shape in every state. `small` on the corner scale unless you say otherwise.
    public static func fixed(_ shape: ExpressiveCornerShape? = nil) -> ExpressiveChipShapes {
        ExpressiveChipShapes(resting: shape, selected: shape, pressed: shape, isMorphing: false)
    }

    /// `medium` at rest, `small` under a finger, and a full pill once selected.
    public static let morphing = ExpressiveChipShapes(isMorphing: true)

    /// The expressive chip with corners of your own. One left out is ``morphing``'s.
    public static func morphing(
        resting: ExpressiveCornerShape? = nil,
        selected: ExpressiveCornerShape? = nil,
        pressed: ExpressiveCornerShape? = nil
    ) -> ExpressiveChipShapes {
        ExpressiveChipShapes(resting: resting, selected: selected, pressed: pressed, isMorphing: true)
    }

    /// `shapeByInteraction`, over `ChipsTokens`' three shapes.
    func shape(isSelected: Bool, isPressed: Bool, corners: ExpressiveCornerScale) -> ExpressiveCornerShape {
        guard isMorphing else { return resting ?? ExpressiveCornerShape(corners.small) }
        if isPressed { return pressed ?? ExpressiveCornerShape(corners.small) }
        if isSelected { return selected ?? ExpressiveCornerShape(.full) }
        return resting ?? ExpressiveCornerShape(corners.medium)
    }
}

enum ExpressiveChipKind {
    case assist, filter, input, suggestion
}

/// Everything about a chip that depends on which chip it is and what state it is in.
struct ExpressiveChipLook {
    var surface: ExpressiveSurfacePaint
    var label: Color
    var leadingIcon: Color
    var trailingIcon: Color

    /// - Parameter isMorphing: The expressive chips' unselected leading icon is quieter:
    ///   `tonalFilterChipColors`, against `filterChipColors`.
    init(
        kind: ExpressiveChipKind,
        variant: ExpressiveChipVariant,
        colors: ExpressiveChipColors,
        theme: ExpressiveColors,
        surrounding: Color,
        isSelected: Bool = false,
        isMorphing: Bool = false,
        isEnabled: Bool = true,
        outlineWidth: CGFloat = 1
    ) {
        let container: Color
        let outline: Color?
        if isEnabled {
            if isSelected {
                container = colors.selectedContainer ?? theme.secondaryContainer
                outline = colors.selectedOutline
                label = colors.selectedLabel ?? theme.onSecondaryContainer
                leadingIcon = colors.selectedLeadingIcon
                    ?? (kind == .input ? theme.primary : theme.onSecondaryContainer)
                trailingIcon = colors.selectedTrailingIcon ?? theme.onSecondaryContainer
            } else {
                container = colors.container ?? (variant == .elevated ? theme.surfaceContainerLow : .clear)
                outline = colors.outline ?? (variant == .flat ? theme.outlineVariant : nil)
                label = colors.label ?? (kind == .assist ? theme.onSurface : theme.onSurfaceVariant)
                leadingIcon = colors.leadingIcon
                    ?? (kind == .input || isMorphing ? theme.onSurfaceVariant : theme.primary)
                trailingIcon = colors.trailingIcon ?? (kind == .assist ? theme.primary : theme.onSurfaceVariant)
            }
        } else {
            // 12% and not the 10% most disabled containers have: `FlatDisabledSelectedContainerOpacity`.
            let faint = theme.onSurface.opacity(0.12)
            let content = theme.onSurface.opacity(ExpressiveStateOpacity.disabledContent)
            if isSelected {
                container = colors.disabledSelectedContainer ?? faint
                outline = colors.disabledSelectedOutline
            } else {
                container = colors.disabledContainer ?? (variant == .elevated ? faint : .clear)
                outline = colors.disabledOutline
                    ?? (variant == .flat || colors.outline != nil ? faint : nil)
            }
            label = colors.disabledLabel ?? content
            leadingIcon = colors.disabledLeadingIcon ?? content
            trailingIcon = colors.disabledTrailingIcon ?? content
        }
        surface = ExpressiveSurfacePaint(
            container: [container],
            // A chip's ripple is not its label's colour. `Surface` is given only the container and
            // works the content's colour out from that.
            content: theme.contentColor(for: container) ?? surrounding,
            outline: outline.map { [$0] } ?? [],
            outlineWidth: outlineWidth
        )
    }
}

extension ExpressiveChipVariant {
    /// The four chips' `Defaults` agree on everything but the hover of a flat filter chip.
    func elevation(of kind: ExpressiveChipKind) -> ExpressiveStateElevation {
        switch self {
        case .flat:
            return ExpressiveStateElevation(
                .level0, hovered: kind == .filter ? .level1 : .level0, dragged: .level4
            )
        case .elevated:
            return ExpressiveStateElevation(.level1, hovered: .level2, dragged: .level4, disabled: .level0)
        }
    }
}
