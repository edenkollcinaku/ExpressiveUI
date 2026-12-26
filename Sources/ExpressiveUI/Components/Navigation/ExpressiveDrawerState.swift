import SwiftUI

/// Whether a drawer is open. Compose's `DrawerValue`.
public enum ExpressiveDrawerValue: Hashable, Sendable {
    case closed, open
}

/// Whether a navigation drawer is open, and the means of opening and closing it. Compose's
/// `DrawerState`.
///
/// ```swift
/// @StateObject private var drawer = ExpressiveDrawerState()
///
/// Button("Menu") { Task { await drawer.open() } }
/// ```
///
/// ``open()`` and ``close()`` wait until the drawer has arrived, and return false if it never did
/// because a finger caught it or something else sent it back.
@MainActor
public final class ExpressiveDrawerState: ObservableObject {
    /// The value the drawer last came to rest at.
    @Published public private(set) var currentValue: ExpressiveDrawerValue
    /// The value it is on its way to, or would go to if it were let go of now.
    @Published public private(set) var targetValue: ExpressiveDrawerValue
    /// Whether it is moving by itself.
    @Published public private(set) var isAnimationRunning = false

    /// Asked before a drag or a tap on the page behind changes the value.
    public var confirmValueChange: (ExpressiveDrawerValue) -> Bool {
        get { drag.confirmValueChange }
        set { drag.confirmValueChange = newValue }
    }

    let drag: ExpressiveAnchoredDraggable<ExpressiveDrawerValue>
    let position = ExpressiveDraggedPosition()
    /// The motion scheme of the page the drawer is on.
    var motion = ExpressiveMotionScheme.expressive

    /// `DrawerPositionalThreshold`: a slow drag has to come half way.
    static let positionalThreshold: CGFloat = 0.5
    /// `DrawerVelocityThreshold`, in points a second.
    static let velocityThreshold: CGFloat = 400
    /// `AnchoredDraggableDefaultAnimationSpec`: the time a drag that is let go of takes to settle.
    static let settleDuration: TimeInterval = 0.256

    public convenience init(
        initialValue: ExpressiveDrawerValue = .closed,
        confirmValueChange: @escaping (ExpressiveDrawerValue) -> Bool = { _ in true }
    ) {
        self.init(initialValue: initialValue, confirmValueChange: confirmValueChange, clock: ExpressiveFrameClock())
    }

    init(
        initialValue: ExpressiveDrawerValue,
        confirmValueChange: @escaping (ExpressiveDrawerValue) -> Bool,
        clock: ExpressiveFrameClock
    ) {
        drag = ExpressiveAnchoredDraggable(
            initialValue: initialValue, confirmValueChange: confirmValueChange, clock: clock
        )
        currentValue = initialValue
        targetValue = initialValue
        drag.onMove = { [weak self] in self?.reposition() }
        drag.onChange = { [weak self] in self?.publish() }
    }

    public var isOpen: Bool { currentValue == .open }
    public var isClosed: Bool { currentValue == .closed }

    /// Where the drawer is: 0 when it is open, and minus its own width when it is closed. Nil before
    /// it has been laid out. Compose's `currentOffset`.
    public var offset: CGFloat? { drag.offset }

    @discardableResult
    public func open() async -> Bool {
        await move(to: .open, with: motion.defaultSpatialSpring)
    }

    @discardableResult
    public func close() async -> Bool {
        await move(to: .closed, with: motion.fastEffectsSpring)
    }

    /// Goes there without moving. Compose's `snapTo`.
    public func snap(to value: ExpressiveDrawerValue) {
        drag.snap(to: value)
    }

    private func move(to value: ExpressiveDrawerValue, with spring: ExpressiveSpring) async -> Bool {
        await withCheckedContinuation { continuation in
            drag.animate(to: value, with: .spring(spring)) { continuation.resume(returning: $0) }
        }
    }

    /// Goes because the page no longer wants it, which a finger does not hold up. A side sheet's.
    func leave() {
        drag.animate(to: .closed, with: .spring(motion.fastEffectsSpring), insisting: true)
    }

    /// What the scrim, the Escape key and VoiceOver's scrub do.
    func requestClose() {
        guard isOpen, confirmValueChange(.closed) else { return }
        Task { await close() }
    }

    func release(velocity: CGFloat) {
        drag.fling(
            velocity: velocity,
            behavior: ExpressiveFlingBehavior(
                positionalThreshold: { $0 * Self.positionalThreshold },
                velocityThreshold: Self.velocityThreshold,
                settle: .timed(.legacy, duration: Self.settleDuration),
                decays: true,
                stopsAtTarget: false
            )
        )
    }

    /// Takes on the drawer's width, which is how far it has to go to be out of sight.
    func update(width: CGFloat) {
        guard width > 0 else { return }
        drag.update([.closed: -width, .open: 0], target: targetValue)
        reposition()
    }

    private func reposition() {
        guard let offset = drag.offset else { return }
        position.move(to: offset, overflow: max(offset, 0))
    }

    private func publish() {
        if currentValue != drag.settledValue { currentValue = drag.settledValue }
        if targetValue != drag.targetValue { targetValue = drag.targetValue }
        if isAnimationRunning != drag.isAnimationRunning { isAnimationRunning = drag.isAnimationRunning }
    }
}
