import SwiftUI

/// The axis a step forward or back is taken along. `MaterialSharedAxis.X`, `Y` and `Z`.
public enum ExpressiveTransitionAxis: Hashable, Sendable {
    /// From the trailing edge towards the leading one. What Android does between two screens.
    case horizontal
    /// Upwards: the steps of something that scrolls or is stacked that way.
    case vertical
    /// Inwards: from a parent to its child.
    case depth
}

/// Whether a screen follows from the one before it or goes back to it.
public enum ExpressiveTransitionDirection: Hashable, Sendable {
    case forward
    case backward
}

private struct ExpressiveTransitionDirectionKey: EnvironmentKey {
    static let defaultValue = ExpressiveTransitionDirection.forward
}

public extension EnvironmentValues {
    /// Which way the transitions beneath this view are going.
    var expressiveTransitionDirection: ExpressiveTransitionDirection {
        get { self[ExpressiveTransitionDirectionKey.self] }
        set { self[ExpressiveTransitionDirectionKey.self] = newValue }
    }
}

public extension View {
    /// Says which way the transitions beneath this view are going. Put it on what the screens are
    /// in, not on the screens:
    ///
    /// ```swift
    /// ZStack {
    ///     if step == 0 { Address().transition(.expressiveSharedAxis()) }
    ///     else { Payment().transition(.expressiveSharedAxis()) }
    /// }
    /// .expressiveTransitionDirection(isGoingBack ? .backward : .forward)
    /// ```
    ///
    /// It is not a parameter of the transition because a view on its way out keeps the transition it
    /// was last drawn with, and so would leave in the direction of the step before.
    func expressiveTransitionDirection(_ direction: ExpressiveTransitionDirection) -> some View {
        environment(\.expressiveTransitionDirection, direction)
    }
}

// MARK: - The curves

/// The pairs of curve and duration Material suggests, for `withAnimation` around whatever has to move
/// in step with a transition.
public extension Animation {
    /// Emphasized over 500ms: something that is on the screen before and after.
    static let expressiveEmphasized = ExpressiveEmphasizedCurve.animation(duration: ExpressiveDuration.long2)
    /// Emphasized decelerate over 400ms: something arriving.
    static let expressiveEmphasizedDecelerate =
        ExpressiveEasing.emphasizedDecelerate.animation(duration: ExpressiveDuration.medium4)
    /// Emphasized accelerate over 200ms: something leaving for good.
    static let expressiveEmphasizedAccelerate =
        ExpressiveEasing.emphasizedAccelerate.animation(duration: ExpressiveDuration.short4)
    /// Standard over 300ms: the same as ``expressiveEmphasized`` for something small.
    static let expressiveStandard =
        ExpressiveEasing.standard.animation(duration: ExpressiveDuration.medium2)
    /// Standard decelerate over 250ms: something small arriving.
    static let expressiveStandardDecelerate =
        ExpressiveEasing.standardDecelerate.animation(duration: ExpressiveDuration.medium1)
    /// Standard accelerate over 200ms: something small leaving for good.
    static let expressiveStandardAccelerate =
        ExpressiveEasing.standardAccelerate.animation(duration: ExpressiveDuration.short4)
    /// Emphasized over 450ms: one screen giving way to another, by ``SwiftUI/AnyTransition/expressiveSharedAxis(_:)``
    /// or ``SwiftUI/AnyTransition/expressiveFadeThrough``.
    static let expressiveScreenChange = ExpressiveEmphasizedCurve.animation(duration: ExpressiveDuration.long1)
}

/// Material's emphasized curve as Android's views have it, `m3_sys_motion_easing_emphasized`: 40% of
/// the way in the first sixth of the time on ``ExpressiveEasing/emphasizedAccelerate``, and the rest on
/// ``ExpressiveEasing/emphasizedDecelerate``.
///
/// Compose makes do with the single cubic of ``ExpressiveEasing/emphasized``, which is as much as 17%
/// of the way behind it a quarter of the time in. So does this before iOS 17 and macOS 14, where an
/// animation cannot be made of two.
enum ExpressiveEmphasizedCurve {
    static func animation(duration: TimeInterval) -> Animation {
        if #available(iOS 17.0, macOS 14.0, *) {
            return Animation(ExpressiveEmphasizedAnimation(duration: duration))
        }
        return ExpressiveEasing.emphasized.animation(duration: duration)
    }

    static func position(at time: Double) -> Double {
        let (turn, reached) = (1.0 / 6, 0.4)
        return time < turn
            ? reached * ExpressiveEasing.emphasizedAccelerate(time / turn)
            : reached + (1 - reached) * ExpressiveEasing.emphasizedDecelerate((time - turn) / (1 - turn))
    }
}

