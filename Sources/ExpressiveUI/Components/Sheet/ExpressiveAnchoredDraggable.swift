import Foundation

// A port of Compose Foundation's `AnchoredDraggable.kt` and of the parts of `SnapFlingBehavior.kt`,
// `SpringSimulation.kt` and `FloatDecayAnimationSpec.kt` it settles with. Copyright The Android Open
// Source Project, Apache License 2.0. Changed: written for one thread and a display link in place of
// coroutines and a mutex, and for the two ways Material's sheets and drawers use it.

/// The places a sheet or a drawer can rest, each with its position in points.
///
/// Two values may share a position: a bottom sheet shorter than half the screen is expanded as soon
/// as it is partially expanded. The one listed last then wins, as in Compose.
struct ExpressiveDraggableAnchors<Value: Hashable>: Equatable, ExpressibleByDictionaryLiteral {
    private(set) var values: [Value] = []
    private(set) var positions: [CGFloat] = []

    init() {}

    init(dictionaryLiteral anchors: (Value, CGFloat)...) {
        for (value, position) in anchors { add(value, at: position) }
    }

    mutating func add(_ value: Value, at position: CGFloat) {
        values.append(value)
        positions.append(position)
    }

    func position(of value: Value) -> CGFloat? {
        values.firstIndex(of: value).map { positions[$0] }
    }

    func contains(_ value: Value) -> Bool { values.contains(value) }

    var lowest: CGFloat? { positions.min() }
    var highest: CGFloat? { positions.max() }

    func closest(to position: CGFloat) -> Value? {
        nearest { abs(position - $0) }
    }

    /// The nearest anchor on one side. Past the last one on that side there is none, and Compose
    /// answers with the last value listed.
    func closest(to position: CGFloat, searchingUpwards: Bool) -> Value? {
        nearest {
            let distance = searchingUpwards ? $0 - position : position - $0
            return distance < 0 ? .infinity : distance
        }
    }

    private func nearest(by distance: (CGFloat) -> CGFloat) -> Value? {
        var best: Value?
        var least = CGFloat.infinity
        for (value, position) in zip(values, positions) where distance(position) <= least {
            best = value
            least = distance(position)
        }
        return best
    }

    /// Where something let go of at `offset` with `velocity` should come to rest.
    ///
    /// A fling goes to the next anchor its way. Anything slower has to have come `positionalThreshold`
    /// of the way from the anchor behind it, and falls back to that one otherwise. Let go of without
    /// any speed at all, it goes to the nearest.
    func target(
        from offset: CGFloat,
        velocity: CGFloat,
        positionalThreshold: (_ distance: CGFloat) -> CGFloat,
        velocityThreshold: CGFloat
    ) -> Value? {
        if velocity == 0 { return closest(to: offset) }
        let isMovingUpwards = velocity > 0
        if abs(velocity) >= velocityThreshold {
            return closest(to: offset, searchingUpwards: isMovingUpwards)
        }
        guard
            let below = closest(to: offset, searchingUpwards: false),
            let above = closest(to: offset, searchingUpwards: true),
            let belowPosition = position(of: below),
            let abovePosition = position(of: above)
        else { return nil }
        let start = isMovingUpwards ? belowPosition : abovePosition
        let threshold = abs(positionalThreshold(abs(belowPosition - abovePosition)))
        let isPast = abs(start - offset) >= threshold
        return isPast == isMovingUpwards ? above : below
    }
}

// MARK: - Movement

/// One movement to an anchor, as a function of time.
enum ExpressiveSettle {
    /// `SpringSpec`. The motion scheme's springs.
    case spring(ExpressiveSpring)
    /// `TweenSpec`, which has no use for the velocity it starts with.
    case timed(ExpressiveEasing, duration: TimeInterval)
}

struct ExpressiveSettleCurve {
    let from: CGFloat
    let to: CGFloat
    let velocity: CGFloat
    let settle: ExpressiveSettle

    /// `Spring.DefaultDisplacementThreshold`, a hundredth of a pixel: the distance at which Compose
    /// takes a spring to have arrived.
    private static let displacementThreshold = 0.01 / 3

