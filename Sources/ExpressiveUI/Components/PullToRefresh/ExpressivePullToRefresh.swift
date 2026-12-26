// A port of `PullToRefresh.kt` from androidx.compose.material3 1.5.0-rc01, Copyright 2023 The
// Android Open Source Project, Apache License 2.0.

import Combine
import SwiftUI

/// How far a pull has got, which is what an indicator is drawn from — `PullToRefreshState`.
public struct ExpressivePullToRefreshState: Equatable, Sendable {
    /// How far the indicator has come down, where 0 is out of sight and 1 is the threshold. It goes
    /// on past 1, more and more reluctantly, and stops at 2.
    ///
    /// It is animated: when the finger lets go, a view built from it moves with it.
    public var distanceFraction: Double
    /// Whether a refresh is under way.
    public var isRefreshing: Bool
    /// How far down the indicator rests while refreshing, in points.
    public var threshold: CGFloat

    /// A state of your own is only needed to draw an indicator on its own, in a preview say. In use,
    /// the modifier makes it.
    public init(
        distanceFraction: Double,
        isRefreshing: Bool,
        threshold: CGFloat = ExpressivePullToRefreshDefaults.threshold
    ) {
        self.distanceFraction = distanceFraction
        self.isRefreshing = isRefreshing
        self.threshold = threshold
    }
}

/// Where the indicator is, for the page around it to read and to move — `rememberPullToRefreshState`.
///
/// ```swift
/// @StateObject private var position = ExpressivePullToRefreshPosition()
///
/// VStack(spacing: 0) {
///     ExpressiveLinearProgressIndicator(progress: position.distanceFraction)
///     List(messages) { MessageRow(message: $0) }
///         .expressivePullToRefresh(position: position) { await load() }
/// }
/// ```
///
/// An indicator does not need one, as it is given ``ExpressivePullToRefreshState``. Each pull to refresh
/// wants its own. It changes with every step of a pull, and whatever watches it is evaluated as often,
/// so read it in a small view.
@MainActor
public final class ExpressivePullToRefreshPosition: ObservableObject {
    let pull = ExpressivePull(isRefreshing: false)
    private var changes: AnyCancellable?

    public init() {
        changes = pull.objectWillChange.sink { [weak self] in self?.objectWillChange.send() }
    }

    /// How far the indicator has come down, where 0 is out of sight and 1 is the threshold. It goes on
    /// past 1 and stops at 2.
    ///
    /// Once the finger has let go this is where the indicator will be, and it changes in an animation: a
    /// size, an offset or an opacity that is worked out from it goes there along with the indicator.
    public var distanceFraction: Double { max(0, pull.fraction) }

    /// Whether the indicator is on its way to the threshold or out of sight.
    public var isAnimating: Bool { pull.isAnimating }

    /// Brings the indicator down to where it rests while refreshing. It does not begin a refresh.
    public func animateToThreshold() { pull.settle(at: 1) }

    /// Sends the indicator out of sight.
    public func animateToHidden() { pull.settle(at: 0) }

    /// Puts the indicator somewhere at once.
    public func snap(to fraction: Double) { pull.snap(to: fraction) }
}

/// `PullToRefreshDefaults`.
public enum ExpressivePullToRefreshDefaults {
    /// How far the indicator has to come down before letting go refreshes —
    /// `PullToRefreshDefaults.PositionalThreshold`. The finger moves twice as far.
    public static let threshold: CGFloat = 80

    /// What moves the indicator once the finger has let go: Compose's default spring, which has no
    /// bounce and is there in a sixth of a second.
    public static let animation = ExpressiveSpring(dampingRatio: 1, stiffness: 1500).animation
}

