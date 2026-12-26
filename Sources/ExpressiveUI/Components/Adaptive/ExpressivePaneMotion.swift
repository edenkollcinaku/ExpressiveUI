import SwiftUI

// How the panes of a scaffold come, go and make room. The rules are those of Compose's `PaneMotion`
// and `PaneExpansionState`, written anew from a description of them. Copyright The Android Open
// Source Project, Apache License 2.0.

/// How a pane that was not on the screen gets there, or how one that was gets away.
enum ExpressivePaneTransition: Equatable {
    /// Past one side of the scaffold.
    case across(HorizontalEdge)
    /// The same, once the panes that are leaving on that side are on their way.
    case late(HorizontalEdge)
    /// Between two others there is no way out, and it opens and closes where it is.
    case inPlace

    /// - Parameters:
    ///   - before: The panes on its leading side, by what they are doing.
    ///   - after: And on its trailing one.
    static func entering(before: ExpressivePaneSide, after: ExpressivePaneSide) -> Self {
        if !after.hasStaying, !after.hasLeaving { return .across(.trailing) }
        if !before.hasStaying, !before.hasLeaving { return .across(.leading) }
        if !after.hasStaying { return .late(.trailing) }
        if !before.hasStaying { return .late(.leading) }
        return .inPlace
    }

    static func leaving(before: ExpressivePaneSide, after: ExpressivePaneSide) -> Self {
        if !after.hasStaying, !after.hasEntering { return .across(.trailing) }
        if !before.hasStaying, !before.hasEntering { return .across(.leading) }
        if !after.hasEntering { return .across(.trailing) }
        if !before.hasEntering { return .across(.leading) }
        return .inPlace
    }
}

/// What the panes on one side of another one are doing while the arrangement changes.
struct ExpressivePaneSide: Equatable {
    var hasStaying = false
    var hasEntering = false
    var hasLeaving = false

    init(
        _ panes: some Sequence<ExpressivePaneRole>, from old: ExpressivePaneArrangement,
        to new: ExpressivePaneArrangement
    ) {
        for pane in panes {
            switch (old.shows(pane), new.shows(pane)) {
            case (true, true): hasStaying = true
            case (false, true): hasEntering = true
            case (true, false): hasLeaving = true
            case (false, false): break
            }
        }
    }
}

/// Where each pane is drawn from one frame to the next.
///
/// What it keeps of a movement is how far a pane is from its place, and that shrinks to nothing. So a
/// window that is resized halfway, or a keyboard that comes up, moves the place and leaves the
/// movement alone.
@MainActor
final class ExpressivePaneMotion: ObservableObject {
    /// Everything the places of the panes follow from.
    struct Context: Equatable {
        var arrangement: ExpressivePaneArrangement
        var rules: ExpressivePaneRules
        var sizes: [ExpressivePaneRole: ExpressivePaneSize] = [:]
        var split: ExpressivePaneSplit?
        var anchors: [ExpressivePaneSplit] = []
        var size: CGSize
        /// From the sides of the scaffold to those of the window, which a pane has to cross as well.
        var insets = EdgeInsets()
        /// False while the user has asked for less motion.
        var isAnimated = true
    }

    struct Pane: Equatable {
        /// Measured from the leading edge of the scaffold.
        var frame: CGRect
        /// The size its content is laid out in, which is more than the frame while it opens in place.
        var content: CGSize
        var isVisible: Bool
    }

    /// Compose's `PaneMotionDefaults`. The numbers are those of the expressive scheme's default spatial
    /// spring, but the panes do not ask the theme for them.
    nonisolated static let spring = ExpressiveSpring(dampingRatio: 0.8, stiffness: 380)
    /// How much of the spring's time a late pane waits.
    nonisolated static let delay = 0.1
    /// A pixel. Compose places a pane on whole ones, so that near is there.
    nonisolated static let arrival = 1.0 / 3
    /// Points a second. A line let go of faster than this goes on to the next anchor.
    static let velocityThreshold: CGFloat = 200

    /// Called with where the line is to rest as soon as that is known, or nil if that is where the panes
    /// have their own widths. A line on its way there is only drawn somewhere else.
    var onSplit: ([ExpressivePaneRole], ExpressivePaneSplit?) -> Void = { _, _ in }

