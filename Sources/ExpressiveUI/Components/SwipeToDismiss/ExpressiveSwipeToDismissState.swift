import SwiftUI

/// Where a swiped row is, or is heading. Compose's `SwipeToDismissBoxValue`.
public enum ExpressiveSwipeToDismissValue: Hashable, Sendable, CaseIterable {
    /// In its place.
    case settled
    /// Swiped away in the reading direction: to the right, or to the left in a right-to-left layout.
    case startToEnd
    /// Swiped away against the reading direction.
    case endToStart
}

/// The places a swiped row can rest, and how it chooses between them. A port of what foundation's
/// `AnchoredDraggable.kt` does with the anchors `SwipeToDismissBox` gives it.
///
/// Offsets run in the reading direction, so none of this knows about right to left.
struct ExpressiveSwipeToDismissAnchors: Equatable {
    var width: CGFloat
    var dismissesStartToEnd = true
    var dismissesEndToStart = true

    /// `AnchoredDraggableMinFlingVelocity`. A swipe at least this fast goes to the next anchor
    /// however little of the way it covered.
    static let minimumFlingVelocity: CGFloat = 125

    var range: ClosedRange<CGFloat> {
        (dismissesEndToStart ? -width : 0)...(dismissesStartToEnd ? width : 0)
    }

    /// The offset of a value, or nil for a direction that is turned off.
    func position(of value: ExpressiveSwipeToDismissValue) -> CGFloat? {
        switch value {
        case .settled: return 0
        case .startToEnd: return dismissesStartToEnd ? width : nil
        case .endToStart: return dismissesEndToStart ? -width : nil
        }
    }

    private var values: [ExpressiveSwipeToDismissValue] {
        ExpressiveSwipeToDismissValue.allCases.filter { position(of: $0) != nil }
    }

    /// The nearest anchor, whichever way it lies.
    func closest(to offset: CGFloat) -> ExpressiveSwipeToDismissValue {
        nearest { abs($0 - offset) }
    }

    /// The nearest anchor in one direction, counting one that is right here.
    func closest(to offset: CGFloat, forwards: Bool) -> ExpressiveSwipeToDismissValue {
        nearest { anchor in
            let distance = forwards ? anchor - offset : offset - anchor
            return distance < 0 ? .infinity : distance
        }
    }

    /// Of two that are equally near it is the later one, as `DefaultDraggableAnchors` has it. A row
    /// let go exactly halfway is dismissed.
    private func nearest(_ distance: (CGFloat) -> CGFloat) -> ExpressiveSwipeToDismissValue {
        var nearest = (value: ExpressiveSwipeToDismissValue.settled, distance: CGFloat.infinity)
        for value in values {
            let distance = distance(position(of: value) ?? 0)
            if distance <= nearest.distance { nearest = (value, distance) }
        }
        return nearest.value
    }

    /// Where a swipe let go at `offset` ends up. `computeTarget`.
    ///
    /// A finger that stopped before it lifted has no direction to go by, so the nearer end wins. A
    /// fast one goes on to the next end in its direction. In between it is the threshold that
    /// decides, measured from the end the row is moving away from.
    func target(
        offset: CGFloat, velocity: CGFloat, threshold: (CGFloat) -> CGFloat
    ) -> ExpressiveSwipeToDismissValue {
        guard abs(velocity) > 0 else { return closest(to: offset) }
        let isForwards = velocity > 0
        if abs(velocity) >= Self.minimumFlingVelocity { return closest(to: offset, forwards: isForwards) }

        let left = closest(to: offset, forwards: false)
        let right = closest(to: offset, forwards: true)
        let leftEdge = position(of: left) ?? 0
        let rightEdge = position(of: right) ?? 0
        let travelled = abs((isForwards ? leftEdge : rightEdge) - offset)
        let hasCrossed = travelled >= abs(threshold(abs(leftEdge - rightEdge)))
        return isForwards == hasCrossed ? right : left
    }
}

/// Where a row of an ``ExpressiveSwipeToDismissBox`` is, and a way to move it from code. Compose's
/// `SwipeToDismissBoxState`.
///
/// The box has one of its own, and hands it to the background it draws. Keep one yourself, as a
/// `@StateObject`, to dismiss the row or bring it back:
///
/// ```swift
/// @StateObject private var swipe = ExpressiveSwipeToDismissState()
///
/// Button("Undo") { swipe.reset() }
/// ```
@MainActor
public final class ExpressiveSwipeToDismissState: ObservableObject {
    /// How far the row has been moved, in the reading direction. Negative for a swipe from the end
    /// towards the start.
    @Published public private(set) var offset: CGFloat = 0
    /// The end the row is at or was at last, which becomes the next one when it is halfway there.
    @Published public private(set) var currentValue: ExpressiveSwipeToDismissValue
    /// Where the row last came to rest. This is what changes when a row has been dismissed.
    @Published public private(set) var settledValue: ExpressiveSwipeToDismissValue
    @Published private(set) var movement: Movement?

    private(set) var anchors: ExpressiveSwipeToDismissAnchors?
    private var isDragging = false
    /// Whether there is a box on screen to draw an animation, and with it to run one.
    private var isVisible = false
    private var hasReported = false

    public init(initialValue: ExpressiveSwipeToDismissValue = .settled) {
        currentValue = initialValue
        settledValue = initialValue
    }

