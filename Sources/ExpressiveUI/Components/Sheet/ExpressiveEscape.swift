import SwiftUI

extension View {
    /// Calls `action` for the Escape key and for VoiceOver's two-finger scrub, which are what there is
    /// here of Android's back gesture.
    ///
    /// For something that is part of the page. A layer in a window of its own hears of both from there.
    func expressiveEscape(isActive: Bool, perform action: @escaping () -> Void) -> some View {
        accessibilityAction(.escape) { if isActive { action() } }
            .background {
                if isActive {
                    Button("", action: action)
                        .keyboardShortcut(.cancelAction)
                        .opacity(0)
                        .accessibilityHidden(true)
                }
            }
    }
}
