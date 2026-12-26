import SwiftUI

extension View {
    /// Hides this from a screen reader while `isHidden` is true, and otherwise says nothing about it.
    ///
    /// `accessibilityHidden(false)` does say something. It brings back everything inside that was
    /// hidden on its own, such as a picture that is only there to look at. Nor is an `if` any good,
    /// since that would make the view anew. Both sides here are the same type, and no traits is nothing.
    func expressiveAccessibilityHidden(_ isHidden: Bool) -> some View {
        isHidden ? accessibilityHidden(true) : accessibilityAddTraits([])
    }
}
