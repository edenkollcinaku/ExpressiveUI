import SwiftUI

/// The opacities Material's state layer is drawn at. `StateTokens`.
public enum ExpressiveStateOpacity {
    public static let hovered = 0.08
    public static let focused = 0.1
    public static let pressed = 0.1
    public static let dragged = 0.16
    /// What a disabled component's content drops to. Not a state layer, but every component uses it.
    public static let disabledContent = 0.38
    /// What a disabled container is made of: `onSurface` at this.
    public static let disabledContainer = 0.1
}

/// How a component shows that it has the keyboard focus. Compose's `RippleThemeConfiguration`.
public enum ExpressiveFocusIndication: Equatable, Sendable {
    /// A state layer at 10%, which is Compose's default.
    case opacity
    /// Two rings just inside the component's edge, in `secondary` and `onSecondary`: easier to find
    /// from across a room or with low vision.
    case insetRing
}

private struct ExpressiveFocusIndicationKey: EnvironmentKey {
    static let defaultValue = ExpressiveFocusIndication.opacity
}

public extension EnvironmentValues {
    /// How components beneath this view show focus.
    var expressiveFocusIndication: ExpressiveFocusIndication {
        get { self[ExpressiveFocusIndicationKey.self] }
        set { self[ExpressiveFocusIndicationKey.self] = newValue }
    }
}

public extension View {
    /// Chooses how every ExpressiveUI component beneath this view shows keyboard focus.
    func expressiveFocusIndication(_ indication: ExpressiveFocusIndication) -> some View {
        environment(\.expressiveFocusIndication, indication)
    }

    /// Draws Material's state layer over this view: the ripple while it is pressed, and the flat
    /// tint while it is hovered, focused or dragged. Compose's `ripple()`.
    ///
    /// ```swift
    /// configuration.label
    ///     .background(colors.primary, in: shape)
    ///     .expressiveStateLayer(colors.onPrimary, in: shape, isPressed: configuration.isPressed)
    /// ```
    ///
    /// Hover, focus and the point the ripple grows from are found out here, so a component only says
    /// whether it is pressed. Pass the *content* colour: the layer is the content's colour laid over
    /// the container.
    ///
    /// - Parameters:
    ///   - color: What the layer is tinted with.
    ///   - shape: What it is clipped to.
    ///   - isPressed: Whether to show the ripple.
    ///   - isDragged: Whether to show the drag tint, which wins over hover and focus.
    ///   - isEnabled: A disabled component shows no state at all.
    func expressiveStateLayer<S: Shape>(
        _ color: Color,
        in shape: S,
        isPressed: Bool,
        isDragged: Bool = false,
        isEnabled: Bool = true
    ) -> some View {
        modifier(
            ExpressiveStateLayerModifier(
                color: color, shape: shape, radius: nil,
                isPressed: isPressed, isDragged: isDragged, isEnabled: isEnabled
            )
        )
    }

    /// The unbounded state layer: a circle of `radius` centred on this view and drawn outside it if
    /// it has to be, for a control smaller than its own touch target. A checkbox, a radio button.
    func expressiveStateLayer(
        _ color: Color,
        radius: CGFloat,
        isPressed: Bool,
        isDragged: Bool = false,
        isEnabled: Bool = true
    ) -> some View {
        modifier(
            ExpressiveStateLayerModifier(
                color: color, shape: Circle(), radius: radius,
                isPressed: isPressed, isDragged: isDragged, isEnabled: isEnabled
            )
        )
    }
}

private struct ExpressiveStateLayerModifier<S: Shape>: ViewModifier {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.expressiveFocusIndication) private var focusIndication
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.isFocused) private var isFocused

    let color: Color
    let shape: S
    /// Set for an unbounded layer, which is a circle of this radius rather than the view's shape.
    let radius: CGFloat?
    let isPressed: Bool
    let isDragged: Bool
    let isEnabled: Bool

    @State private var isHovered = false
    @State private var touch = ExpressiveTouchPoint()
    @State private var ripples: [ExpressiveRipple] = []

    func body(content: Content) -> some View {
        content
            .overlay {
                layer
                    .frame(width: radius.map { $0 * 2 }, height: radius.map { $0 * 2 })
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .overlay { ExpressiveTouchProbe(point: touch).accessibilityHidden(true) }
            .onHover { isHovered = $0 }
            .onChange(of: isPressed && isEnabled) { pressed in
                pressed ? begin() : end()
            }
            .onChange(of: isEnabled) { enabled in
                if !enabled { isHovered = false }
            }
    }

    private var layer: some View {
        ZStack {
            shape
                .fill(color)
                .opacity(tint)
                .animation(.linear(duration: tintDuration), value: tint)

            if !ripples.isEmpty {
                ExpressiveRippleLayer(ripples: ripples, color: color, radius: radius) { finished in
                    ripples.removeAll { $0.id == finished }
                }
                .clipShape(RippleClip(shape: shape, isBounded: radius == nil))
            }

            if focusIndication == .insetRing {
                ExpressiveFocusRing(shape: shape, isVisible: isFocused && isEnabled)
                    .animation(isFocused ? motion.fastSpatial : motion.fastEffects, value: isFocused)
            }
        }
    }

    /// The latest interaction is the one Compose shows, and a press shows as the ripple instead. Of
    /// the three left, a drag starts after the pointer is already over the thing and a hover is the
    /// weakest claim of them all.
    private var tint: Double {
        guard isEnabled else { return 0 }
        if isDragged { return ExpressiveStateOpacity.dragged }
        if isFocused && focusIndication == .opacity { return ExpressiveStateOpacity.focused }
        if isHovered { return ExpressiveStateOpacity.hovered }
        return 0
    }

    /// `incomingStateLayerAnimationSpecFor` and its outgoing pair: 45ms into a drag or a focus,
    /// 150ms out of a drag, 15ms for the rest.
    private var tintDuration: Double {
        if isDragged || isFocused { return 0.045 }
        return isHovered ? 0.015 : 0.15
    }

    private func begin() {
        for index in ripples.indices where ripples[index].released == nil {
            ripples[index].released = Date()
        }
        ripples.append(ExpressiveRipple(origin: radius == nil ? touch.takePoint() : nil, pressed: Date()))
    }

    private func end() {
        for index in ripples.indices where ripples[index].released == nil {
            ripples[index].released = Date()
        }
    }
}

