import SwiftUI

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
            ExpressiveSurfaceModifier(
                shape: shape, target: shape, paint: paint, elevation: elevation,
                isPressed: isPressed, isDragged: isDragged
            )
        )
        .animation(shapeAnimation, value: shape)
    }
}

/// `Animatable` so that the shape is the only thing here that moves on the shape's spring.
/// Everything inside is handed the shape as it is on this frame and told not to animate.
private struct ExpressiveSurfaceModifier: ViewModifier, Animatable {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.isFocused) private var isFocused
    @State private var interactions = ExpressiveInteractions()
    /// Behind `isEnabled` for the one update in which that changes, which is the one that snaps.
    @State private var wasEnabled = true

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
        layered(content.expressiveContentColor(paint.content))
            .overlay {
                if !paint.outline.isEmpty {
                    ZStack {
                        ForEach(paint.outline.indices, id: \.self) { index in
                            shape.strokeBorder(paint.outline[index], lineWidth: paint.outlineWidth)
                        }
                    }
                    .allowsHitTesting(false)
                }
            }
            .animation(nil, value: Look(shape: target, paint: paint))
    }

    @ViewBuilder
    private func layered<V: View>(_ content: V) -> some View {
        if let isPressed {
            let level = elevation.level(for: interactions.latest, isEnabled: isEnabled)
            content
                .expressiveStateLayer(
                    paint.content, in: shape,
                    isPressed: isPressed, isDragged: isDragged, isEnabled: isEnabled
                )
                .clipShape(shape)
                .background {
                    container(at: level)
                        .animation(
                            interactions.elevationAnimation(isEnabled: isEnabled && wasEnabled), value: level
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
                        shape.fill(paint.container[index])
                    }
                }
                .expressiveElevation(level)
                .transition(.identity)
            } else if level != .level0 {
                // An outlined chip has no fill, and dragged it still throws a shadow around itself.
                // Android's shows through the chip as well, as a grey band inside the outline, which
                // is a flaw of its renderer. Here the shadow stops at the edge. The caster is a
                // little smaller than the hole, so that none of it is left on the hole's soft edge.
                shape.inset(by: 0.5)
                    .fill(.black)
                    .expressiveElevation(level)
                    .clipShape(Outside(shape: shape), style: FillStyle(eoFill: true))
                    .transition(.opacity)
            }
        }
    }
}

/// Everywhere around a shape and nowhere in it, as far out as the highest shadow falls.
private struct Outside: Shape {
    let shape: ExpressiveCornerShape

    func path(in rect: CGRect) -> Path {
        var path = Path(rect.insetBy(dx: -40, dy: -40))
        path.addPath(shape.path(in: rect))
        return path
    }
}
