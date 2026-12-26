import SwiftUI

/// Material 3's surface: a shape in a colour, with what is in it drawn in the colour that is legible on
/// that. Every other container of Material's is one of these with sizes and states of its own.
///
/// ```swift
/// ExpressiveSurface(color: colors.primaryContainer, shape: ExpressiveCornerShape(16)) {
///     Text("Three days in May").padding(16)
/// }
/// ```
///
/// With an `action` it is a button, with `isSelected` one of several to choose from, and with `isOn` it is
/// turned on and off. It then takes up at least 48pt each way, and has a ripple and a state layer:
///
/// ```swift
/// ExpressiveSurface(isOn: $isPinned, color: isPinned ? colors.surfaceVariant : colors.surface) {
///     Label("Pinned", systemImage: "pin").padding(16)
/// }
/// ```
///
/// It is as big as its content, which it clips to its shape: to make one fill its column, stretch the
/// content and not the surface. Several views lie on top of each other in the top leading corner.
public struct ExpressiveSurface<Content: View>: View {
    private enum Interaction {
        case none
        case action(() -> Void)
        case selection(isSelected: Bool, () -> Void)
        case toggle(Binding<Bool>)
    }

    private struct Appearance {
        let color: Color?
        let contentColor: Color?
        let shape: ExpressiveAnyShape
        let outline: Color?
        let outlineWidth: CGFloat
        let tonalElevation: ExpressiveElevation
        let shadowElevation: ExpressiveElevation
    }

    @Environment(\.expressiveColors) private var theme
    @Environment(\.expressiveContentColor) private var surrounding
    @Environment(\.isEnabled) private var isEnabled

    private let interaction: Interaction
    private let appearance: Appearance
    private let isDragged: Bool
    private let content: Content

    /// A surface, or a button with an `action`.
    ///
    /// - Parameters:
    ///   - color: `surface` unless you say otherwise. `Color.clear` for none.
    ///   - contentColor: Left out, this is the role that is legible on `color`. When that is not a role of
    ///     the theme, it is whatever colour is in effect around the surface.
    ///   - shape: What it is filled, outlined and clipped to, and what its shadow is the shadow of.
    ///   - outline: Drawn inside the edge, `outlineWidth` wide, over the content.
    ///   - tonalElevation: Tints a surface whose colour is `surface`, and no other: the higher, the more.
    ///     Heights add up from one surface to the one inside it.
    ///   - shadowElevation: The shadow. Give it only to what has to stand off a busy background.
    ///   - isDragged: Set while your own gesture is moving the surface, to tint it. Read only when there
    ///     is something to press, as in Compose.
    ///   - action: What a tap does. Without one the surface is not interactive, and a tap on it goes no
    ///     further: it does not reach what the surface covers.
    public init(
        color: Color? = nil,
        contentColor: Color? = nil,
        shape: any Shape = Rectangle(),
        outline: Color? = nil,
        outlineWidth: CGFloat = 1,
        tonalElevation: ExpressiveElevation = .level0,
        shadowElevation: ExpressiveElevation = .level0,
        isDragged: Bool = false,
        action: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        interaction = action.map(Interaction.action) ?? .none
        appearance = Appearance(
            color: color, contentColor: contentColor, shape: ExpressiveAnyShape(shape), outline: outline,
            outlineWidth: outlineWidth, tonalElevation: tonalElevation, shadowElevation: shadowElevation
        )
        self.isDragged = isDragged
        self.content = content()
    }

    /// A surface that is one of several to choose from. What it looks like when it is selected is yours to
    /// say: Compose changes nothing about it either.
    public init(
        isSelected: Bool,
        color: Color? = nil,
        contentColor: Color? = nil,
        shape: any Shape = Rectangle(),
        outline: Color? = nil,
        outlineWidth: CGFloat = 1,
        tonalElevation: ExpressiveElevation = .level0,
        shadowElevation: ExpressiveElevation = .level0,
        isDragged: Bool = false,
        action: @escaping () -> Void,
        @ViewBuilder content: () -> Content
    ) {
        interaction = .selection(isSelected: isSelected, action)
        appearance = Appearance(
            color: color, contentColor: contentColor, shape: ExpressiveAnyShape(shape), outline: outline,
            outlineWidth: outlineWidth, tonalElevation: tonalElevation, shadowElevation: shadowElevation
        )
        self.isDragged = isDragged
        self.content = content()
    }