    /// Where the thing is `time` seconds in, and how fast it is going.
    func state(at time: TimeInterval) -> (position: CGFloat, velocity: CGFloat) {
        switch settle {
        case let .timed(easing, duration):
            guard duration > 0, time < duration else { return (to, 0) }
            let step = 0.001
            let position = { (time: TimeInterval) in
                from + (to - from) * easing(min(max(time / duration, 0), 1))
            }
            return (position(time), (position(time) - position(time - step)) / step)
        case let .spring(spring):
            let frequency = spring.stiffness.squareRoot()
            let ratio = spring.dampingRatio
            let displacement = Double(from - to)
            let start = Double(velocity)
            if ratio < 1 {
                let decay = -ratio * frequency
                let damped = frequency * (1 - ratio * ratio).squareRoot()
                let sine = (start - decay * displacement) / damped
                let envelope = exp(decay * time)
                let angle = damped * time
                let position = envelope * (displacement * cos(angle) + sine * sin(angle))
                let speed = position * decay
                    + envelope * damped * (sine * cos(angle) - displacement * sin(angle))
                return (to + position, speed)
            }
            // Both of Material's schemes stop at 1, and a spring damped harder than that only
            // arrives later.
            let slope = start + frequency * displacement
            let envelope = exp(-frequency * time)
            let position = (displacement + slope * time) * envelope
            return (to + position, slope * envelope - frequency * position)
        }
    }

    /// `estimateAnimationDurationMillis`: when the last of the movement drops below the threshold.
    var duration: TimeInterval { duration(within: Self.displacementThreshold) }

    /// When it has come within `threshold` of the end for good.
    func duration(within threshold: Double) -> TimeInterval {
        switch settle {
        case let .timed(_, duration):
            return duration
        case let .spring(spring):
            let displacement = abs(Double(from - to))
            let start = Double(from < to ? -velocity : velocity)
            guard displacement != 0 || start != 0 else { return 0 }
            let frequency = spring.stiffness.squareRoot()
            if spring.dampingRatio < 1 {
                let decay = -spring.dampingRatio * frequency
                let damped = frequency * (1 - spring.dampingRatio * spring.dampingRatio).squareRoot()
                let sine = (start - decay * displacement) / damped
                let reach = (displacement * displacement + sine * sine).squareRoot()
                return max(log(threshold / reach) / decay, 0)
            }
            // No closed form, but past its peak the envelope only falls, so halving finds it.
            let slope = abs(start + frequency * displacement)
            var early = 0.0
            var late = 10.0
            for _ in 0..<40 {
                let middle = (early + late) / 2
                if (displacement + slope * middle) * exp(-frequency * middle) > threshold {
                    early = middle
                } else {
                    late = middle
                }
            }
            return late
        }
    }
}

/// `exponentialDecay()`: a throw that slows down by friction alone.
struct ExpressiveDecay {
    /// `ExponentialDecayFriction`.
    private static let friction = 4.2
    /// `absVelocityThreshold`, a tenth of a pixel a second.
    private static let threshold = 0.1 / 3

    let from: CGFloat
    let velocity: CGFloat

    func state(at time: TimeInterval) -> (position: CGFloat, velocity: CGFloat) {
        let envelope = exp(-Self.friction * time)
        return (from + velocity / Self.friction * (1 - envelope), velocity * envelope)
    }

    /// Where it would stop with nothing in the way.
    var destination: CGFloat {
        guard abs(velocity) > Self.threshold else { return from }
        return from + (velocity - (velocity < 0 ? -Self.threshold : Self.threshold)) / Self.friction
    }
}

// MARK: - State

/// How a drag that ends turns into a movement. A sheet and a drawer are both `AnchoredDraggable`s on
/// Android, configured in the two ways the API has had.
struct ExpressiveFlingBehavior {
    /// How far from the anchor behind it a slow drag has to have come.
    var positionalThreshold: (_ distance: CGFloat) -> CGFloat
    /// The speed that counts as a fling, in points a second.
    var velocityThreshold: CGFloat
    /// What it settles with.
    var settle: ExpressiveSettle
    /// Whether a throw hard enough to arrive on its own is left to do so. A drawer's is.
    var decays = false
    /// Whether the movement stops dead at the anchor instead of overshooting it. A sheet's does: it
    /// is a fling of a scrollable there, and a scrollable has an end.
    var stopsAtTarget = true
}