@available(iOS 17.0, macOS 14.0, *)
private struct ExpressiveEmphasizedAnimation: CustomAnimation {
    let duration: TimeInterval

    func animate<V: VectorArithmetic>(value: V, time: TimeInterval, context: inout AnimationContext<V>) -> V? {
        time < duration ? value.scaled(by: ExpressiveEmphasizedCurve.position(at: time / duration)) : nil
    }
}

// MARK: - The transitions

/// Each of these brings its own curve and time, so it runs right inside a plain `withAnimation`, in
/// another curve's, and in none at all.
public extension AnyTransition {
    /// Forward and backward: from one step to the next, or into a level below and out of it again.
    ///
    /// Both screens slide 30pt the same way while the old one fades out and then the new one fades
    /// in. ``SwiftUI/View/expressiveTransitionDirection(_:)`` says which way.
    static func expressiveSharedAxis(_ axis: ExpressiveTransitionAxis = .horizontal) -> AnyTransition {
        screens(.sharedAxis(axis), .expressiveScreenChange)
    }

    /// Top level: between the destinations of a navigation bar, which have nothing to do with each
    /// other. The old screen fades out, and then the new one fades in while growing the last 8%.
    static var expressiveFadeThrough: AnyTransition {
        screens(.topLevel, .expressiveScreenChange)
    }

    /// Lateral: between peers, such as the pages of a set of tabs. They slide the whole width as one,
    /// with no fade, so each must be as wide as the space it slides in.
    static var expressiveLateral: AnyTransition {
        screens(.lateral, .expressiveEmphasized)
    }

    /// Enter and exit within the screen: something that opens out of `edge` and folds back into it,
    /// fading as it does.
    ///
    /// The edge is the one nearest the edge of the screen, or nearest whatever opened it.
    ///
    /// - Parameter cornerRadius: The corners of what is opening, so that its far side is round while
    ///   it moves and not cut off straight.
    static func expressiveExpand(from edge: Edge, cornerRadius: ExpressiveCorner = .none) -> AnyTransition {
        func half(isArriving: Bool) -> AnyTransition {
            .modifier(
                active: ExpressiveExpandModifier(
                    presence: 0, isArriving: isArriving, edge: edge, corner: cornerRadius
                ),
                identity: ExpressiveExpandModifier(
                    presence: 1, isArriving: isArriving, edge: edge, corner: cornerRadius
                )
            )
        }
        return .asymmetric(
            insertion: half(isArriving: true).animation(.expressiveEmphasizedDecelerate),
            removal: half(isArriving: false).animation(.expressiveEmphasizedAccelerate)
        )
    }

    /// Enter and exit beyond the screen: something that slides in over `edge` and out again, such as
    /// a bar or a drawer.
    ///
    /// - Parameter isTemporary: Whether it is only out of the way and will be back, as a bar that
    ///   hides while the page scrolls is. It then leaves on the curve of something still on the
    ///   screen, because in the reader's mind it is.
    static func expressiveSlide(from edge: Edge, isTemporary: Bool = false) -> AnyTransition {
        let slide = AnyTransition.modifier(
            active: ExpressiveSlideModifier(presence: 0, edge: edge),
            identity: ExpressiveSlideModifier(presence: 1, edge: edge)
        )
        return .asymmetric(
            insertion: slide.animation(.expressiveEmphasizedDecelerate),
            removal: slide.animation(isTemporary ? .expressiveEmphasized : .expressiveEmphasizedAccelerate)
        )
    }