    /// The panes that have been on the screen. The others need not exist yet.
    private(set) var built: Set<ExpressivePaneRole> = []
    private(set) var isHeld = false
    /// True while the scaffold is not on the screen, on another tab for one. What changes then has
    /// changed by the time it is back.
    var isAway = false

    private let clock: ExpressiveFrameClock
    private var isRunning = false
    /// On the clock, which starts again from nothing each time that something moves.
    private var now: TimeInterval = 0

    private var context: Context?
    private var target: ExpressivePaneFrames?
    /// Where each pane was the last time it had a place.
    private var places: [ExpressivePaneRole: CGRect] = [:]
    private var movements: [ExpressivePaneRole: Movement] = [:]
    /// Panes that are to come in, before the first frame of it.
    private var waiting: Set<ExpressivePaneRole> = []
    /// Where the line is while it is not where `split` says.
    private var line: CGFloat?
    private var settling: Settling?

    init(clock: ExpressiveFrameClock) {
        self.clock = clock
    }

    private struct Settling {
        let split: ExpressivePaneSplit?
        let curve: ExpressiveSettleCurve
        let start: TimeInterval
    }

    /// The distance from a pane to its place, as a frame: x, y, width and height, all of which go to
    /// nothing on the one spring.
    private struct Movement {
        var transition: ExpressivePaneTransition?
        private let curves: [ExpressiveSettleCurve]
        private let start: TimeInterval
        let end: TimeInterval

        init(
            by distance: SIMD4<Double>, velocity: SIMD4<Double>, at now: TimeInterval,
            transition: ExpressivePaneTransition? = nil
        ) {
            self.transition = transition
            curves = (0..<4).map {
                ExpressiveSettleCurve(
                    from: distance[$0], to: 0, velocity: velocity[$0], settle: .spring(ExpressivePaneMotion.spring)
                )
            }
            let duration = curves.map { $0.duration(within: ExpressivePaneMotion.arrival) }.max() ?? 0
            if case .late = transition { start = now + duration * ExpressivePaneMotion.delay } else { start = now }
            end = start + duration
        }

        func state(at now: TimeInterval) -> (distance: SIMD4<Double>, velocity: SIMD4<Double>) {
            var distance = SIMD4<Double>()
            var velocity = SIMD4<Double>()
            for (index, curve) in curves.enumerated() {
                let state = curve.state(at: max(now - start, 0))
                distance[index] = state.position
                velocity[index] = state.velocity
            }
            return (distance, velocity)
        }
    }

    // MARK: What to draw

    /// Whether panes are on their way.
    var isMoving: Bool { !movements.isEmpty }

    func pane(_ role: ExpressivePaneRole) -> Pane {
        guard let context else { return Pane(frame: .zero, content: .zero, isVisible: false) }
        let isShown = context.arrangement.shows(role)
        let movement = movements[role]
        let place = isShown ? target?.frames[role] : exit(of: role, by: movement?.transition)
        // Nothing moves in the update that sends it off, which may well be in an animation of the
        // app's. One that is coming in is not seen before it is out there.
        guard !waiting.contains(role), let place else {
            let place = places[role] ?? .zero
            return Pane(frame: place, content: place.size, isVisible: false)
        }
        guard let movement else { return Pane(frame: place, content: place.size, isVisible: true) }

        let distance = movement.state(at: now).distance
        let frame = CGRect(
            x: place.minX + distance[0], y: place.minY + distance[1],
            width: max(place.width + distance[2], 0), height: max(place.height + distance[3], 0)
        )
        let content = movement.transition == .inPlace ? places[role]?.size ?? place.size : frame.size
        return Pane(frame: frame, content: content, isVisible: true)
    }

    /// Where a pane that goes is going.
    private func exit(of role: ExpressivePaneRole, by transition: ExpressivePaneTransition?) -> CGRect? {
        guard let context, var place = places[role], let transition else { return nil }
        switch transition {
        case let .across(edge), let .late(edge): place.origin.x = outside(edge, width: place.width, in: context)
        case .inPlace: place.size.width = 0
        }
        return place
    }

    private func outside(_ edge: HorizontalEdge, width: CGFloat, in context: Context) -> CGFloat {
        edge == .leading ? -width - context.insets.leading : context.size.width + context.insets.trailing
    }

    // MARK: Following the scaffold