/// Compose's `AnchoredDraggableState`: an offset that follows a finger, or runs to an anchor, or
/// rests on one.
///
/// Everything that moves goes through here one frame at a time rather than through SwiftUI's
/// animations, because what Compose does next depends on where the thing is: a finger that lands on
/// a sheet in flight takes hold of it there, and a movement cut short hands its speed to the next.
@MainActor
final class ExpressiveAnchoredDraggable<Value: Hashable> {
    var confirmValueChange: (Value) -> Bool
    /// Called whenever `offset` moves.
    var onMove: () -> Void = {}
    /// Called when any of the values has changed, which is a few times in a movement and not once a
    /// frame.
    var onChange: () -> Void = {}
    /// Called each time a movement has run its course, with the value it ended at.
    var onArrive: (Value) -> Void = { _ in }

    private(set) var anchors = ExpressiveDraggableAnchors<Value>()
    /// Nil until the first anchors arrive, which is Compose's NaN.
    private(set) var offset: CGFloat?
    /// The anchor the offset was last nearest to, changing half way between two.
    private(set) var currentValue: Value
    /// The anchor it last came to rest on.
    private(set) var settledValue: Value
    /// The speed of the last frame of a movement, for the next one to carry on with.
    private(set) var lastVelocity: CGFloat = 0
    /// Set while something is moving to a value it was told to go to.
    private var destination: Value?

    private let clock: ExpressiveFrameClock
    private var firstMove: (() -> Void)?
    private var activity = Activity.idle

    private enum Activity {
        case idle
        case held
        /// On its way. To restart it, for anchors that moved meanwhile, is to run it again.
        case moving(restart: () -> Void, completion: (Bool) -> Void)
    }

    init(
        initialValue: Value,
        confirmValueChange: @escaping (Value) -> Bool = { _ in true },
        clock: ExpressiveFrameClock
    ) {
        currentValue = initialValue
        settledValue = initialValue
        self.confirmValueChange = confirmValueChange
        self.clock = clock
    }

    /// Where it is going, or would go if it were let go of now.
    var targetValue: Value {
        if let destination { return destination }
        guard let offset, let resting = anchors.position(of: currentValue), offset != resting else {
            return currentValue
        }
        return anchors.closest(to: offset) ?? currentValue
    }

    /// Whether it is moving to a value it was told to go to. A drag that was let go of does not count
    /// unless it `decays`, and that is Compose's distinction: this one can be caught without moving
    /// the finger first.
    var isAnimationRunning: Bool { destination != nil }

    var isMoving: Bool {
        if case .moving = activity { return true }
        return false
    }

    private var isHeld: Bool {
        if case .held = activity { return true }
        return false
    }

    /// Whether it could be dragged any further each way.
    var room: (backward: Bool, forward: Bool) {
        guard let offset, let lowest = anchors.lowest, let highest = anchors.highest else { return (false, false) }
        return (offset > lowest, offset < highest)
    }

    // MARK: Anchors

    /// Takes new anchors. Something at rest jumps to `target`'s; something on its way starts again
    /// from where it is, for the new ones.
    func update(_ anchors: ExpressiveDraggableAnchors<Value>, target: Value) {
        guard anchors != self.anchors else { return }
        self.anchors = anchors
        switch activity {
        case .idle:
            changeValues {
                if let position = anchors.position(of: target) { move(to: position) }
                currentValue = target
                settledValue = target
            }
        case .held:
            break
        case let .moving(restart, _):
            if destination != nil { changeValues { destination = target } }
            restart()
        }
        let move = firstMove
        firstMove = nil
        move?()
    }

    /// Runs `move` once there is somewhere to move to, which is at once if there already is.
    func onceLaidOut(_ move: @escaping () -> Void) {
        firstMove = nil
        if anchors.values.isEmpty { firstMove = move } else { move() }
    }

