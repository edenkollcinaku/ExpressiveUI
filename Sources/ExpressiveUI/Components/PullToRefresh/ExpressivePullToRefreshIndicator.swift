// A port of the indicators in `PullToRefresh.kt` from androidx.compose.material3 1.5.0-rc01,
// Copyright 2023 The Android Open Source Project, Apache License 2.0.

import SwiftUI

/// Material's pull to refresh indicator — `PullToRefreshDefaults.Indicator`.
///
/// An arc winds up and grows an arrowhead as the pull nears the threshold, darkens when it gets
/// there, and gives way to a spinner while refreshing.
///
/// It is what ``SwiftUI/View/expressivePullToRefresh(isRefreshing:isEnabled:threshold:animation:accessibilityLabel:onRefresh:)``
/// draws. Make one yourself to give it other colours:
///
/// ```swift
/// .expressivePullToRefresh(isRefreshing: isLoading, onRefresh: load) { state in
///     ExpressivePullToRefreshIndicator(state, color: .white, containerColor: .indigo)
/// }
/// ```
public struct ExpressivePullToRefreshIndicator: View {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.expressiveMotion) private var motion

    private let state: ExpressivePullToRefreshState
    private let color: Color?
    private let containerColor: Color?
    private let accessibilityLabel: LocalizedStringKey

    /// - Parameters:
    ///   - state: the state of the pull.
    ///   - color: the arc, the arrow and the spinner. The theme's `onSurfaceVariant` if `nil`.
    ///   - containerColor: the circle under them. The theme's `surfaceContainerHigh` if `nil`.
    ///   - accessibilityLabel: what is read out in front of how far the pull has got, and while
    ///     refreshing.
    public init(
        _ state: ExpressivePullToRefreshState,
        color: Color? = nil,
        containerColor: Color? = nil,
        accessibilityLabel: LocalizedStringKey = "Refreshing"
    ) {
        self.state = state
        self.color = color
        self.containerColor = containerColor
        self.accessibilityLabel = accessibilityLabel
    }

    public var body: some View {
        let color = color ?? colors.onSurfaceVariant
        ExpressivePullToRefreshIndicatorBox(state, containerColor: containerColor) {
            ZStack {
                Arrow(progress: state.distanceFraction, color: color)
                    .animation(motion.defaultEffects, value: state.distanceFraction >= 1)
                    .opacity(state.isRefreshing ? 0 : 1)
                    .progressAccessibility(label: accessibilityLabel, progress: state.distanceFraction)
                    .accessibilityHidden(state.isRefreshing || state.distanceFraction <= 0)
                if state.isRefreshing {
                    ExpressiveCircularProgressIndicator(
                        size: 16, color: color, strokeWidth: 2.5, accessibilityLabel: accessibilityLabel
                    )
                    .transition(.opacity)
                }
            }
            .animation(motion.defaultEffects, value: state.isRefreshing)
        }
    }
}