    /// The value the row would have if it stopped here: the nearest one, which changes halfway
    /// across. While ``dismiss(_:)`` or ``reset()`` is moving the row it is where that is going.
    ///
    /// The distance after which a swipe counts is not in this, in Compose either. A row let go at a
    /// third of the way goes, and this only says so once it is past the middle.
    public var targetValue: ExpressiveSwipeToDismissValue {
        if let movement, movement.isRequested { return movement.target }
        guard let anchors, let here = anchors.position(of: currentValue), here != offset else {
            return currentValue
        }
        return anchors.closest(to: offset)
    }

    /// How much of the way from ``settledValue`` to ``targetValue`` is behind the row, from 0 to 1.
    /// 1 while those two are the same, so in a swipe it falls to one half in the middle and rises
    /// from there. For something that follows the finger from the start, use ``offset``.
    public var progress: Double {
        guard
            let from = anchors?.position(of: settledValue), let to = anchors?.position(of: targetValue),
            abs(to - from) > 1e-6
        else { return 1 }
        return Double(min(max((offset - from) / (to - from), 0), 1))
    }

    /// Which way the row has been moved, by however little. Use this to choose what to show behind
    /// it.
    public var dismissDirection: ExpressiveSwipeToDismissValue {
        if offset == 0 { return .settled }
        return offset > 0 ? .startToEnd : .endToStart
    }

    // MARK: - From code

    /// Puts the row at `value` without any animation.
    public func snap(to value: ExpressiveSwipeToDismissValue) {
        settle(at: value)
    }

    /// Brings the row back.
    public func reset() {
        move(to: .settled)
    }

    /// Sends the row off in `direction`, as if it had been swiped.
    public func dismiss(_ direction: ExpressiveSwipeToDismissValue) {
        move(to: direction)
    }

    private func move(to value: ExpressiveSwipeToDismissValue) {
        guard isVisible, let position = anchors?.position(of: value), position != offset else {
            return settle(at: value)
        }
        isDragging = false
        movement = Movement(from: offset, to: position, target: value, isRequested: true)
    }

    // MARK: - From the finger

    /// The finger has the row, wherever it is by now.
    func beginDrag() {
        movement = nil
        isDragging = true
    }

    /// `offset` is where the finger wants the row, which stays between its two ends.
    func drag(to offset: CGFloat) {
        guard isDragging, let range = anchors?.range else { return }
        moveRow(to: min(max(offset, range.lowerBound), range.upperBound))
    }

    /// Lets go. `confirm` may keep a row that was about to be dismissed.
    func endDrag(
        velocity: CGFloat,
        threshold: (CGFloat) -> CGFloat,
        confirm: (ExpressiveSwipeToDismissValue) -> Bool
    ) {
        guard isDragging, let anchors else { return }
        isDragging = false
        var target = anchors.target(offset: offset, velocity: velocity, threshold: threshold)
        if target != .settled, !confirm(target) { target = .settled }
        let position = anchors.position(of: target) ?? 0
        if abs(position - offset) < 0.5 {
            settle(at: target)
        } else {
            movement = Movement(from: offset, to: position, target: target, isRequested: false)
        }
    }

    // MARK: - From the box

    /// Takes the row's width, and which directions it can go in. A row at rest stays where it was,
    /// relative to them, and one on its way arrives.
    func updateAnchors(_ new: ExpressiveSwipeToDismissAnchors) {
        guard new != anchors, new.width > 0 else { return }
        let target = anchors == nil ? currentValue : movement?.target ?? targetValue
        anchors = new
        guard !isDragging else { return drag(to: offset) }
        settle(at: new.position(of: target) == nil ? .settled : target)
    }

    func setVisible(_ isVisible: Bool) {
        self.isVisible = isVisible
        guard !isVisible, isDragging || movement != nil else { return }
        // There is nobody left to move it frame by frame, and no finger to let it go.
        settle(at: movement?.target ?? settledValue)
    }

    /// Moves an animated row on to where it is at `date`.
    func advance(to date: Date) {
        guard let movement else { return }
        // Counted from the first frame rather than from when the finger lifted, so that none of it
        // is skipped when that frame is late.
        let started = movement.started ?? date
        let fraction = date.timeIntervalSince(started) / Movement.duration
        guard fraction < 1 else { return settle(at: movement.target) }
        if movement.started == nil { self.movement?.started = started }
        moveRow(to: movement.position(at: fraction))
    }

    /// The direction the row was dismissed in, once for every time that it is.
    func takeDismissal() -> ExpressiveSwipeToDismissValue? {
        guard settledValue != .settled, !hasReported else { return nil }
        hasReported = true
        return settledValue
    }

    private func settle(at value: ExpressiveSwipeToDismissValue) {
        movement = nil
        isDragging = false
        if let position = anchors?.position(of: value) { offset = position }
        if value != settledValue { hasReported = false }
        currentValue = value
        settledValue = value
    }

    /// `AnchoredDragScope.dragTo`.
    private func moveRow(to new: CGFloat) {
        let isForwards = new >= offset
        offset = new
        guard let anchors, let here = anchors.position(of: currentValue) else { return }
        if abs(new - here) >= anchors.width / 2 {
            currentValue = anchors.closest(to: new, forwards: isForwards)
        }
    }

    /// A row on its way. `AnchoredDraggableDefaults.SnapAnimationSpec`, which is a plain `tween()`:
    /// neither the distance nor the speed of the swipe has any say in it.
    struct Movement: Equatable {
        static let duration = ExpressiveDuration.medium2

        let from: CGFloat
        let to: CGFloat
        let target: ExpressiveSwipeToDismissValue
        /// Whether code asked for it, and not a finger that let go.
        let isRequested: Bool
        var started: Date?

        func position(at fraction: Double) -> CGFloat {
            from + (to - from) * CGFloat(ExpressiveEasing.legacy(min(max(fraction, 0), 1)))
        }
    }
}