/// An unbounded ripple is not clipped, on Android or here: its soft edge falls off past the radius.
private struct RippleClip<S: Shape>: Shape {
    let shape: S
    let isBounded: Bool

    func path(in rect: CGRect) -> Path {
        isBounded ? shape.path(in: rect) : Path(CGRect.infinite)
    }
}

// MARK: - The ripple

/// One press, from the finger landing to the last of the tint fading.
///
/// This is Android's own ripple rather than an approximation of it: the progress, the fades and the
/// soft edge are `RippleAnimationSession` and `RippleShader`, which is what Compose draws with on a
/// phone. The one part left out is the sparkle, a noise pattern that lives in a shader.
struct ExpressiveRipple: Identifiable, Equatable {
    let id = UUID()
    /// Where the finger landed, or nil to grow from the centre.
    var origin: CGPoint?
    var pressed: Date
    var released: Date?

    /// `ENTER_ANIM_DURATION` and `EXIT_ANIM_DURATION`.
    static let enter: TimeInterval = 0.45
    static let exit: TimeInterval = 0.375

    /// Halfway while held, and the other half on release. A tap shorter than the entrance waits for
    /// it to finish first, which is why the quickest tap on Android still shows a whole ripple.
    func progress(at date: Date) -> Double {
        let elapsed = date.timeIntervalSince(pressed)
        if let released {
            let start = max(released.timeIntervalSince(pressed), Self.enter)
            if elapsed >= start {
                return 0.5 + 0.5 * min((elapsed - start) / Self.exit, 1)
            }
        }
        return 0.5 * ExpressiveEasing.legacy(min(max(elapsed / Self.enter, 0), 1))
    }

    func isFinished(at date: Date) -> Bool {
        released != nil && progress(at: date) >= 1
    }

    /// `fade` in the shader: in over the first 13% of the way, and out over the last 60%.
    static func opacity(progress: Double) -> Double {
        let fadeIn = min(max(progress / 0.13, 0), 1)
        let fadeOut = min(max((progress - 0.4) / 0.6, 0), 1)
        return min(fadeIn, 1 - fadeOut)
    }

    /// The radius the wave is heading for. A bounded one reaches 10pt past the far corner, so that
    /// its soft edge is outside the component by the time it is held.
    static func targetRadius(in size: CGSize, radius: CGFloat?) -> CGFloat {
        radius ?? (size.width * size.width + size.height * size.height).squareRoot() / 2 + 10
    }

    /// From the finger towards the middle of the component, arriving as the press is held.
    func centre(in size: CGSize, progress: Double) -> CGPoint {
        let middle = CGPoint(x: size.width / 2, y: size.height / 2)
        guard let origin else { return middle }
        let travelled = min(max(progress * 2, 0), 1)
        return CGPoint(
            x: origin.x + (middle.x - origin.x) * travelled,
            y: origin.y + (middle.y - origin.y) * travelled
        )
    }

    /// The wave's falloff, `1 - smoothstep(0.5, 1.5, distance / radius)`, as gradient stops over a
    /// circle half as big again as the wave.
    static let falloff: [Gradient.Stop] = stride(from: 0.0, through: 1.0, by: 0.05).map { location in
        let t = min(max(location * 1.5 - 0.5, 0), 1)
        return Gradient.Stop(color: .black.opacity(1 - t * t * (3 - 2 * t)), location: location)
    }
}

private struct ExpressiveRippleLayer: View {
    let ripples: [ExpressiveRipple]
    let color: Color
    let radius: CGFloat?
    let onFinish: (UUID) -> Void

