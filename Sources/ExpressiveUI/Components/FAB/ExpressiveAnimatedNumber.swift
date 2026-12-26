import SwiftUI

/// Draws a view from a number, and animates the number and nothing else.
///
/// Compose animates a value and lays out from it in every frame. `animation(_:value:)` on a view does
/// more than that: whatever moves in the same update is carried along on the spring, so a button whose
/// menu grows above it sets off from where the menu's top now is. Here each frame is laid out in full
/// from the number as it stands.
struct ExpressiveAnimatedNumber<Content: View>: View {
    let value: CGFloat
    let animation: Animation
    @ViewBuilder let content: (CGFloat) -> Content

    var body: some View {
        Frame(number: value, animation: animation, content: content)
            .animation(animation, value: value)
    }

    private struct Frame: View, Animatable {
        var number: CGFloat
        let animation: Animation
        let content: (CGFloat) -> Content

        var animatableData: CGFloat {
            get { number }
            set { number = newValue }
        }

        var body: some View {
            content(number).transaction { transaction in
                // Only this one. What the content animates for itself is its own affair.
                if transaction.animation == animation { transaction.animation = nil }
            }
        }
    }
}