public extension View {
    /// Refreshes when the top of a `ScrollView`, `List` or `Form` is pulled down — `PullToRefreshBox`.
    ///
    /// ```swift
    /// List(messages) { MessageRow(message: $0) }
    ///     .expressivePullToRefresh(isRefreshing: isLoading) {
    ///         Task { await load() }
    ///     }
    /// ```
    ///
    /// The content stays where it is while an indicator comes down over it. Letting go beyond the
    /// threshold calls `onRefresh`; set `isRefreshing` from there, and the indicator stays and
    /// spins until it is false again. If it is not set, the indicator goes back up.
    ///
    /// Setting `isRefreshing` without a pull brings the indicator down as well, so a first load or
    /// a button in the toolbar can show itself in the same place.
    ///
    /// - Parameters:
    ///   - isRefreshing: whether a refresh is under way.
    ///   - isEnabled: whether the content can be pulled.
    ///   - position: where the indicator is, for you to read outside it, or to move.
    ///   - threshold: how far the indicator comes down before letting go refreshes.
    ///   - animation: what moves the indicator once the finger has let go.
    ///   - accessibilityLabel: what the refresh is called for someone who cannot pull. VoiceOver
    ///     finds it as a button above the content.
    ///   - onRefresh: called when a pull is let go beyond the threshold.
    func expressivePullToRefresh(
        isRefreshing: Bool,
        isEnabled: Bool = true,
        position: ExpressivePullToRefreshPosition? = nil,
        threshold: CGFloat = ExpressivePullToRefreshDefaults.threshold,
        animation: Animation = ExpressivePullToRefreshDefaults.animation,
        accessibilityLabel: LocalizedStringKey = "Refresh",
        onRefresh: @escaping () -> Void
    ) -> some View {
        expressivePullToRefresh(
            isRefreshing: isRefreshing, isEnabled: isEnabled, position: position, threshold: threshold,
            animation: animation, accessibilityLabel: accessibilityLabel, onRefresh: onRefresh
        ) { state in
            ExpressivePullToRefreshIndicator(state)
        }
    }

    /// The same, drawing an indicator of your own.
    ///
    /// ```swift
    /// List(messages) { MessageRow(message: $0) }
    ///     .expressivePullToRefresh(isRefreshing: isLoading) {
    ///         Task { await load() }
    ///     } indicator: { state in
    ///         ExpressivePullToRefreshLoadingIndicator(state)
    ///     }
    /// ```
    ///
    /// - Parameters:
    ///   - alignment: where in the content the indicator goes.
    ///   - indicator: builds the indicator from the state of the pull. Use
    ///     ``ExpressivePullToRefreshIndicatorBox`` to have something of your own come down the way
    ///     Material's does.
    func expressivePullToRefresh<Indicator: View>(
        isRefreshing: Bool,
        isEnabled: Bool = true,
        position: ExpressivePullToRefreshPosition? = nil,
        threshold: CGFloat = ExpressivePullToRefreshDefaults.threshold,
        alignment: Alignment = .top,
        animation: Animation = ExpressivePullToRefreshDefaults.animation,
        accessibilityLabel: LocalizedStringKey = "Refresh",
        onRefresh: @escaping () -> Void,
        @ViewBuilder indicator: @escaping (ExpressivePullToRefreshState) -> Indicator
    ) -> some View {
        modifier(PullToRefreshModifier(
            isRefreshing: isRefreshing, isEnabled: isEnabled, position: position, threshold: threshold,
            alignment: alignment, animation: animation, accessibilityLabel: accessibilityLabel, onRefresh: onRefresh,
            indicator: indicator
        ))
    }

    /// Refreshes when the top of the content is pulled down, for as long as `action` runs.
    ///
    /// ```swift
    /// List(messages) { MessageRow(message: $0) }
    ///     .expressivePullToRefresh { await load() }
    /// ```
    ///
    /// SwiftUI's `refreshable` with Material's indicator.
    func expressivePullToRefresh(
        isEnabled: Bool = true,
        position: ExpressivePullToRefreshPosition? = nil,
        threshold: CGFloat = ExpressivePullToRefreshDefaults.threshold,
        animation: Animation = ExpressivePullToRefreshDefaults.animation,
        accessibilityLabel: LocalizedStringKey = "Refresh",
        action: @escaping @MainActor () async -> Void
    ) -> some View {
        expressivePullToRefresh(
            isEnabled: isEnabled, position: position, threshold: threshold, animation: animation,
            accessibilityLabel: accessibilityLabel, action: action
        ) { state in
            ExpressivePullToRefreshIndicator(state)
        }
    }

    /// Refreshes for as long as `action` runs, drawing an indicator of your own.
    func expressivePullToRefresh<Indicator: View>(
        isEnabled: Bool = true,
        position: ExpressivePullToRefreshPosition? = nil,
        threshold: CGFloat = ExpressivePullToRefreshDefaults.threshold,
        alignment: Alignment = .top,
        animation: Animation = ExpressivePullToRefreshDefaults.animation,
        accessibilityLabel: LocalizedStringKey = "Refresh",
        action: @escaping @MainActor () async -> Void,
        @ViewBuilder indicator: @escaping (ExpressivePullToRefreshState) -> Indicator
    ) -> some View {
        modifier(AsyncPullToRefreshModifier(
            isEnabled: isEnabled, position: position, threshold: threshold, alignment: alignment,
            animation: animation, accessibilityLabel: accessibilityLabel, action: action, indicator: indicator
        ))
    }
}

