import SwiftUI

/// Builds a view from whether there is anything in a slot. Compose asks whether the lambda is null, or
/// measures what comes of it; a view builder is always there, and says nothing in its type about an `if`
/// that is not met.
///
/// Before the layout, so that a size or a padding which rests on it can be animated.
struct ExpressiveSlotReader<Slot: View, Content: View>: View {
    let slot: Slot
    @ViewBuilder let content: (_ isFilled: Bool) -> Content

    var body: some View {
        _VariadicView.Tree(Root(content: content)) { slot }
    }

    private struct Root: _VariadicView_UnaryViewRoot {
        @ViewBuilder let content: (_ isFilled: Bool) -> Content

        func body(children: _VariadicView.Children) -> some View { content(!children.isEmpty) }
    }
}