    /// A surface that a tap turns on and off. What it looks like when it is on is yours to say.
    public init(
        isOn: Binding<Bool>,
        color: Color? = nil,
        contentColor: Color? = nil,
        shape: any Shape = Rectangle(),
        outline: Color? = nil,
        outlineWidth: CGFloat = 1,
        tonalElevation: ExpressiveElevation = .level0,
        shadowElevation: ExpressiveElevation = .level0,
        isDragged: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        interaction = .toggle(isOn)
        appearance = Appearance(
            color: color, contentColor: contentColor, shape: ExpressiveAnyShape(shape), outline: outline,
            outlineWidth: outlineWidth, tonalElevation: tonalElevation, shadowElevation: shadowElevation
        )
        self.isDragged = isDragged
        self.content = content()
    }

    public var body: some View {
        switch interaction {
        case .none:
            surface(box, isPressed: nil)
                .contentShape(appearance.shape)
                .expressiveReadingGroup()

        case let .action(action):
            button(action)

        case let .selection(isSelected, action):
            button(action)
                .accessibilityAddTraits(isSelected ? .isSelected : [])

        case let .toggle(isOn):
            button { isOn.wrappedValue.toggle() }
                .accessibilityRepresentation {
                    Toggle(isOn: isOn) { box }.disabled(!isEnabled).environment(\.expressiveIsReadAsOne, true)
                }
        }
    }

    private func button(_ action: @escaping () -> Void) -> some View {
        Button(changingLabel: action) { box }
            .buttonStyle(
                ExpressivePressStyle { label, isPressed in
                    surface(label, isPressed: isPressed)
                        .expressiveInteractiveSize()
                }
            )
            .expressiveMovesAsOne()
    }

    private var box: some View {
        ZStack(alignment: .topLeading) { content }
    }

    private func surface<V: View>(_ view: V, isPressed: Bool?) -> some View {
        let color = appearance.color ?? theme.surface
        return view.expressiveSurface(
            anyShape: appearance.shape,
            paint: ExpressiveSurfacePaint(
                container: [color],
                content: appearance.contentColor ?? theme.contentColor(for: color) ?? surrounding,
                outline: appearance.outline.map { [$0] } ?? [],
                outlineWidth: appearance.outlineWidth
            ),
            elevation: ExpressiveStateElevation(appearance.shadowElevation),
            tonalElevation: appearance.tonalElevation,
            isPressed: isPressed,
            isDragged: isDragged
        )
    }
}

/// How high a container stands in each state it can be in. Compose's `CardElevation` and
/// `ChipElevation`, which are the same six values.
///
/// ```swift
/// ExpressiveCard(.elevated, elevation: .init(.level1, dragged: .level4), action: open) { … }
/// ```
public struct ExpressiveStateElevation: Equatable, Sendable {
    /// While nothing is happening to it.
    public var resting: ExpressiveElevation
    public var pressed: ExpressiveElevation
    public var focused: ExpressiveElevation
    public var hovered: ExpressiveElevation
    public var dragged: ExpressiveElevation
    public var disabled: ExpressiveElevation

    /// A state left out stands as high as `resting`.
    public init(
        _ resting: ExpressiveElevation = .level0,
        pressed: ExpressiveElevation? = nil,
        focused: ExpressiveElevation? = nil,
        hovered: ExpressiveElevation? = nil,
        dragged: ExpressiveElevation? = nil,
        disabled: ExpressiveElevation? = nil
    ) {
        self.resting = resting
        self.pressed = pressed ?? resting
        self.focused = focused ?? resting
        self.hovered = hovered ?? resting
        self.dragged = dragged ?? resting
        self.disabled = disabled ?? resting
    }

    /// Whether what is being done to it makes no difference.
    var isConstant: Bool { self == ExpressiveStateElevation(resting) }

    func level(for interaction: ExpressiveInteraction?, isEnabled: Bool) -> ExpressiveElevation {
        guard isEnabled else { return disabled }
        switch interaction {
        case .press: return pressed
        case .focus: return focused
        case .hover: return hovered
        case .drag: return dragged
        case nil: return resting
        }
    }
}

enum ExpressiveInteraction {
    case press, focus, hover, drag
}

/// What is being done to a component, in the order it began. Compose shows the last one that is
/// still going on, so letting go of a card under a resting pointer goes back to its hover.
struct ExpressiveInteractions: Equatable {
    private var active: [ExpressiveInteraction] = []
    /// What ``latest`` was before it last changed.
    private(set) var previous: ExpressiveInteraction?

    var latest: ExpressiveInteraction? { active.last }

    mutating func set(_ interaction: ExpressiveInteraction, _ isActive: Bool) {
        guard active.contains(interaction) != isActive else { return }
        let before = latest
        if isActive {
            active.append(interaction)
        } else {
            active.removeAll { $0 == interaction }
        }
        if latest != before { previous = before }
    }

