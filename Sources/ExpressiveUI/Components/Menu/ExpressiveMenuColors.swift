import SwiftUI

/// What a menu is painted with. Compose's `MenuItemColors` and `SelectableMenuItemColors`, with the
/// group's `containerColor`.
///
/// Material has two sets, and anything left nil comes from the one you start from:
///
/// ```swift
/// ExpressiveMenu(groups: groups, colors: .vibrant)
/// ExpressiveMenu(groups: groups, colors: .init(selectedContainer: brand, selectedText: .white))
/// ```
///
/// Disabled wins over on: a disabled item that is on is not filled.
public struct ExpressiveMenuColors: Equatable {
    /// The surface: a group, or the whole card of an ``ExpressiveDropdownMenu``.
    public var container: Color?
    /// The label and the supporting text.
    public var text: Color?
    public var leadingIcon: Color?
    /// The trailing text and icon.
    public var trailing: Color?
    /// Behind an item that is off. Nil lets the surface show through, except in an
    /// ``ExpressiveDropdownMenu``, where a checkable or selectable item has the colour of a segmented
    /// group. Compose never fills the plain rows of that menu, and neither does this.
    public var itemContainer: Color?

    public var selectedContainer: Color?
    public var selectedText: Color?
    public var selectedLeadingIcon: Color?
    public var selectedTrailing: Color?

    public var disabledText: Color?
    public var disabledLeadingIcon: Color?
    public var disabledTrailing: Color?
    /// Behind a disabled item, on or off. Nil is as for `itemContainer`.
    public var disabledItemContainer: Color?

    var isVibrant = false

    public init(
        container: Color? = nil,
        text: Color? = nil,
        leadingIcon: Color? = nil,
        trailing: Color? = nil,
        itemContainer: Color? = nil,
        selectedContainer: Color? = nil,
        selectedText: Color? = nil,
        selectedLeadingIcon: Color? = nil,
        selectedTrailing: Color? = nil,
        disabledText: Color? = nil,
        disabledLeadingIcon: Color? = nil,
        disabledTrailing: Color? = nil,
        disabledItemContainer: Color? = nil
    ) {
        self.container = container
        self.text = text
        self.leadingIcon = leadingIcon
        self.trailing = trailing
        self.itemContainer = itemContainer
        self.selectedContainer = selectedContainer
        self.selectedText = selectedText
        self.selectedLeadingIcon = selectedLeadingIcon
        self.selectedTrailing = selectedTrailing
        self.disabledText = disabledText
        self.disabledLeadingIcon = disabledLeadingIcon
        self.disabledTrailing = disabledTrailing
        self.disabledItemContainer = disabledItemContainer
    }

    /// `StandardMenuTokens`: on a surface.
    public static let standard = ExpressiveMenuColors()

    /// `VibrantMenuTokens`: on `tertiaryContainer`, for a menu that should stand out. Material asks
    /// for it to be used sparingly.
    public static let vibrant: ExpressiveMenuColors = {
        var colors = ExpressiveMenuColors()
        colors.isVibrant = true
        return colors
    }()

    /// The surface. `baseline` is the role a surface that is not vibrant takes, since the two menus
    /// differ in it.
    func container(in scheme: ExpressiveColors, baseline: Color) -> Color {
        container ?? (isVibrant ? scheme.tertiaryContainer : baseline)
    }

    /// What is legible on the surface: a group's label, and the ripple of an item that is off.
    func content(in scheme: ExpressiveColors) -> Color {
        if let container { return scheme.contentColor(for: container) ?? text ?? scheme.onSurface }
        return isVibrant ? scheme.onTertiaryContainer : scheme.onSurface
    }

    func item(in scheme: ExpressiveColors, isEnabled: Bool, isOn: Bool) -> ExpressiveMenuItemPaint {
        guard isEnabled else {
            let content = (isVibrant ? scheme.onTertiaryContainer : scheme.onSurface)
                .opacity(ExpressiveStateOpacity.disabledContent)
            return ExpressiveMenuItemPaint(
                text: disabledText ?? content,
                leadingIcon: disabledLeadingIcon ?? content,
                trailing: disabledTrailing ?? content,
                container: disabledItemContainer,
                stateLayer: .clear
            )
        }
        if isOn {
            let content = isVibrant ? scheme.onTertiary : scheme.onTertiaryContainer
            let stateLayer = selectedContainer.map { scheme.contentColor(for: $0) ?? selectedText ?? content }
            return ExpressiveMenuItemPaint(
                text: selectedText ?? content,
                leadingIcon: selectedLeadingIcon ?? content,
                trailing: selectedTrailing ?? content,
                container: itemContainer,
                stateLayer: stateLayer ?? content
            )
        }
        let icon = isVibrant ? scheme.onTertiaryContainer : scheme.onSurfaceVariant
        return ExpressiveMenuItemPaint(
            text: text ?? (isVibrant ? scheme.onTertiaryContainer : scheme.onSurface),
            leadingIcon: leadingIcon ?? icon,
            trailing: trailing ?? icon,
            container: itemContainer,
            stateLayer: itemContainer.flatMap { scheme.contentColor(for: $0) } ?? content(in: scheme)
        )
    }

    /// The same for the items of an ``ExpressiveDropdownMenu``. `defaultMenuSelectableItemColors` fills an
    /// item that is off with the colour of a segmented group, also when there is no group behind it. The
    /// card is a shade darker, so there it shows.
    func onCard(in scheme: ExpressiveColors) -> ExpressiveMenuColors {
        guard container == nil, !isVibrant else { return self }
        var colors = self
        colors.itemContainer = itemContainer ?? scheme.surfaceContainerLow
        colors.disabledItemContainer = disabledItemContainer ?? scheme.surfaceContainerLow
        return colors
    }

    /// What an item that is on is filled with.
    func selectedFill(in scheme: ExpressiveColors) -> Color {
        selectedContainer ?? (isVibrant ? scheme.tertiary : scheme.tertiaryContainer)
    }
}

/// One item's colours in the state it is in.
struct ExpressiveMenuItemPaint: Equatable {
    var text: Color
    var leadingIcon: Color
    var trailing: Color
    var container: Color?
    /// Compose tints an item's ripple with `contentColorFor` its container.
    var stateLayer: Color
}
