import SwiftUI

/// Whether a wide navigation rail is open. Compose's `WideNavigationRailValue`.
public enum ExpressiveWideNavigationRailValue: Hashable, Sendable {
    /// Narrow, with the labels under the icons.
    case collapsed
    /// Wide, with the labels beside them.
    case expanded
}

/// Whether a wide navigation rail is open, and the means of opening and closing it. Compose's
/// `WideNavigationRailState`.
///
/// ```swift
/// @StateObject private var rail = ExpressiveWideNavigationRailState()
///
/// Button("Menu") { Task { await rail.toggle() } }
/// ```
///
/// ``expand()``, ``collapse()`` and ``toggle()`` wait until the rail has arrived, and return false if
/// it was sent back on the way.
@MainActor
public final class ExpressiveWideNavigationRailState: ObservableObject {
    /// `expanded` once the rail is fully open, and `collapsed` until then and as soon as it closes.
    @Published public private(set) var currentValue: ExpressiveWideNavigationRailValue
    /// What the rail is, or is on its way to being. What goes with the rail, such as the icon of its
    /// menu button, goes by this.
    @Published public private(set) var targetValue: ExpressiveWideNavigationRailValue
    @Published public private(set) var isAnimating = false

    /// The motion scheme of the page the rail is on.
    var motion = ExpressiveMotionScheme.expressive
    private var changes = 0

    public init(initialValue: ExpressiveWideNavigationRailValue = .collapsed) {
        currentValue = initialValue
        targetValue = initialValue
    }

    @discardableResult
    public func expand() async -> Bool { await move(to: .expanded) }

    @discardableResult
    public func collapse() async -> Bool { await move(to: .collapsed) }

    @discardableResult
    public func toggle() async -> Bool { await move(to: targetValue == .expanded ? .collapsed : .expanded) }

    /// Goes there without moving. Compose's `snapTo`.
    public func snap(to value: ExpressiveWideNavigationRailValue) {
        changes += 1
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            currentValue = value
            targetValue = value
            isAnimating = false
        }
    }

    private func move(to value: ExpressiveWideNavigationRailValue) async -> Bool {
        guard value != targetValue || isAnimating else { return true }
        changes += 1
        let change = changes
        targetValue = value
        isAnimating = true
        if value == .collapsed { currentValue = .collapsed }
        // On its own, so that a caller who goes away does not cut the wait short for everyone else.
        let journey = Task { try? await Task.sleep(nanoseconds: UInt64(Self.duration(of: motion.defaultSpatialSpring) * 1e9)) }
        await journey.value
        guard change == changes else { return false }
        currentValue = value
        isAnimating = false
        return true
    }

    /// How long the spring takes to stay within 1% of where it is going, which is when Compose ends it.
    static func duration(of spring: ExpressiveSpring) -> TimeInterval {
        let frequency = spring.stiffness.squareRoot()
        guard spring.dampingRatio < 1 else { return 6.64 / frequency }
        let start = 1 / (1 - spring.dampingRatio * spring.dampingRatio).squareRoot()
        return log(start / 0.01) / (spring.dampingRatio * frequency)
    }
}