    /// Compose's `ElevationDefaults`: 120ms into any state, 150ms back out of it, or 120 out of a
    /// hover. Nil is a snap, which is what being disabled and enabled again are.
    func elevationAnimation(isEnabled: Bool) -> Animation? {
        guard isEnabled else { return nil }
        if latest != nil { return ExpressiveEasing.legacy.animation(duration: 0.12) }
        guard let previous else { return nil }
        return Self.outgoing.animation(duration: previous == .hover ? 0.12 : 0.15)
    }

    /// `OutgoingSpecEasing`.
    private static let outgoing = ExpressiveEasing(0.4, 0, 0.6, 1)
}

/// What a surface is painted with. A colour is a stack of them, the lowest first, because Compose
/// composites some translucent roles over an opaque one and SwiftUI does that by drawing both.
struct ExpressiveSurfacePaint: Equatable {
    var container: [Color]
    /// The content's colour, which is also what the ripple is tinted with.
    var content: Color
    var outline: [Color] = []
    var outlineWidth: CGFloat = 1

    /// A container that draws nothing still casts a shadow on Android.
    var isClear: Bool { container.allSatisfy { $0 == .clear } }
}

extension View {
    /// Draws the container behind a component's content: the fill, the outline, the shadow of the
    /// state it is in and, on one that can be pressed, the state layer. Compose's `Surface`.
    ///
    /// - Parameters:
    ///   - isPressed: Nil for a surface that cannot be pressed at all, which always stands at
    ///     `elevation.resting` and always looks enabled.
    ///   - shapeAnimation: What a change of `shape` animates with. Colours never animate, whatever
    ///     the surrounding transaction says, because they do not on Android.
    func expressiveSurface(
        _ shape: ExpressiveCornerShape,
        paint: ExpressiveSurfacePaint,
        elevation: ExpressiveStateElevation,
        isPressed: Bool?,
        isDragged: Bool = false,
        shapeAnimation: Animation? = nil
    ) -> some View {
        modifier(
            ExpressiveMorphingSurface(
                shape: shape, target: shape, paint: paint, elevation: elevation,
                isPressed: isPressed, isDragged: isDragged
            )
        )
        .animation(shapeAnimation, value: shape)
    }

    /// The same in any shape. Its shape and its colours change with whatever animation the caller changes
    /// them in, if there is one.
    ///
    /// - Parameter tonalElevation: Added to the height of what it lies on, for a container that is
    ///   exactly `surface`.
    func expressiveSurface(
        anyShape shape: ExpressiveAnyShape,
        paint: ExpressiveSurfacePaint,
        elevation: ExpressiveStateElevation,
        tonalElevation: ExpressiveElevation = .level0,
        isPressed: Bool?,
        isDragged: Bool = false
    ) -> some View {
        modifier(
            ExpressiveSurfaceModifier(
                shape: shape, paint: paint, elevation: elevation, tonalElevation: tonalElevation,
                isPressed: isPressed, isDragged: isDragged
            )
        )
    }
}

/// `Animatable` so that the shape is the only thing here that moves on the shape's spring.
/// Everything inside is handed the shape as it is on this frame and told not to animate.
private struct ExpressiveMorphingSurface: ViewModifier, Animatable {
    var shape: ExpressiveCornerShape
    let target: ExpressiveCornerShape
    let paint: ExpressiveSurfacePaint
    let elevation: ExpressiveStateElevation
    let isPressed: Bool?
    let isDragged: Bool

    var animatableData: ExpressiveCornerShape.AnimatableData {
        get { shape.animatableData }
        set { shape.animatableData = newValue }
    }

    private struct Look: Equatable {
        let shape: ExpressiveCornerShape
        let paint: ExpressiveSurfacePaint
    }

    func body(content: Content) -> some View {
        content
            .modifier(
                ExpressiveSurfaceModifier(
                    shape: shape, paint: paint, elevation: elevation, tonalElevation: .level0,
                    isPressed: isPressed, isDragged: isDragged
                )
            )
            .animation(nil, value: Look(shape: target, paint: paint))
    }
}