    /// Takes in what the scaffold is about to be drawn with. Panes that come, go or change places set
    /// off from where they are now. A window that has changed its class puts them there at once.
    func update(_ new: Context) {
        guard new != context else { return }
        let old = context
        let drawn = Dictionary(uniqueKeysWithValues: ExpressivePaneRole.allCases.map { ($0, pane($0)) })
        context = new
        let isPutElsewhere = old?.split != new.split && settling.map { $0.split != new.split } ?? true
        if isPutElsewhere || old?.size.width != new.size.width || old?.arrangement != new.arrangement { forgetLine() }
        aim()
        let shown = ExpressivePaneRole.allCases.filter(new.arrangement.shows)
        guard let old, old.rules == new.rules, new.isAnimated, !isAway else {
            movements = [:]
            waiting = []
            built.formUnion(shown)
            if settling == nil { stop() }
            return
        }
        guard old.arrangement != new.arrangement else { return }

        for (role, pane) in drawn {
            move(role, from: old.arrangement, to: new, drawn: pane.isVisible ? pane.frame : nil)
            if waiting.contains(role), built.contains(role) { places[role] = pane.frame }
        }
        built.formUnion(shown)
        run()
    }

    private func move(
        _ role: ExpressivePaneRole, from old: ExpressivePaneArrangement, to new: Context, drawn: CGRect?
    ) {
        // It is about to come in, or on its way out, and that is still what it is to do.
        if waiting.contains(role), new.arrangement.shows(role) { return }
        if !old.shows(role), !new.arrangement.shows(role) { return }
        let velocity = movements[role]?.state(at: now).velocity ?? .zero
        movements[role] = nil
        waiting.remove(role)
        guard let index = new.rules.order.firstIndex(of: role) else { return }
        let before = ExpressivePaneSide(new.rules.order[..<index], from: old, to: new.arrangement)
        let after = ExpressivePaneSide(new.rules.order[(index + 1)...], from: old, to: new.arrangement)

        if new.arrangement.shows(role) {
            guard let place = target?.frames[role] else { return }
            if let drawn {
                // It was here, or had not quite left.
                guard drawn != place else { return }
                movements[role] = Movement(by: drawn.vector - place.vector, velocity: velocity, at: now)
            } else if !old.shows(role) {
                let transition = ExpressivePaneTransition.entering(before: before, after: after)
                var start = place
                switch transition {
                case let .across(edge), let .late(edge): start.origin.x = outside(edge, width: place.width, in: new)
                case .inPlace: start.size.width = 0
                }
                movements[role] = Movement(
                    by: start.vector - place.vector, velocity: .zero, at: now, transition: transition
                )
                waiting.insert(role)
            }
        } else if let drawn {
            let transition = ExpressivePaneTransition.leaving(before: before, after: after)
            places[role] = drawn
            guard let end = exit(of: role, by: transition) else { return }
            movements[role] = Movement(
                by: drawn.vector - end.vector, velocity: velocity, at: now, transition: transition
            )
        }
    }

    /// Works out the places again.
    private func aim() {
        guard let context else { return }
        let spacing = context.rules.directive.columnSpacing
        target = ExpressivePaneFrames(
            context.arrangement, in: context.size, directive: context.rules.directive, sizes: context.sizes,
            line: line ?? context.split?.position(in: context.size.width, spacing: spacing)
        )
        for (role, frame) in target?.frames ?? [:] { places[role] = frame }
    }

    // MARK: Frames

    private func run() {
        guard !isRunning, !movements.isEmpty || settling != nil else { return }
        isRunning = true
        clock.start { [weak self] in self?.advance(to: $0) }
    }

    private func stop() {
        isRunning = false
        now = 0
        clock.stop()
    }

    private func advance(to time: TimeInterval) {
        now = time
        if !waiting.isEmpty {
            waiting = []
            aim()
        }
        movements = movements.filter { time < $0.value.end }
        if let settling, let width = context?.size.width {
            let elapsed = time - settling.start
            if elapsed < settling.curve.duration {
                line = min(max(settling.curve.state(at: elapsed).position, 0), width)
            } else {
                line = context?.split == settling.split ? nil : settling.curve.to
                self.settling = nil
            }
            aim()
        }
        if movements.isEmpty, settling == nil { stop() }
        objectWillChange.send()
    }

    // MARK: The line

