import SwiftUI

/// The item the arrow keys have come to in a menu that does not have the keyboard itself, because the
/// text field it opened from does. Whoever has the keyboard sets this, and the item does the rest.
struct ExpressiveMenuHighlight: Equatable {
    var item: ExpressiveSubmenus.ID?
    /// How often a highlighted item has been chosen with the keyboard. The item acts when it changes.
    var activations = 0
}

private struct ExpressiveMenuHighlightKey: EnvironmentKey {
    static let defaultValue = ExpressiveMenuHighlight()
}

extension EnvironmentValues {
    var expressiveMenuHighlight: ExpressiveMenuHighlight {
        get { self[ExpressiveMenuHighlightKey.self] }
        set { self[ExpressiveMenuHighlightKey.self] = newValue }
    }
}

/// The items there are to go to, from the top down. A disabled one is passed over, as focus does on
/// Android.
struct ExpressiveMenuRowsKey: PreferenceKey {
    static let defaultValue: [ExpressiveSubmenus.ID] = []

    static func reduce(value: inout [ExpressiveSubmenus.ID], nextValue: () -> [ExpressiveSubmenus.ID]) {
        value += nextValue()
    }
}