    // MARK: Moving

    /// `animateTo`. `completion` gets whether it arrived, as opposed to having been taken over.
    ///
    /// What a finger is holding stays with the finger, as in Compose, where a drag has the higher
    /// `MutatePriority`. Only something that is being taken off the screen `insists`.
    func animate(
        to value: Value, with settle: ExpressiveSettle, insisting: Bool = false,
        completion: @escaping (Bool) -> Void = { _ in }
    ) {
        guard insisting || !isHeld else {
            completion(false)
            return
        }
        guard anchors.contains(value) else {
            // There is nowhere to go yet, and there may be by the time the thing is laid out.
            if confirmValueChange(value) {
                changeValues {
                    settledValue = value
                    currentValue = value
                }
            }
            completion(true)
            return
        }
        interrupt()
        changeValues { destination = value }
        run(completion: completion) { [weak self] in
            guard let self, let destination = self.destination else { return nil }
            guard let end = self.anchors.position(of: destination) else { return nil }
            return Movement(
                ExpressiveSettleCurve(from: self.offset ?? 0, to: end, velocity: self.lastVelocity, settle: settle)
            )
        }
    }

    /// `snapTo`. Something that has been taken off the screen is neither in anyone's hand nor asked
    /// whether it minds.
    func snap(to value: Value, insisting: Bool = false) {
        guard insisting || !isHeld else { return }
        interrupt()
        changeValues {
            if let position = anchors.position(of: value) { move(to: position) }
            guard insisting || confirmValueChange(value) else { return }
            currentValue = value
            settledValue = value
        }
    }

    /// A finger has hold of it.
    func hold() {
        interrupt()
        activity = .held
    }

    /// Moves by `delta` as far as the anchors allow, and returns how much of it that was. A finger that
    /// it was taken from moves nothing.
    @discardableResult
    func drag(by delta: CGFloat) -> CGFloat {
        guard isHeld, let lowest = anchors.lowest, let highest = anchors.highest else { return 0 }
        let start = offset ?? 0
        let end = min(max(start + delta, lowest), highest)
        lastVelocity = 0
        guard end != offset else { return 0 }
        changeValues { move(to: end) }
        return end - start
    }

    /// The finger has let go.
    func fling(velocity: CGFloat, behavior: ExpressiveFlingBehavior, completion: @escaping (Bool) -> Void = { _ in }) {
        guard isHeld else {
            completion(false)
            return
        }
        interrupt()
        guard
            let offset,
            var target = anchors.target(
                from: offset, velocity: velocity,
                positionalThreshold: behavior.positionalThreshold,
                velocityThreshold: behavior.velocityThreshold
            )
        else {
            completion(false)
            return
        }
        if !confirmValueChange(target) { target = settledValue }

        if behavior.stopsAtTarget {
            run(completion: completion) { [weak self] in
                guard let self, let offset = self.offset else { return nil }
                let target = self.anchors.contains(target) ? target : self.anchors.closest(to: offset) ?? target
                guard let end = self.anchors.position(of: target) else { return nil }
                return Movement(
                    ExpressiveSettleCurve(from: offset, to: end, velocity: velocity, settle: behavior.settle),
                    stopsAtEnd: true
                )
            }
            return
        }
        changeValues { destination = target }
        run(completion: completion) { [weak self] in
            guard let self, let offset = self.offset, let destination = self.destination else { return nil }
            guard let end = self.anchors.position(of: destination) else { return nil }
            // A throw that would get there by itself is let run, up to the anchor.
            let decay = ExpressiveDecay(from: offset, velocity: velocity)
            let arrives = velocity > 0 ? decay.destination >= end : decay.destination <= end
            return Movement(
                ExpressiveSettleCurve(from: offset, to: end, velocity: velocity, settle: behavior.settle),
                decay: behavior.decays && velocity * (end - offset) > 0 && arrives ? decay : nil
            )
        }
    }

    // MARK: Frames

    private struct Movement {
        let curve: ExpressiveSettleCurve
        let duration: TimeInterval
        let stopsAtEnd: Bool
        let decay: ExpressiveDecay?
        var end: CGFloat { curve.to }

