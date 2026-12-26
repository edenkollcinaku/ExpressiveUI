import SwiftUI

extension View {
    /// Sizes the icon in a component's slot to Material's box.
    ///
    /// Material's icons are drawn on a square with a margin inside it: a 24pt icon has about 20pt of
    /// ink. An SF Symbol's size is its font's, with no margin, so it is asked for at five sixths of
    /// the box and centred. A resizable image fills the box, as an `Icon` given a `Painter` does.
    ///
    /// Icons keep their size when the text grows, here as on Android.
    func expressiveIconSize(_ size: CGFloat, weight: Font.Weight = .regular) -> some View {
        font(.system(size: size * 5 / 6, weight: weight))
            .imageScale(.medium)
            .frame(width: size, height: size)
    }
}

/// A button that draws itself. Everything that can be pressed is one of these, so that SwiftUI
/// decides what a press is: a finger that slides off lets go, a scroll takes over, the keyboard and
/// VoiceOver press it too, and nothing is dimmed or faded behind the component's back.
///
/// ```swift
/// Button(action: action) { label }
///     .buttonStyle(ExpressivePressStyle { label, isPressed in … })
/// ```
struct ExpressivePressStyle<Body: View>: ButtonStyle {
    private let draw: (Configuration.Label, Bool) -> Body

    init(@ViewBuilder _ draw: @escaping (Configuration.Label, Bool) -> Body) {
        self.draw = draw
    }

    func makeBody(configuration: Configuration) -> some View {
        draw(configuration.label, configuration.isPressed)
    }
}