    /// Where the handle is: on the line, and never nearer to the edge than half the gap.
    var handle: CGFloat? {
        guard let context, let line = target?.line else { return nil }
        let half = context.rules.directive.columnSpacing / 2
        return min(max(line, half), max(context.size.width - half, half))
    }

    /// How much of the scaffold the first pane has, or will once the line has settled.
    var share: Double {
        guard let width = context?.size.width, width > 0, let line = settling?.curve.to ?? target?.line else { return 0 }
        return line / width
    }

    /// The panes there were the last time the scaffold was drawn.
    var arrangement: ExpressivePaneArrangement? { context?.arrangement }

    /// Whether the line is moving by itself. A finger can take hold of it then without moving first.
    var isSettling: Bool { settling != nil }

    func hold() {
        guard let position = target?.line else { return }
        settling = nil
        isHeld = true
        line = position
        objectWillChange.send()
    }

    /// Moves the line by `distance`, and returns how much of that there was room for.
    func drag(by distance: CGFloat) -> CGFloat {
        guard isHeld, let width = context?.size.width, let line else { return 0 }
        let moved = min(max(line + distance, 0), width)
        self.line = moved
        aim()
        objectWillChange.send()
        return moved - line
    }

    /// Lets go of the line. With anchors it goes to one of them, and without it stays where it is.
    func release(velocity: CGFloat) {
        guard isHeld, let context, let line else { return }
        isHeld = false
        objectWillChange.send()
        guard !context.anchors.isEmpty else {
            let width = context.size.width
            return rest(at: line <= 0 ? .fraction(0) : line >= width ? .fraction(1) : .fromStart(line))
        }
        let next = abs(velocity) >= Self.velocityThreshold ? anchor(from: line, forwards: velocity > 0) : nil
        let nearest = context.anchors.min { abs(position(of: $0) - line) < abs(position(of: $1) - line) }
        if !settle(to: next ?? nearest, velocity: velocity) { rest(at: next ?? nearest) }
    }

    /// Takes the line to `split`. Returns false when there is no line to be seen.
    @discardableResult
    func settle(to split: ExpressivePaneSplit?, velocity: CGFloat = 0) -> Bool {
        guard let context, context.isAnimated, !isHeld, let from = target?.line else { return false }
        let own = ExpressivePaneFrames(
            context.arrangement, in: context.size, directive: context.rules.directive, sizes: context.sizes
        )
        guard let end = split.map(position(of:)) ?? own.line else { return false }
        line = from
        settling = Settling(
            split: split,
            curve: ExpressiveSettleCurve(from: from, to: end, velocity: velocity, settle: .spring(Self.spring)),
            start: now
        )
        run()
        rest(at: split)
        return true
    }

    /// Takes the line to the next anchor one way or the other, or a tenth of the width where there are
    /// none: what a drag does, for those who cannot make one.
    func step(forwards: Bool) {
        guard let context, context.size.width > 0 else { return }
        let split: ExpressivePaneSplit?
        if context.anchors.isEmpty {
            split = .fraction(min(max(share + (forwards ? 0.1 : -0.1), 0), 1))
        } else {
            split = anchor(from: share * context.size.width, forwards: forwards)
        }
        guard let split, !settle(to: split) else { return }
        rest(at: split)
    }

    /// Takes the line from whoever is moving it.
    func dropLine() {
        guard line != nil else { return }
        forgetLine()
        aim()
        objectWillChange.send()
    }

    private func forgetLine() {
        line = nil
        settling = nil
        isHeld = false
    }

    private func rest(at split: ExpressivePaneSplit?) {
        guard let pair = context?.arrangement.pair else { return }
        onSplit(pair, split)
    }

    private func position(of split: ExpressivePaneSplit) -> CGFloat {
        guard let context else { return 0 }
        return split.position(in: context.size.width, spacing: context.rules.directive.columnSpacing)
    }

    private func anchor(from line: CGFloat, forwards: Bool) -> ExpressivePaneSplit? {
        let ahead = context?.anchors.filter { forwards ? position(of: $0) > line + 0.5 : position(of: $0) < line - 0.5 }
        return ahead?.min { abs(position(of: $0) - line) < abs(position(of: $1) - line) }
    }
}

private extension CGRect {
    var vector: SIMD4<Double> { SIMD4(minX, minY, width, height) }
}
