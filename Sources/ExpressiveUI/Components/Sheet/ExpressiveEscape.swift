import SwiftUI

extension View {
    /// Calls `action` for the Escape key and for VoiceOver's two-finger scrub, which are what there is
    /// here of Android's back gesture.
    ///
    /// For something that is part of the page. A layer in a window of its own hears of both from there.
    ///
    /// `hearsKey` leaves the key out, for what gets it in a better way. Of two shortcuts for one key SwiftUI
    /// runs now one and now the other, and when this one goes it can forget that of a Cancel button.
    func expressiveEscape(
        isActive: Bool, hearsKey: Bool = true, perform action: @escaping () -> Void
    ) -> some View {
        // An action that is there and does nothing still answers for the scrub, and the page around this
        // would never hear of it. Both sides are the same type, and no traits is nothing.
        (isActive ? accessibilityAction(.escape, action) : accessibilityAddTraits([]))
            .background {
                if isActive, hearsKey {
                    Button("", action: action)
                        .keyboardShortcut(.cancelAction)
                        .opacity(0)
                        .accessibilityHidden(true)
                }
            }
    }
}
