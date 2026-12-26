import SwiftUI

extension View {
    /// Makes this view a container that VoiceOver knows by `label`, with everything in it still to be
    /// found.
    ///
    /// SwiftUI gives the name of a container to a scroll view that is all there is in it, and a scroll
    /// view with a name is read as one thing, without its rows. Something beside it that nobody hears of
    /// keeps the two apart.
    func expressiveNamedContainer(_ label: LocalizedStringKey) -> some View {
        background(Color.clear.accessibilityElement().accessibilityHidden(true))
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(label))
    }
}