        init(_ curve: ExpressiveSettleCurve, stopsAtEnd: Bool = false, decay: ExpressiveDecay? = nil) {
            self.curve = curve
            self.stopsAtEnd = stopsAtEnd
            self.decay = decay
            duration = curve.duration
        }

        /// Where it is at `time`, or nil once it is over.
        func state(at time: TimeInterval) -> (position: CGFloat, velocity: CGFloat)? {
            let isRising = end >= curve.from
            if let decay {
                let state = decay.state(at: time)
                return (isRising ? state.position >= end : state.position <= end) ? nil : state
            }
            guard time < duration, curve.from != end || !stopsAtEnd else { return nil }
            let state = curve.state(at: time)
            if stopsAtEnd, time > 0, isRising ? state.position >= end : state.position <= end { return nil }
            return state
        }
    }

    private func run(completion: @escaping (Bool) -> Void, movement: @escaping () -> Movement?) {
        let start = { [weak self] in
            guard let self else { return }
            guard let movement = movement() else {
                self.finish(at: nil)
                return
            }
            self.clock.start { [weak self] time in
                guard let self else { return }
                if let state = movement.state(at: time) {
                    self.changeValues { self.step(to: state.position, velocity: state.velocity, within: movement) }
                } else {
                    self.finish(at: movement.end)
                }
            }
        }
        activity = .moving(restart: start, completion: completion)
        start()
    }

    private func step(to position: CGFloat, velocity: CGFloat, within movement: Movement) {
        guard movement.stopsAtEnd else {
            lastVelocity = velocity
            move(to: position)
            return
        }
        // Going through a scrollable's own bounds, which is what keeps a sheet thrown the wrong way
        // on the screen.
        lastVelocity = 0
        move(to: min(max(position, anchors.lowest ?? position), anchors.highest ?? position))
    }

    private func finish(at end: CGFloat?) {
        guard case let .moving(_, completion) = activity else { return }
        clock.stop()
        activity = .idle
        changeValues {
            if let end { move(to: end) }
            lastVelocity = 0
            let arrived = destination ?? offset.flatMap(anchors.closest(to:))
            destination = nil
            if let arrived, confirmValueChange(arrived) {
                settledValue = arrived
                currentValue = arrived
            }
        }
        completion(true)
        // The completion may have sent it somewhere else already.
        if case .idle = activity { onArrive(settledValue) }
    }

    /// Whatever was going on, it is over: the next thing starts from here.
    private func interrupt() {
        let interrupted = activity
        firstMove = nil
        clock.stop()
        activity = .idle
        if destination != nil { changeValues { destination = nil } }
        if case let .moving(_, completion) = interrupted { completion(false) }
    }

    private func move(to position: CGFloat) {
        let previous = offset
        offset = position
        if let previous { updateCurrentValue(isRising: position >= previous) }
        onMove()
    }

    /// `updateIfNeeded`: the current value changes half way between the two anchors either side.
    private func updateCurrentValue(isRising: Bool) {
        guard let offset else { return }
        let resting = anchors.position(of: currentValue)
        let below: Value
        let above: Value
        if offset == resting {
            let next = anchors.closest(to: offset + (isRising ? 1 : -1), searchingUpwards: isRising) ?? currentValue
            below = isRising ? currentValue : next
            above = isRising ? next : currentValue
        } else {
            below = anchors.closest(to: offset, searchingUpwards: false) ?? currentValue
            above = anchors.closest(to: offset, searchingUpwards: true) ?? currentValue
        }
        guard let resting, let low = anchors.position(of: below), let high = anchors.position(of: above) else { return }
        guard abs(offset - resting) >= abs(high - low) / 2 else { return }
        let closest = isRising ? above : below
        if closest != currentValue, confirmValueChange(closest) { currentValue = closest }
    }

    private func changeValues(_ change: () -> Void) {
        let before = (currentValue, settledValue, targetValue, isAnimationRunning)
        change()
        if before != (currentValue, settledValue, targetValue, isAnimationRunning) { onChange() }
    }
}
