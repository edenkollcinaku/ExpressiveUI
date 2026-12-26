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
        draw(configuration.label, configuration.isPressed).environment(\.expressiveIsReadAsOne, true)
    }
}

private struct ExpressiveIsReadAsOneKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Whether this is part of something VoiceOver reads in one go, such as a button.
    var expressiveIsReadAsOne: Bool {
        get { self[ExpressiveIsReadAsOneKey.self] }
        set { self[ExpressiveIsReadAsOneKey.self] = newValue }
    }
}

extension View {
    /// Has VoiceOver read all that is in a surface before it goes on to the next, where it would go across
    /// a row of them line by line. Compose's `isContainer`.
    func expressiveReadingGroup() -> some View {
        modifier(ExpressiveReadingGroup())
    }
}

private struct ExpressiveReadingGroup: ViewModifier {
    @Environment(\.expressiveIsReadAsOne) private var isReadAsOne

    func body(content: Content) -> some View {
        // A button's name is put together from what is in it, but for what is in a container.
        if isReadAsOne { content } else { content.accessibilityElement(children: .contain) }
    }
}

extension Button {
    /// A button whose label can be changed by its own action.
    ///
    /// iOS lets go of a button in an animation of its own, and in it a text that the action changes
    /// dissolves into the new one. Compose changes it from one frame to the next. Here the action has
    /// a transaction to itself, and what it changes only animates if it says `withAnimation`.
    init(changingLabel action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.init(action: { withTransaction(Transaction(animation: nil), action) }, label: label)
    }
}

// MARK: - Moving as one

extension View {
    /// Keeps the animations inside a control from being the ones that move it.
    ///
    /// SwiftUI leaves it to each shape to animate its way to a new place, with whatever animation that
    /// shape has. When a list opens in the same `withAnimation` as a control in it is switched, a part
    /// that changes colour at once would also be at its new place at once, ahead of its row. There is
    /// nothing to be done about it before iOS 17 and macOS 14.
    ///
    /// This is a container, so a `zIndex` or a `layoutPriority` goes on the outside of it.
    @ViewBuilder
    func expressiveMovesAsOne() -> some View {
        if #available(iOS 17.0, macOS 14.0, *) {
            ExpressiveAsMeasured { self }.geometryGroup()
        } else {
            self
        }
    }
}

/// Lays its content out in the size it was measured at. A geometry group rounds that to pixels, and a
/// label that loses a fraction of a point on the way ends in an ellipsis.
private struct ExpressiveAsMeasured: Layout {
    struct Answer {
        let proposal: ProposedViewSize
        let size: CGSize
    }

    func makeCache(subviews: Subviews) -> [Answer] { [] }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout [Answer]) -> CGSize {
        let size = subviews.first?.sizeThatFits(proposal) ?? .zero
        cache.removeAll { $0.proposal == proposal }
        cache.append(Answer(proposal: proposal, size: size))
        // A control whose width is animated is measured in a new one on every frame.
        if cache.count > 16 { cache.removeFirst() }
        return size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout [Answer]) {
        // The answer that comes closest to these bounds, but for the rounding, and the latest of those.
        let measured = cache.reversed()
            .filter { abs($0.size.width - bounds.width) < 1 && abs($0.size.height - bounds.height) < 1 }
            .min { abs($0.size.width - bounds.width) < abs($1.size.width - bounds.width) }
        subviews.first?.place(at: bounds.origin, proposal: measured?.proposal ?? ProposedViewSize(bounds.size))
    }
}
