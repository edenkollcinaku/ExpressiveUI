import SwiftUI

/// What the keyboard does to a text field with a menu, and to the menu while the field keeps the
/// keyboard. The key handling of `Modifier.expandable`, and what Compose's focus does from there.
///
/// Android gives the focus to the menu, and typing stops. Here it stays in the field and the item it
/// would be on is highlighted instead, which looks and works the same.
struct ExpressiveDropdownKeyboard: Equatable {
    enum Key {
        case next, previous, enter, space, escape, other
    }

    enum Effect: Equatable {
        /// Not a key for the menu. The field, or the page, may have it.
        case ignored
        case handled
        case toggle
        case close
    }

    private(set) var highlight = ExpressiveMenuHighlight()
    private(set) var rows: [ExpressiveSubmenus.ID] = []
    /// The menu was opened from the keyboard, and its items are not there yet.
    private var startsAtFirst = false

    mutating func press(_ key: Key, isExpanded: Bool, isEditable: Bool) -> Effect {
        switch key {
        case .next, .previous:
            guard isExpanded else { return .ignored }
            move(key == .next ? 1 : -1)
            return .handled
        case .enter:
            return choose() ?? open(isExpanded: isExpanded, isEditable: isEditable)
        case .space:
            // In a field that can be typed in it is a letter like any other, until there is an item to
            // choose.
            if let effect = choose() { return effect }
            return isEditable ? .ignored : open(isExpanded: isExpanded, isEditable: isEditable)
        case .escape:
            return isExpanded ? .close : .ignored
        case .other:
            // Typing goes on, and Compose has the field take the focus back from the menu.
            if isEditable { highlight.item = nil }
            return .ignored
        }
    }

    private mutating func open(isExpanded: Bool, isEditable: Bool) -> Effect {
        // The menu of a field that is being typed in waits to be asked for with an arrow.
        startsAtFirst = !isExpanded && !isEditable
        return .toggle
    }

    private mutating func choose() -> Effect? {
        guard highlight.item != nil else { return nil }
        highlight.activations += 1
        return .handled
    }

    private mutating func move(_ step: Int) {
        guard let item = highlight.item, let place = rows.firstIndex(of: item) else {
            return highlight.item = rows.first
        }
        highlight.item = rows[min(max(place + step, 0), rows.count - 1)]
    }

    mutating func rowsChanged(to rows: [ExpressiveSubmenus.ID]) {
        self.rows = rows
        if startsAtFirst, let first = rows.first {
            startsAtFirst = false
            highlight.item = first
        }
        // Typing has taken it away.
        if let item = highlight.item, !rows.contains(item) { highlight.item = nil }
    }

    mutating func menuClosed() {
        highlight.item = nil
        startsAtFirst = false
    }
}

extension View {
    /// Sends the keys that mean something to a menu, before the focused field has them. `onPreviewKeyEvent`.
    /// There is no asking for keys before iOS 17 and macOS 14.
    @ViewBuilder
    func expressiveDropdownKeys(_ press: @escaping (ExpressiveDropdownKeyboard.Key) -> Bool) -> some View {
        if #available(iOS 17.0, macOS 14.0, *) {
            onKeyPress(phases: [.down, .repeat]) { event in
                let key: ExpressiveDropdownKeyboard.Key
                switch event.key {
                case .downArrow: key = .next
                case .upArrow: key = .previous
                case .tab: key = event.modifiers.contains(.shift) ? .previous : .next
                // On the Mac, Tab with Shift and Enter on the number pad are characters of their own.
                case "\u{19}": key = .previous
                case .return, "\u{3}": key = .enter
                case .space: key = .space
                case .escape: key = .escape
                default: key = .other
                }
                // Holding Return down is not choosing over and over.
                if event.phase == .repeat, key == .enter || key == .space { return .ignored }
                return press(key) ? .handled : .ignored
            }
        } else {
            self
        }
    }
}
