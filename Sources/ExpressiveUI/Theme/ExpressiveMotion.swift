import SwiftUI

/// Material 3 Expressive's motion scheme, which is where the snap comes from.
///
/// These are the *expressive* scheme's six springs as plain constants, for code that has no
/// environment to read. Inside a view read `@Environment(\.expressiveMotion)` instead: that is the
/// scheme in effect, which an app can switch to ``ExpressiveMotionScheme/standard``.
public enum ExpressiveMotion {
    /// `SpringDefaultSpatial`: damping 0.8, stiffness 380.
    public static let defaultSpatial = ExpressiveMotionScheme.expressive.defaultSpatial
    /// `SpringFastSpatial`: damping 0.6, stiffness 800. What a button group's press uses.
    public static let fastSpatial = ExpressiveMotionScheme.expressive.fastSpatial
    /// `SpringSlowSpatial`: damping 0.8, stiffness 200.
    public static let slowSpatial = ExpressiveMotionScheme.expressive.slowSpatial

    /// `SpringDefaultEffects`: damping 1.0, stiffness 1600.
    public static let defaultEffects = ExpressiveMotionScheme.expressive.defaultEffects
    /// `SpringFastEffects`: damping 1.0, stiffness 3800. Colour changes land in about a tenth of a
    /// second, which is what reads as instant without cutting.
    public static let fastEffects = ExpressiveMotionScheme.expressive.fastEffects
    /// `SpringSlowEffects`: damping 1.0, stiffness 800.
    public static let slowEffects = ExpressiveMotionScheme.expressive.slowEffects
}

/// A spring the way Compose writes one: a damping ratio and a stiffness, for a unit mass.
public struct ExpressiveSpring: Equatable, Sendable {
    /// 1 settles without overshooting; less than 1 overshoots.
    public var dampingRatio: Double
    /// How hard the spring pulls. The higher it is, the sooner the thing arrives.
    public var stiffness: Double

    public init(dampingRatio: Double, stiffness: Double) {
        self.dampingRatio = dampingRatio
        self.stiffness = stiffness
    }

    /// The first of the two numbers SwiftUI's spring takes: the undamped period, `2π / √stiffness`.
    public var response: Double { 2 * .pi / stiffness.squareRoot() }

    /// The spring as SwiftUI animates with it. The damping ratio is the damping fraction unchanged.
    public var animation: Animation {
        .spring(response: response, dampingFraction: dampingRatio)
    }
}

/// The six springs every component animates with, named by role rather than by component.
///
/// Compose does not hand-tune a spring per component: it names six, and every component asks for one
/// of them. The scheme is a property of the theme, and there are two of them:
///
/// ```swift
/// ContentView()
///     .expressiveMotion(.standard)
/// ```
///
/// ``expressive`` is what this library uses until told otherwise, and what `MaterialExpressiveTheme`
/// uses: its spatial springs overshoot. ``standard`` is what a plain `MaterialTheme` uses, so it is
/// the one to pick to sit beside an Android app that never opted into Expressive: it arrives sooner
/// and settles without a visible bounce.
///
/// The split that matters is *spatial* against *effects*. Anything that moves or resizes gets a
/// spatial spring. Anything that only changes colour or opacity gets an effects spring, which is
/// critically damped and faster — a colour that eases as slowly as a movement reads as a fade, and
/// fading is what makes a control feel soft when the Android one does not. The effects springs are
/// the same in both schemes.
public struct ExpressiveMotionScheme: Equatable, Sendable {
    public var defaultSpatialSpring: ExpressiveSpring
    public var fastSpatialSpring: ExpressiveSpring
    public var slowSpatialSpring: ExpressiveSpring
    public var defaultEffectsSpring: ExpressiveSpring
    public var fastEffectsSpring: ExpressiveSpring
    public var slowEffectsSpring: ExpressiveSpring

    /// The effects springs default to the ones both of Material's schemes share.
    public init(
        defaultSpatial: ExpressiveSpring,
        fastSpatial: ExpressiveSpring,
        slowSpatial: ExpressiveSpring,
        defaultEffects: ExpressiveSpring = ExpressiveSpring(dampingRatio: 1, stiffness: 1600),
        fastEffects: ExpressiveSpring = ExpressiveSpring(dampingRatio: 1, stiffness: 3800),
        slowEffects: ExpressiveSpring = ExpressiveSpring(dampingRatio: 1, stiffness: 800)
    ) {
        defaultSpatialSpring = defaultSpatial
        fastSpatialSpring = fastSpatial
        slowSpatialSpring = slowSpatial
        defaultEffectsSpring = defaultEffects
        fastEffectsSpring = fastEffects
        slowEffectsSpring = slowEffects
    }

    /// `ExpressiveMotionTokens`, Compose's `MotionScheme.expressive()`.
    public static let expressive = ExpressiveMotionScheme(
        defaultSpatial: ExpressiveSpring(dampingRatio: 0.8, stiffness: 380),
        fastSpatial: ExpressiveSpring(dampingRatio: 0.6, stiffness: 800),
        slowSpatial: ExpressiveSpring(dampingRatio: 0.8, stiffness: 200)
    )

