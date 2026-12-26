import SwiftUI

/// The words of a dropdown that nobody sees, for assistive technology. Compose keeps them in its
/// `Strings`.
public struct ExpressiveDropdownLabels: Equatable {
    /// The name of the arrow in a field that can be typed in, where it is a button of its own.
    public var toggle: LocalizedStringKey
    public var expanded: LocalizedStringKey
    public var collapsed: LocalizedStringKey

    public init(
        toggle: LocalizedStringKey = "Toggle dropdown menu",
        expanded: LocalizedStringKey = "Expanded",
        collapsed: LocalizedStringKey = "Collapsed"
    ) {
        self.toggle = toggle
        self.expanded = expanded
        self.collapsed = collapsed
    }
}

/// What a text field and the arrow in it know about the menu they open. Compose's
/// `ExposedDropdownMenuBoxScope`.
struct ExpressiveDropdownAnchor {
    /// Which part of the field was pressed. `PrimaryEditable` or `PrimaryNotEditable`, and
    /// `SecondaryEditable`.
    enum Part {
        case field, icon
    }

    var isExpanded: Bool
    var isEditable: Bool
    var labels: ExpressiveDropdownLabels
    var toggle: (Part) -> Void

    /// `stateDescription`.
    var state: Text { Text(isExpanded ? labels.expanded : labels.collapsed) }
}

private struct ExpressiveDropdownAnchorKey: EnvironmentKey {
    static let defaultValue: ExpressiveDropdownAnchor? = nil
}

private struct ExpressiveDropdownIsOpenKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Set on everything in a text field that opens a menu when it is pressed, and nil anywhere else.
    var expressiveDropdownAnchor: ExpressiveDropdownAnchor? {
        get { self[ExpressiveDropdownAnchorKey.self] }
        set { self[ExpressiveDropdownAnchorKey.self] = newValue }
    }

    /// Whether the menu of the text field around this is open, also if only the app can open it.
    var expressiveDropdownIsOpen: Bool {
        get { self[ExpressiveDropdownIsOpenKey.self] }
        set { self[ExpressiveDropdownIsOpenKey.self] = newValue }
    }
}