/// The pull to refresh indicator with Expressive's morphing shape —
/// `PullToRefreshDefaults.LoadingIndicator`.
///
/// The shape turns from a circle into a burst on the way to the threshold, turns back on itself
/// beyond it, and goes through the seven loading shapes while refreshing.
///
/// ```swift
/// .expressivePullToRefresh(isRefreshing: isLoading, onRefresh: load) { state in
///     ExpressivePullToRefreshLoadingIndicator(state)
/// }
/// ```
public struct ExpressivePullToRefreshLoadingIndicator: View {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.expressiveMotion) private var motion

    private let state: ExpressivePullToRefreshState
    private let color: Color?
    private let containerColor: Color?
    private let elevation: ExpressiveElevation
    private let accessibilityLabel: LocalizedStringKey

    /// - Parameters:
    ///   - state: the state of the pull.
    ///   - color: the shape. The theme's `onPrimaryContainer` if `nil`.
    ///   - containerColor: the circle under it. The theme's `primaryContainer` if `nil`.
    ///   - elevation: the shadow under the circle once it is in sight. None unless given.
    ///   - accessibilityLabel: what is read out in front of how far the pull has got, and while
    ///     refreshing.
    public init(
        _ state: ExpressivePullToRefreshState,
        color: Color? = nil,
        containerColor: Color? = nil,
        elevation: ExpressiveElevation = .level0,
        accessibilityLabel: LocalizedStringKey = "Refreshing"
    ) {
        self.state = state
        self.color = color
        self.containerColor = containerColor
        self.elevation = elevation
        self.accessibilityLabel = accessibilityLabel
    }

    public var body: some View {
        let container = containerColor ?? colors.primaryContainer
        ExpressivePullToRefreshIndicatorBox(state, size: 48, containerColor: container, elevation: elevation) {
            ZStack {
                pulled(on: container)
                    .opacity(state.isRefreshing ? 0 : 1)
                    .accessibilityHidden(state.isRefreshing || state.distanceFraction <= 0)
                if state.isRefreshing {
                    ExpressiveLoadingIndicator(
                        contained: true, color: color, containerColor: container,
                        accessibilityLabel: accessibilityLabel
                    )
                    .transition(.opacity)
                }
            }
            .animation(motion.defaultEffects, value: state.isRefreshing)
        }
    }

    /// The progress stops at the threshold and the pull does not, so what is beyond it goes on
    /// turning the shape. It is turned as it is drawn: a `rotationEffect` would turn the pixels, and
    /// soften its edge.
    private func pulled(on container: Color) -> ExpressiveLoadingIndicator {
        var indicator = ExpressiveLoadingIndicator(
            progress: state.distanceFraction, contained: true, color: color, containerColor: container,
            accessibilityLabel: accessibilityLabel
        )
        indicator.extraTurn = -max(0, state.distanceFraction - 1) * 180
        return indicator
    }
}

/// The circle a pull brings down from above the content — `PullToRefreshDefaults.IndicatorBox`.
///
/// Put your own indicator in it. The box looks after its place, and after not being seen above the
/// top edge.
public struct ExpressivePullToRefreshIndicatorBox<Content: View>: View {
    @Environment(\.expressiveColors) private var colors

    private let state: ExpressivePullToRefreshState
    private let size: CGFloat
    private let maxDistance: CGFloat
    private let shape: ExpressiveAnyShape
    private let containerColor: Color?
    private let elevation: ExpressiveElevation
    private let content: Content

    /// - Parameters:
    ///   - state: the state of the pull.
    ///   - size: how wide and tall the box is.
    ///   - maxDistance: how far down its lower edge is at the threshold. The threshold if `nil`.
    ///   - shape: the shape of the box, to which its content is clipped.
    ///   - containerColor: the fill of the box. The theme's `surfaceContainerHigh` if `nil`.
    ///   - elevation: the shadow under the box, which it has only while it is in sight.
    ///   - content: the indicator, in the middle of the box.
    public init(
        _ state: ExpressivePullToRefreshState,
        size: CGFloat = 40,
        maxDistance: CGFloat? = nil,
        shape: some Shape = ExpressiveCornerShape(.full),
        containerColor: Color? = nil,
        elevation: ExpressiveElevation = .level2,
        @ViewBuilder content: () -> Content
    ) {
        self.state = state
        self.size = size
        self.maxDistance = maxDistance ?? state.threshold
        self.shape = ExpressiveAnyShape(shape)
        self.containerColor = containerColor
        self.elevation = elevation
        self.content = content()
    }

    public var body: some View {
        let isInSight = state.distanceFraction > 0 || state.isRefreshing
        content
            .frame(width: size, height: size)
            .clipShape(shape)
            .background {
                shape
                    .fill(containerColor ?? colors.surfaceContainerHigh)
                    .expressiveElevation(isInSight ? elevation : .level0)
            }
            .modifier(Lowered(by: state.distanceFraction * maxDistance - size))
            .clipShape(BelowTheTop())
    }