    private static func screens(_ pattern: ExpressiveTransitionPattern, _ animation: Animation) -> AnyTransition {
        func half(isArriving: Bool) -> AnyTransition {
            .modifier(
                active: ExpressiveScreenModifier(presence: 0, isArriving: isArriving, pattern: pattern),
                identity: ExpressiveScreenModifier(presence: 1, isArriving: isArriving, pattern: pattern)
            )
        }
        return AnyTransition.asymmetric(insertion: half(isArriving: true), removal: half(isArriving: false))
            .animation(animation)
    }
}

// MARK: - The modifiers

/// Between two whole screens. One of these is there for arriving and another for leaving, one inside
/// the other, so a screen that is sent away before it has arrived carries on from where it is.
struct ExpressiveScreenModifier: ViewModifier, Animatable {
    @Environment(\.expressiveTransitionDirection) private var direction
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var course = ExpressiveCourse()

    var presence: Double
    let isArriving: Bool
    let pattern: ExpressiveTransitionPattern

    var animatableData: Double {
        get { presence }
        set { presence = newValue }
    }

    func body(content: Content) -> some View {
        let frame = ExpressiveTransitionFrame.at(
            presence, isArriving: isArriving, pattern: pattern,
            direction: course.direction(direction, isUnderWay: presence < 1),
            reducesMotion: reduceMotion
        )
        return content.modifier(
            ExpressiveStill(
                opacity: frame.opacity,
                placement: ExpressivePlacement(scale: frame.scale, offset: frame.offset, travel: frame.travel)
            )
            .unanimated()
        )
    }
}

/// Holds the direction a screen set off in. Turning back half way changes the direction for
/// everything beneath, and a screen that was already moving would jump to the other side.
///
/// A class, so that writing it down does not draw anything again.
final class ExpressiveCourse {
    private var setOff: ExpressiveTransitionDirection?

    func direction(
        _ current: ExpressiveTransitionDirection, isUnderWay: Bool
    ) -> ExpressiveTransitionDirection {
        if !isUnderWay { setOff = nil } else if setOff == nil { setOff = current }
        return setOff ?? current
    }
}

/// One frame of a transition, as it is and not on its way to being it.
///
/// It fades as one picture, as an Android view does. Left to itself SwiftUI fades each thing in a view
/// on its own, and then a card shows through the photograph on it.
struct ExpressiveStill: ViewModifier {
    var opacity: Double = 1
    var placement = ExpressivePlacement()

    func body(content: Content) -> some View {
        content.compositingGroup().opacity(opacity).modifier(placement.ignoredByLayout())
    }
}

extension ViewModifier {
    /// This modifier without an animation of its own.
    ///
    /// A transition's curve is on every update beneath it, the ones it makes itself included. An
    /// `opacity` set afresh each frame would start out on that curve each time and never catch up.
    /// Only the modifier is meant: what it is applied to animates as it likes.
    func unanimated() -> some ViewModifier {
        transaction { $0.animation = nil }
    }
}

/// Where a view is drawn, as opposed to where it is.
///
/// Used with `ignoredByLayout()`, always. SwiftUI works the safe areas out again wherever `offset`
/// and `scaleEffect` put a view, so a background that reaches under the status bar would let go of
/// it as soon as the screen moved, and scroll views would shift their content.
struct ExpressivePlacement: GeometryEffect {
    var scale: CGFloat = 1
    /// What the scale leaves in its place, as a share of the view's size.
    var anchor = UnitPoint.center
    var offset = CGSize.zero
    /// More offset, as a share of the view's size.
    var travel = CGSize.zero

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(
            CGAffineTransform(
                a: scale, b: 0, c: 0, d: scale,
                tx: size.width * (anchor.x * (1 - scale) + travel.width) + offset.width,
                ty: size.height * (anchor.y * (1 - scale) + travel.height) + offset.height
            )
        )
    }
}

struct ExpressiveExpandModifier: ViewModifier, Animatable {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection

    var presence: Double
    let isArriving: Bool
    let edge: Edge
    let corner: ExpressiveCorner

    var animatableData: Double {
        get { presence }
        set { presence = newValue }
    }

    func body(content: Content) -> some View {
        content
            .clipShape(
                ExpressiveRevealShape(
                    edge: edge.cgRectEdge(layoutDirection), corner: corner,
                    fraction: reduceMotion ? 1 : presence
                )
            )
            .modifier(
                ExpressiveStill(
                    opacity: reduceMotion ? min(max(presence, 0), 1) : Self.opacity(presence, isArriving: isArriving)
                )
                .unanimated()
            )
    }