    var body: some View {
        TimelineView(.animation) { timeline in
            GeometryReader { proxy in
                ZStack {
                    ForEach(ripples) { ripple in
                        wave(ripple, at: timeline.date, in: proxy.size)
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
            .onChange(of: timeline.date) { date in
                for ripple in ripples where ripple.isFinished(at: date) { onFinish(ripple.id) }
            }
        }
    }

    private func wave(_ ripple: ExpressiveRipple, at date: Date, in size: CGSize) -> some View {
        let progress = ripple.progress(at: date)
        // `RippleShader.setRadius` asks for 2.3 times the target, and the wave is at half of that
        // while it is held.
        let reach = ExpressiveRipple.targetRadius(in: size, radius: radius) * 2.3 * progress * 1.5
        let centre = ripple.centre(in: size, progress: progress)
        return Circle()
            .fill(color)
            .mask {
                RadialGradient(
                    stops: ExpressiveRipple.falloff,
                    center: .center, startRadius: 0, endRadius: max(reach, 0.01)
                )
            }
            .frame(width: reach * 2, height: reach * 2)
            .position(centre)
            .opacity(ExpressiveRipple.opacity(progress: progress) * ExpressiveStateOpacity.pressed)
    }
}

/// Two rings inside the edge: 2pt of `secondary` on the edge itself, and 3pt of `onSecondary`
/// starting 1pt in, under it. `RippleDefaults.InsetFocusRingThemeConfiguration`.
private struct ExpressiveFocusRing<S: Shape>: View {
    @Environment(\.expressiveColors) private var colors

    let shape: S
    let isVisible: Bool

    var body: some View {
        let amount: CGFloat = isVisible ? 1 : 0
        ZStack {
            // A stroke is centred on its path and clipped to the inside half, so twice the reach of
            // the ring's inner edge is the width that lands it there.
            shape.stroke(colors.onSecondary, lineWidth: 2 * (1 + 3) * amount)
            shape.stroke(colors.secondary, lineWidth: 2 * 2 * amount)
        }
        .clipShape(shape)
    }
}

// MARK: - Where the finger landed

/// The last point the probe saw. A class, so that recording one does not redraw anything.
final class ExpressiveTouchPoint {
    private var point: CGPoint?

    func record(_ point: CGPoint?) { self.point = point }

    /// The point, once. A press that arrives without one — the keyboard, an assistive tap — grows
    /// from the centre rather than from wherever the last finger was.
    func takePoint() -> CGPoint? {
        defer { point = nil }
        return point
    }
}

/// Finds out where a press lands without taking part in it.
///
/// A gesture that reported the touch would have to compete with the button's own and with the scroll
/// view around it. Hit testing asks every view under the finger whether it wants the touch, so this
/// one writes the point down and says no.
#if canImport(UIKit)
struct ExpressiveTouchProbe: UIViewRepresentable {
    let point: ExpressiveTouchPoint

    func makeUIView(context: Context) -> Probe { Probe(point: point) }
    func updateUIView(_ view: Probe, context: Context) {}

    final class Probe: UIView {
        private let point: ExpressiveTouchPoint

        init(point: ExpressiveTouchPoint) {
            self.point = point
            super.init(frame: .zero)
            backgroundColor = .clear
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        override func hitTest(_ location: CGPoint, with event: UIEvent?) -> UIView? {
            if bounds.contains(location) { point.record(location) }
            return nil
        }
    }
}
#else
struct ExpressiveTouchProbe: View {
    let point: ExpressiveTouchPoint

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                if case let .active(location) = phase { point.record(location) }
            }
            .allowsHitTesting(false)
    }
}
#endif

// MARK: - The touch target

private struct ExpressiveMinimumInteractiveSizeKey: EnvironmentKey {
    static let defaultValue: CGFloat = 48
}

public extension EnvironmentValues {
    /// The least space an interactive component takes up. Compose's
    /// `LocalMinimumInteractiveComponentSize`.
    var expressiveMinimumInteractiveSize: CGFloat {
        get { self[ExpressiveMinimumInteractiveSizeKey.self] }
        set { self[ExpressiveMinimumInteractiveSizeKey.self] = newValue }
    }
}

public extension View {
    /// Changes the least space every ExpressiveUI control beneath this view takes up. 48 is
    /// Material's; 0 lays each control out at the size it is drawn.
    func expressiveMinimumInteractiveSize(_ size: CGFloat) -> some View {
        environment(\.expressiveMinimumInteractiveSize, size)
    }

    /// Reserves Material's 48pt around a control drawn smaller than that, and makes all of it
    /// tappable. Compose's `minimumInteractiveComponentSize()`: the space is part of the layout, so
    /// two 40pt buttons stacked with no spacing sit 8pt apart.
    func expressiveInteractiveSize() -> some View {
        modifier(ExpressiveInteractiveSizeModifier())
    }
}

private struct ExpressiveInteractiveSizeModifier: ViewModifier {
    @Environment(\.expressiveMinimumInteractiveSize) private var minimum

    func body(content: Content) -> some View {
        content
            .frame(minWidth: minimum, minHeight: minimum)
            .contentShape(Rectangle())
    }
}