// MARK: - The modifiers

private struct AsyncPullToRefreshModifier<Indicator: View>: ViewModifier {
    let isEnabled: Bool
    let position: ExpressivePullToRefreshPosition?
    let threshold: CGFloat
    let alignment: Alignment
    let animation: Animation
    let accessibilityLabel: LocalizedStringKey
    let action: @MainActor () async -> Void
    let indicator: (ExpressivePullToRefreshState) -> Indicator

    @State private var isRefreshing = false

    func body(content: Content) -> some View {
        content.modifier(PullToRefreshModifier(
            isRefreshing: isRefreshing, isEnabled: isEnabled, position: position, threshold: threshold,
            alignment: alignment, animation: animation, accessibilityLabel: accessibilityLabel, onRefresh: refresh,
            indicator: indicator
        ))
    }

    private func refresh() {
        guard !isRefreshing else { return }
        isRefreshing = true
        Task { @MainActor in
            await action()
            isRefreshing = false
        }
    }
}

private struct PullToRefreshModifier<Indicator: View>: ViewModifier {
    let isRefreshing: Bool
    let isEnabled: Bool
    let position: ExpressivePullToRefreshPosition?
    let threshold: CGFloat
    let alignment: Alignment
    let animation: Animation
    let accessibilityLabel: LocalizedStringKey
    let onRefresh: () -> Void
    let indicator: (ExpressivePullToRefreshState) -> Indicator

    @StateObject private var ownPull: ExpressivePull

    private var pull: ExpressivePull { position?.pull ?? ownPull }

    init(
        isRefreshing: Bool, isEnabled: Bool, position: ExpressivePullToRefreshPosition?, threshold: CGFloat,
        alignment: Alignment, animation: Animation, accessibilityLabel: LocalizedStringKey,
        onRefresh: @escaping () -> Void, indicator: @escaping (ExpressivePullToRefreshState) -> Indicator
    ) {
        self.isRefreshing = isRefreshing
        self.isEnabled = isEnabled
        self.position = position
        self.threshold = threshold
        self.alignment = alignment
        self.animation = animation
        self.accessibilityLabel = accessibilityLabel
        self.onRefresh = onRefresh
        self.indicator = indicator
        _ownPull = StateObject(wrappedValue: ExpressivePull(isRefreshing: isRefreshing))
    }

    func body(content: Content) -> some View {
        let pull = pull
        pull.isEnabled = isEnabled
        pull.threshold = threshold
        pull.animation = animation
        pull.onRefresh = onRefresh

        return content
            .overlay {
                #if canImport(UIKit)
                ExpressiveOnScreen { PullGesture(pull: pull).id(ObjectIdentifier(pull)) }
                #endif
            }
            .overlay(alignment: alignment) {
                Follower(pull: pull, isRefreshing: isRefreshing, threshold: threshold, indicator: indicator)
                    .allowsHitTesting(false)
            }
            .overlay(alignment: .top) {
                if isEnabled, !isRefreshing {
                    // A pull is no use to anyone who cannot make one, and nothing else on screen
                    // says that it is there.
                    Color.clear
                        .frame(height: 8)
                        .accessibilityElement()
                        .accessibilityLabel(Text(accessibilityLabel))
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { onRefresh() }
                        .allowsHitTesting(false)
                }
            }
            .onChange(of: isRefreshing) { pull.refreshingChanged(to: $0) }
            .onAppear { pull.appeared(isRefreshing: isRefreshing) }
    }

    /// Redraws the indicator with the pull, and only the indicator.
    private struct Follower: View {
        @ObservedObject var pull: ExpressivePull
        let isRefreshing: Bool
        let threshold: CGFloat
        let indicator: (ExpressivePullToRefreshState) -> Indicator

        var body: some View {
            Frame(fraction: pull.fraction) { fraction in
                indicator(ExpressivePullToRefreshState(
                    distanceFraction: fraction, isRefreshing: isRefreshing, threshold: threshold
                ))
            }
        }
    }

    /// Rebuilds the indicator on every frame of an animation, so that one which works something out
    /// from the fraction is right in between as well.
    private struct Frame: View, Animatable {
        var fraction: Double
        let content: (Double) -> Indicator

        var animatableData: Double {
            get { fraction }
            set { fraction = newValue }
        }

        var body: some View { content(max(0, fraction)) }
    }
}

// MARK: - The pull