    /// `MaterialFade`: in over the first 30% of the way, and out over all of it.
    static let fadeInEnd = 0.3

    static func opacity(_ presence: Double, isArriving: Bool) -> Double {
        min(max(isArriving ? presence / fadeInEnd : presence, 0), 1)
    }
}

/// The part of a container that is open so far, growing out of one edge.
struct ExpressiveRevealShape: Shape {
    var edge: CGRectEdge
    var corner: ExpressiveCorner
    var fraction: CGFloat

    /// How far a raised container's shadow reaches outside it. The opening goes on over that once it
    /// has passed the far side, so that the shadow does not arrive all at once at the end.
    static let shadowReach: CGFloat = 16

    func path(in rect: CGRect) -> Path {
        guard fraction < 1 else {
            return Path(rect.insetBy(dx: -CGFloat.expressiveUnbounded, dy: -CGFloat.expressiveUnbounded))
        }
        let length = edge == .minXEdge || edge == .maxXEdge ? rect.width : rect.height
        let reach = (length + Self.shadowReach) * max(fraction, 0)
        let open = rect.divided(atDistance: min(reach, length), from: edge).slice
        let margin = max(reach - length, 0)
        let radius = corner.radius(minimumSide: min(open.width, open.height))
        return ExpressiveCornerShape(.points(radius > 0 ? radius + margin : 0))
            .path(in: open.insetBy(dx: -margin, dy: -margin))
    }

    /// `edge` is a side of the screen already, so nothing is left to mirror.
    @available(iOS 17.0, macOS 14.0, *)
    var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }
}

extension CGFloat {
    /// Further than anything on a screen reaches. Core Graphics' own infinite rectangle comes out of
    /// a transform as nonsense.
    static let expressiveUnbounded: CGFloat = 10_000
}

extension Edge {
    /// `share` of the way out over this edge, for something of `size` standing on `safeArea`.
    func offset(_ share: CGFloat, size: CGSize, safeArea: EdgeInsets) -> CGSize {
        switch self {
        case .top: return CGSize(width: 0, height: -share * (size.height + safeArea.top))
        case .bottom: return CGSize(width: 0, height: share * (size.height + safeArea.bottom))
        case .leading: return CGSize(width: -share * (size.width + safeArea.leading), height: 0)
        case .trailing: return CGSize(width: share * (size.width + safeArea.trailing), height: 0)
        }
    }

    func cgRectEdge(_ direction: LayoutDirection) -> CGRectEdge {
        switch self {
        case .top: return .minYEdge
        case .bottom: return .maxYEdge
        case .leading: return direction == .leftToRight ? .minXEdge : .maxXEdge
        case .trailing: return direction == .leftToRight ? .maxXEdge : .minXEdge
        }
    }
}

struct ExpressiveSlideModifier: ViewModifier, Animatable {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var presence: Double
    let edge: Edge

    var animatableData: Double {
        get { presence }
        set { presence = newValue }
    }

    func body(content: Content) -> some View {
        content.modifier(
            ExpressiveSlideEffect(
                away: reduceMotion ? 0 : CGFloat(1 - presence), edge: edge,
                opacity: reduceMotion ? min(max(presence, 0), 1) : 1
            )
            .unanimated()
        )
    }
}

/// Out over an edge by the view's own length and the safe area it stands on, whose background would
/// otherwise still be there once the rest had gone.
private struct ExpressiveSlideEffect: ViewModifier {
    let away: CGFloat
    let edge: Edge
    let opacity: Double

    func body(content: Content) -> some View {
        if #available(iOS 17.0, macOS 14.0, *) {
            content.compositingGroup().opacity(opacity).visualEffect { [edge, away] view, proxy in
                view.offset(edge.offset(away, size: proxy.size, safeArea: proxy.safeAreaInsets))
            }
        } else {
            let travel = edge.offset(away, size: CGSize(width: 1, height: 1), safeArea: EdgeInsets())
            content.modifier(ExpressiveStill(opacity: opacity, placement: ExpressivePlacement(travel: travel)))
        }
    }
}
