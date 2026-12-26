import SwiftUI

/// The colours of the destinations in a navigation bar or rail. A nil one comes from the theme.
/// Compose's `NavigationItemColors`.
///
/// ```swift
/// ExpressiveNavigationBar(selection: $tab, items: items, itemColors: .init(selectedIndicator: .mint))
/// ```
public struct ExpressiveNavigationItemColors: Equatable, Sendable {
    /// `onSecondaryContainer`.
    public var selectedIcon: Color?
    /// Of a label under its icon, on the bar itself. `secondary`.
    public var selectedText: Color?
    /// Of a label beside its icon, on the pill. `onSecondaryContainer`.
    public var selectedTextBesideIcon: Color?
    /// `secondaryContainer`.
    public var selectedIndicator: Color?
    /// `onSurfaceVariant`.
    public var unselectedIcon: Color?
    /// `onSurfaceVariant`.
    public var unselectedText: Color?
    /// The unselected icon's colour at 38%.
    public var disabledIcon: Color?
    /// The unselected label's colour at 38%.
    public var disabledText: Color?

    public init(
        selectedIcon: Color? = nil,
        selectedText: Color? = nil,
        selectedTextBesideIcon: Color? = nil,
        selectedIndicator: Color? = nil,
        unselectedIcon: Color? = nil,
        unselectedText: Color? = nil,
        disabledIcon: Color? = nil,
        disabledText: Color? = nil
    ) {
        self.selectedIcon = selectedIcon
        self.selectedText = selectedText
        self.selectedTextBesideIcon = selectedTextBesideIcon
        self.selectedIndicator = selectedIndicator
        self.unselectedIcon = unselectedIcon
        self.unselectedText = unselectedText
        self.disabledIcon = disabledIcon
        self.disabledText = disabledText
    }

    func icon(isSelected: Bool, isEnabled: Bool, theme: ExpressiveColors) -> Color {
        let unselected = unselectedIcon ?? theme.onSurfaceVariant
        guard isEnabled else { return disabledIcon ?? unselected.opacity(ExpressiveStateOpacity.disabledContent) }
        return isSelected ? selectedIcon ?? theme.onSecondaryContainer : unselected
    }

    func text(isSelected: Bool, isEnabled: Bool, isBesideIcon: Bool, theme: ExpressiveColors) -> Color {
        let unselected = unselectedText ?? theme.onSurfaceVariant
        guard isEnabled else { return disabledText ?? unselected.opacity(ExpressiveStateOpacity.disabledContent) }
        guard isSelected else { return unselected }
        return isBesideIcon ? selectedTextBesideIcon ?? theme.onSecondaryContainer : selectedText ?? theme.secondary
    }

    func indicator(theme: ExpressiveColors) -> Color {
        selectedIndicator ?? theme.secondaryContainer
    }
}