    /// `StandardMotionTokens`, Compose's `MotionScheme.standard()`.
    public static let standard = ExpressiveMotionScheme(
        defaultSpatial: ExpressiveSpring(dampingRatio: 0.9, stiffness: 700),
        fastSpatial: ExpressiveSpring(dampingRatio: 0.9, stiffness: 1400),
        slowSpatial: ExpressiveSpring(dampingRatio: 0.9, stiffness: 300)
    )

    /// For something that moves or resizes and covers part of the screen.
    public var defaultSpatial: Animation { defaultSpatialSpring.animation }
    /// For a small thing that moves or resizes: a press, a thumb, an indicator.
    public var fastSpatial: Animation { fastSpatialSpring.animation }
    /// For something that moves across the whole screen.
    public var slowSpatial: Animation { slowSpatialSpring.animation }
    /// For a colour or an opacity changing alongside a `defaultSpatial` movement.
    public var defaultEffects: Animation { defaultEffectsSpring.animation }
    /// For a colour or an opacity changing on a small thing.
    public var fastEffects: Animation { fastEffectsSpring.animation }
    /// For a colour or an opacity changing across the whole screen.
    public var slowEffects: Animation { slowEffectsSpring.animation }
}

private struct ExpressiveMotionKey: EnvironmentKey {
    static let defaultValue = ExpressiveMotionScheme.expressive
}

public extension EnvironmentValues {
    /// The motion scheme components animate with. ``ExpressiveMotionScheme/expressive`` unless an
    /// ancestor said otherwise.
    var expressiveMotion: ExpressiveMotionScheme {
        get { self[ExpressiveMotionKey.self] }
        set { self[ExpressiveMotionKey.self] = newValue }
    }
}

public extension View {
    /// Animates every ExpressiveUI component beneath this view with `scheme`.
    ///
    /// Apply it once near the root, next to `expressiveColors(_:)`.
    func expressiveMotion(_ scheme: ExpressiveMotionScheme) -> some View {
        environment(\.expressiveMotion, scheme)
    }
}

/// Material's easing curves, for the few movements that are timed rather than sprung: a tooltip, a
/// ripple, a transition between two screens.
///
/// ```swift
/// withAnimation(ExpressiveEasing.emphasizedDecelerate.animation(duration: ExpressiveDuration.medium4)) {
///     ...
/// }
/// ```
public struct ExpressiveEasing: Equatable, Sendable {
    public var x1, y1, x2, y2: Double

    public init(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) {
        self.x1 = x1
        self.y1 = y1
        self.x2 = x2
        self.y2 = y2
    }

    /// `EasingEmphasizedCubicBezier`.
    public static let emphasized = ExpressiveEasing(0.2, 0, 0, 1)
    /// `EasingEmphasizedAccelerateCubicBezier`, for something leaving the screen for good.
    public static let emphasizedAccelerate = ExpressiveEasing(0.3, 0, 0.8, 0.15)
    /// `EasingEmphasizedDecelerateCubicBezier`, for something arriving.
    public static let emphasizedDecelerate = ExpressiveEasing(0.05, 0.7, 0.1, 1)
    /// `EasingStandardCubicBezier`.
    public static let standard = ExpressiveEasing(0.2, 0, 0, 1)
    /// `EasingStandardAccelerateCubicBezier`.
    public static let standardAccelerate = ExpressiveEasing(0.3, 0, 1, 1)
    /// `EasingStandardDecelerateCubicBezier`.
    public static let standardDecelerate = ExpressiveEasing(0, 0, 0, 1)
    /// `EasingLegacyCubicBezier`, which Compose calls `FastOutSlowInEasing`.
    public static let legacy = ExpressiveEasing(0.4, 0, 0.2, 1)
    /// `EasingLegacyAccelerateCubicBezier`, which Compose calls `FastOutLinearInEasing`.
    public static let legacyAccelerate = ExpressiveEasing(0.4, 0, 1, 1)
    /// `EasingLegacyDecelerateCubicBezier`, which Compose calls `LinearOutSlowInEasing`.
    public static let legacyDecelerate = ExpressiveEasing(0, 0, 0.2, 1)

    /// This curve over `duration` seconds.
    public func animation(duration: Double) -> Animation {
        .timingCurve(x1, y1, x2, y2, duration: duration)
    }

    /// The eased position at `fraction` of the way through, for code that draws its own frames.
    public func callAsFunction(_ fraction: Double) -> Double {
        ExpressiveCubicBezier(x1: x1, y1: y1, x2: x2, y2: y2)(fraction)
    }
}

/// Material's duration scale, in seconds.
public enum ExpressiveDuration {
    public static let short1 = 0.05
    public static let short2 = 0.1
    public static let short3 = 0.15
    public static let short4 = 0.2
    public static let medium1 = 0.25
    public static let medium2 = 0.3
    public static let medium3 = 0.35
    public static let medium4 = 0.4
    public static let long1 = 0.45
    public static let long2 = 0.5
    public static let long3 = 0.55
    public static let long4 = 0.6
    public static let extraLong1 = 0.7
    public static let extraLong2 = 0.8
    public static let extraLong3 = 0.9
    public static let extraLong4 = 1.0
}
