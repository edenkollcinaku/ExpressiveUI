import SwiftUI

/// The label of a button that carries text: the words in the size's role, an icon beside them in the
/// size's box, and the size's space around both.
struct ExpressiveButtonLabel<Content: View>: View {
    let size: ExpressiveButtonStyle.Size
    /// Nil for the size's own.
    let padding: EdgeInsets?
    let minWidth: CGFloat?
    @ViewBuilder let content: Content

    var body: some View {
        // The floor is a view behind the label. `frame(minWidth:minHeight:)` would report less than the
        // label takes when it is offered less, and a button in a crowded stack would be drawn over
        // what is next to it.
        ZStack {
            Color.clear.frame(width: minWidth ?? 0, height: size.height)
            // The label is laid out as Compose's `RowScope` content is, so an image and a text written
            // one after the other sit side by side with the same gap a `Label` gets.
            HStack(spacing: size.iconSpacing) { content }
                .labelStyle(ExpressiveButtonLabelStyle(size: size))
                .expressiveSlotTextStyle(size.textStyle)
                // A button that wraps starts its lines at the leading edge. SwiftUI would centre them.
                .multilineTextAlignment(.leading)
                .padding(padding ?? size.contentPadding)
        }
    }
}

/// A `Label` inside a button. The icon has a box and a gap of its own, which SwiftUI would otherwise
/// take from the text.
private struct ExpressiveButtonLabelStyle: LabelStyle {
    let size: ExpressiveButtonStyle.Size

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: size.iconSpacing) {
            configuration.icon.expressiveIconSize(size.iconSize)
            configuration.title.expressiveSlotTextStyle(size.textStyle)
        }
    }
}

/// Draws a label's container and everything that happens to it: the colours, the border, the shadow,
/// the state layer, and the morph from one shape to another. Compose's clickable `Surface`, as its
/// buttons use it.
struct ExpressiveButtonContainer: ViewModifier {
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.isFocused) private var isFocused
    @State private var interactions = ExpressiveInteractions()

    let shape: ExpressiveCornerShape
    let palette: ExpressiveButtonPalette
    let borderWidth: CGFloat
    var elevation: ExpressiveStateElevation?
    let isPressed: Bool
    var isOn = false
    /// The spring the shape changes on.
    let morph: KeyPath<ExpressiveMotionScheme, Animation>
    /// Whether the border thins out and fades as the button is turned on. Only `ToggleButton` does.
    var animatesBorder = false

    func body(content: Content) -> some View {
        // What the shape follows. A shape that changes for any other reason, such as a new size, changes
        // at once: Compose starts its animation over for a new set of shapes.
        let state = [isPressed, isOn]
        return content
            .modifier(
                ExpressiveButtonLayers(
                    shape: shape,
                    borderWidth: palette.border == nil ? 0 : borderWidth,
                    palette: palette,
                    elevation: elevation,
                    isPressed: isPressed,
                    interactions: interactions,
                    state: state,
                    animatesBorder: animatesBorder
                )
            )
            .animation(motion[keyPath: morph], value: state)
            .onHover { interactions.set(.hover, $0) }
            .onChange(of: isPressed) { interactions.set(.press, $0) }
            .onChange(of: isFocused) { interactions.set(.focus, $0) }
            .expressiveInteractiveSize()
            // Letting go is a change of state too, and it can come in the same update as a layout that
            // the button's own action animates. The button would jump to where that is going to put it.
            .expressiveMovesAsOne()
    }
}

/// The layers of an ``ExpressiveButtonContainer``, all in the one shape that is on the way. A layer
/// that animated a shape of its own would not keep up with the others: SwiftUI leaves an animation
/// alone while there is nothing to see of it, and a clear container or a border that is about to
/// appear would come in at the wrong corner.
///
/// Only the shape is animated from outside. In here each layer says what else of it takes time. The
/// rest, such as the colours and the label of a button that has just been turned on, is there at once.
private struct ExpressiveButtonLayers: ViewModifier, Animatable {
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.isEnabled) private var isEnabled

    var shape: ExpressiveCornerShape
    var borderWidth: CGFloat
    let palette: ExpressiveButtonPalette
    let elevation: ExpressiveStateElevation?
    let isPressed: Bool
    let interactions: ExpressiveInteractions
    let state: [Bool]
    let animatesBorder: Bool

    var animatableData: AnimatablePair<ExpressiveCornerShape.AnimatableData, CGFloat> {
        get { AnimatablePair(shape.animatableData, borderWidth) }
        set {
            shape.animatableData = newValue.first
            // `animateBorderStrokeAsState`: the width goes with the shape.
            if animatesBorder { borderWidth = newValue.second }
        }
    }

    func body(content: Content) -> some View {
        content
            .expressiveContentColor(palette.content)
            .animation(nil, value: palette.content)
            .background { container }
            .overlay { stateLayer }
            .overlay { border }
            // UIKit's buttons let go over half a second, and SwiftUI has everything in the label follow.
            .animation(nil, value: state)
    }

    private var container: some View {
        let level = elevation?.level(for: interactions.latest, isEnabled: isEnabled) ?? .level0
        return palette.container
            .animation(nil, value: palette.container)
            .clipShape(shape)
            .expressiveElevation(level)
            .animation(nil, value: isEnabled)
            .animation(interactions.elevationAnimation(isEnabled: isEnabled), value: level)
    }

    private var stateLayer: some View {
        // Something to hover over and press on: a clear container would let both through.
        Color.clear
            .contentShape(Rectangle())
            .expressiveStateLayer(palette.content, in: shape, isPressed: isPressed, isEnabled: isEnabled)
    }

    private var border: some View {
        (palette.border ?? .clear)
            .animation(animatesBorder ? motion.defaultEffects : nil, value: palette.border)
            .clipShape(ExpressiveButtonBorder(shape: shape, width: borderWidth))
            .allowsHitTesting(false)
    }
}

/// The ring a border fills, inside the shape's edge. A shape rather than a stroke so that its width
/// can animate past zero, which a spring does on the way to it.
private struct ExpressiveButtonBorder: Shape {
    let shape: ExpressiveCornerShape
    let width: CGFloat

    func path(in rect: CGRect) -> Path {
        guard width > 0 else { return Path() }
        return shape.inset(by: width / 2).path(in: rect).strokedPath(StrokeStyle(lineWidth: width))
    }
}