private struct ExpressiveSurfaceModifier<S: Shape>: ViewModifier {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.expressiveTonalElevation) private var surroundingElevation
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.isFocused) private var isFocused
    @State private var interactions = ExpressiveInteractions()
    /// Behind `isEnabled` for the one update in which that changes, which is the one that snaps.
    @State private var wasEnabled = true

    let shape: S
    let paint: ExpressiveSurfacePaint
    let elevation: ExpressiveStateElevation
    let tonalElevation: ExpressiveElevation
    let isPressed: Bool?
    let isDragged: Bool

    /// `LocalAbsoluteTonalElevation` for what is in it. Nil where the tint is turned off.
    private var height: CGFloat? { surroundingElevation.map { $0 + tonalElevation.height } }

    func body(content: Content) -> some View {
        let content = layered(
            content.expressiveContentColor(paint.content).environment(\.expressiveTonalElevation, height)
        )
        .overlay { outline }
        // What a still surface is in may have the focus, and then draws the ring itself.
        if isPressed == nil { content } else { content.expressiveFocusRing(in: shape) }
    }

    @ViewBuilder
    private var outline: some View {
        if !paint.outline.isEmpty {
            // A stroke is centred on its path, and clipped to the half inside the edge.
            ZStack {
                ForEach(paint.outline.indices, id: \.self) { index in
                    shape.stroke(paint.outline[index], lineWidth: 2 * paint.outlineWidth)
                }
            }
            .clipShape(shape)
            .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private func layered<V: View>(_ content: V) -> some View {
        if let isPressed {
            let level = elevation.level(for: interactions.latest, isEnabled: isEnabled)
            content
                .expressiveStateLayer(
                    paint.content, underOutlineOf: shape,
                    isPressed: isPressed, isDragged: isDragged, isEnabled: isEnabled
                )
                .clipShape(shape)
                .background {
                    container(at: level)
                        // One that stands at one height in every state is only moved by the caller, who
                        // says whether that is animated.
                        .animation(
                            interactions.elevationAnimation(isEnabled: isEnabled && wasEnabled),
                            value: elevation.isConstant ? nil : level
                        )
                }
                .onHover { interactions.set(.hover, $0) }
                .onChange(of: isPressed) { interactions.set(.press, $0) }
                .onChange(of: isFocused) { interactions.set(.focus, $0) }
                .onChange(of: isDragged) { interactions.set(.drag, $0) }
                .onChange(of: isEnabled) { wasEnabled = $0 }
                .onAppear { interactions.set(.drag, isDragged) }
        } else {
            content
                .clipShape(shape)
                .background { container(at: elevation.resting) }
        }
    }

    private func container(at level: ExpressiveElevation) -> some View {
        ZStack {
            if !paint.isClear {
                ZStack {
                    ForEach(paint.container.indices, id: \.self) { index in
                        // `surface` with another role over it is not `surface` any more.
                        shape.fill(
                            paint.container.count == 1
                                ? colors.tinted(paint.container[index], at: height) : paint.container[index]
                        )
                    }
                }
                .expressiveElevation(level)
                .transition(.identity)
            } else if level != .level0 {
                // An outlined chip has no fill, and dragged it still throws a shadow around itself.
                // Android's shows through the chip as well, as a grey band inside the outline, which
                // is a flaw of its renderer. Here the shadow stops at the edge. The caster is a
                // little smaller than the hole, so that none of it is left on the hole's soft edge.
                shape
                    .fill(.black)
                    .padding(0.5)
                    .expressiveElevation(level)
                    .clipShape(Outside(shape: shape), style: FillStyle(eoFill: true))
                    .transition(.opacity)
            }
        }
    }
}

/// Everywhere around a shape and nowhere in it, as far out as the highest shadow falls.
private struct Outside<S: Shape>: Shape {
    let shape: S

    func path(in rect: CGRect) -> Path {
        var path = Path(rect.insetBy(dx: -40, dy: -40))
        path.addPath(shape.path(in: rect))
        return path
    }

    /// As the shape itself.
    @available(iOS 17.0, macOS 14.0, *)
    var layoutDirectionBehavior: LayoutDirectionBehavior { shape.layoutDirectionBehavior }
}

/// `AnyShape`, which still knows which way round it is. SwiftUI's does not: the leading corners of what
/// is in it are on the wrong side of a right-to-left phone.
struct ExpressiveAnyShape: Shape {
    private var shape: AnyShape
    /// A `LayoutDirectionBehavior`, which cannot be stored as one before iOS 17.
    private let behaviour: (any Sendable)?

    init<S: Shape>(_ shape: S) {
        self.shape = AnyShape(shape)
        if #available(iOS 17.0, macOS 14.0, *) {
            behaviour = shape.layoutDirectionBehavior
        } else {
            behaviour = nil
        }
    }

    var animatableData: AnyShape.AnimatableData {
        get { shape.animatableData }
        set { shape.animatableData = newValue }
    }

    func path(in rect: CGRect) -> Path { shape.path(in: rect) }

    func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize { shape.sizeThatFits(proposal) }

    @available(iOS 17.0, macOS 14.0, *)
    var layoutDirectionBehavior: LayoutDirectionBehavior { behaviour as? LayoutDirectionBehavior ?? .mirrors }
}