/// What a finger has pulled and what comes of it — `PullToRefreshModifierNode`, without the
/// scrolling, which belongs to the platform.
@MainActor
final class ExpressivePull: ObservableObject {
    /// `DragMultiplier`: the indicator comes down half as fast as the finger.
    nonisolated static let resistance = 0.5
    /// How long the default spring takes to come to rest. Nothing can be pulled until then.
    nonisolated static let settling: TimeInterval = 0.17

    var isEnabled = true
    var threshold = ExpressivePullToRefreshDefaults.threshold
    var animation = ExpressivePullToRefreshDefaults.animation
    var onRefresh: () -> Void = {}

    /// Where the indicator is, or is on its way to, in thresholds.
    @Published private(set) var fraction: Double
    /// `Animatable.isRunning`.
    @Published private(set) var isAnimating = false
    /// Which of the animations is the last one, as the end of an earlier one says nothing.
    private var animations = 0
    private(set) var isRefreshing: Bool
    /// How far the finger has pulled, in points.
    private(set) var distance: CGFloat = 0

    private let now: () -> TimeInterval
    private var settledAt: TimeInterval = 0

    init(isRefreshing: Bool, now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }) {
        self.isRefreshing = isRefreshing
        self.fraction = isRefreshing ? 1 : 0
        self.now = now
    }

    /// Whether a finger put down now can pull. During a refresh it only scrolls.
    var canPull: Bool { isEnabled && !isRefreshing }

    /// Takes as much of a movement as the pull has a use for, and returns that.
    ///
    /// Down adds to the pull. Up takes it back, and once there is nothing left to take back the rest
    /// is the scroll view's — `consumeAvailableOffset`.
    @discardableResult
    func drag(by movement: CGFloat) -> CGFloat {
        guard canPull, now() >= settledAt else { return 0 }
        let pulled = max(0, distance + movement)
        let used = pulled - distance
        distance = pulled
        fraction = Self.fraction(forPull: distance, threshold: threshold)
        if isAnimating {
            animations += 1
            isAnimating = false
        }
        return used
    }

    /// The finger let go. As in Compose, a pull that was under way when it was disabled still counts.
    func release() {
        guard !isRefreshing, distance > 0 else { return }
        let isFarEnough = distance * Self.resistance > threshold
        distance = 0
        // Up it goes, unless `onRefresh` starts a refresh: that is heard of in the same update, and
        // turns it round before it has moved.
        settle(at: 0)
        if isFarEnough { onRefresh() }
    }

    /// The content went away with the finger still on it.
    func cancel() {
        guard distance > 0 else { return }
        distance = 0
        settle(at: 0)
    }

    func refreshingChanged(to isRefreshing: Bool) {
        guard isRefreshing != self.isRefreshing else { return }
        self.isRefreshing = isRefreshing
        distance = 0
        settle(at: isRefreshing ? 1 : 0)
    }

    /// `onAttach`: the indicator starts out at rest, wherever a position from outside was left.
    func appeared(isRefreshing: Bool) {
        self.isRefreshing = isRefreshing
        guard distance == 0, !isAnimating, fraction != (isRefreshing ? 1 : 0) else { return }
        snap(to: isRefreshing ? 1 : 0)
    }

    func snap(to fraction: Double) {
        guard fraction.isFinite else { return }
        animations += 1
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            self.fraction = max(0, fraction)
            isAnimating = false
        }
    }

    func settle(at fraction: Double) {
        settledAt = now() + Self.settling
        animations += 1
        let animation = animations
        // Both in one transaction. The indicator is drawn again for either, and would otherwise jump.
        let change = {
            self.fraction = fraction
            self.isAnimating = true
        }
        let end = { [weak self] in
            guard let self, animations == animation else { return }
            isAnimating = false
        }
        if #available(iOS 17.0, macOS 14.0, *) {
            withAnimation(self.animation, completionCriteria: .logicallyComplete, change, completion: end)
        } else {
            withAnimation(self.animation, change)
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.settling) { MainActor.assumeIsolated(end) }
        }
    }

    /// `calculateVerticalOffset`, in thresholds: up to the threshold the indicator follows the
    /// finger at half the speed, and beyond it slows until it stops at twice the threshold.
    nonisolated static func fraction(forPull distance: CGFloat, threshold: CGFloat) -> Double {
        guard threshold > 0 else { return 0 }
        let progress = Double(distance) * resistance / Double(threshold)
        return progress <= 1 ? progress : 1 + tension(at: progress)
    }

    /// How much further something goes beyond 1, up to 1 more.
    nonisolated static func tension(at progress: Double) -> Double {
        let over = min(max(abs(progress) - 1, 0), 2)
        return over - over * over / 4
    }
}