    /// Moves the box and what is in it as one. An `offset` leaves it to each part to get to its new
    /// place with whatever animation that part has, and an arrow that darkens at the threshold would
    /// come trailing after its circle.
    private struct Lowered: GeometryEffect {
        let distance: CGFloat

        init(by distance: CGFloat) { self.distance = distance }

        func effectValue(size: CGSize) -> ProjectionTransform {
            ProjectionTransform(CGAffineTransform(translationX: 0, y: distance))
        }
    }

    /// Everything but what is above the top edge, however far to the sides or below.
    private struct BelowTheTop: Shape {
        func path(in rect: CGRect) -> Path {
            Path(CGRect(x: rect.minX - 1000, y: rect.minY, width: rect.width + 2000, height: 4000))
        }
    }
}

// MARK: - The arrow

/// `CircularArrowProgressIndicator`: an arc that winds up with an arrow on the end of it.
private struct Arrow: View, Animatable {
    var progress: Double
    var alpha: Double
    let color: Color

    init(progress: Double, color: Color) {
        self.progress = progress
        self.alpha = progress >= 1 ? 1 : 0.3
        self.color = color
    }

    /// The alpha alone. The progress is already here frame by frame, and must not lag behind the
    /// finger.
    var animatableData: Double {
        get { alpha }
        set { alpha = newValue }
    }

    var body: some View {
        let arrow = ExpressivePullArrow(progress: progress)
        let color = color.opacity(alpha)
        return Canvas { context, size in
            let stroke = StrokeStyle(lineWidth: ExpressivePullArrow.strokeWidth)
            context.stroke(arrow.arc(in: size), with: .color(color), style: stroke)
            context.stroke(arrow.head(in: size), with: .color(color), style: stroke)
        }
        // It takes up the 16pt of the spinner, and the arrowhead reaches out of them.
        .frame(width: 32, height: 32)
        .padding(-8)
    }
}

/// `ArrowValues` and what is drawn from them.
struct ExpressivePullArrow {
    static let strokeWidth: CGFloat = 2.5
    /// The middle of the stroke: `ArcRadius` and half of `StrokeWidth`.
    static let radius: CGFloat = 5.5 + strokeWidth / 2

    /// Degrees clockwise from the trailing edge.
    let start: Double
    let end: Double
    /// How much of the arrowhead there is.
    let scale: Double

    init(progress: Double) {
        // Nothing happens over the first 40% of the pull. The arc is not in sight yet.
        let wound = max(min(1, progress) - 0.4, 0) * 5 / 3
        let turns = (-0.25 + 0.4 * wound + ExpressivePull.tension(at: max(1, progress))) * 0.5
        self.start = turns * 360
        self.end = (turns + wound * 0.8) * 360
        self.scale = min(1, wound)
    }

    func arc(in size: CGSize) -> Path {
        guard end > start else { return Path() }
        return Path { path in
            path.addArc(
                center: CGPoint(x: size.width / 2, y: size.height / 2), radius: Self.radius,
                startAngle: .degrees(start), endAngle: .degrees(end), clockwise: false
            )
        }
    }

    /// Two strokes of a V, 10 by 5, at the end of the arc.
    func head(in size: CGSize) -> Path {
        guard scale > 0 else { return Path() }
        let centre = CGPoint(x: size.width / 2, y: size.height / 2)
        let half = 5 * scale
        // Turned back a little from the end of the arc. Compose takes the stroke's width in pixels
        // for the degrees, so the angle depends on the screen; this is what it is at three to the
        // point.
        let angle = Angle.degrees(end - Self.strokeWidth * 3)
        let turn = CGAffineTransform(translationX: centre.x, y: centre.y)
            .rotated(by: angle.radians)
            .translatedBy(x: Self.radius - half, y: -Self.strokeWidth)
        return Path { path in
            path.move(to: .zero)
            path.addLine(to: CGPoint(x: half, y: 5 * scale))
            path.addLine(to: CGPoint(x: half * 2, y: 0))
        }
        .applying(turn)
    }
}
