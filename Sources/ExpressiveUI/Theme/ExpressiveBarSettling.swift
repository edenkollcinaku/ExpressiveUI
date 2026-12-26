import SwiftUI

/// What a bar does by itself once it has been let go half way: it goes on at the speed it had, slows
/// down, and springs to whichever end is nearer. A port of `settleAppBar`, of which Compose has a copy
/// each for the bottom app bar, the floating toolbar and the search bar.
struct ExpressiveBarSettle: Equatable {
    private enum Phase: Equatable {
        case fling(CarouselDecay)
        case snap
        case done
    }

    /// How far the bar is from being whole, between `limit` and 0.
    private(set) var offset: CGFloat
    private let limit: CGFloat
    private let snap: ExpressiveSpring?
    private var phase: Phase
    /// Where and when the phase began.
    private var origin: CGFloat
    private var start: TimeInterval

    /// - Parameters:
    ///   - limit: the offset at which the bar is as short as it gets, or out of sight. Negative.
    ///   - velocity: in points per second, positive towards being whole.
    ///   - snap: what takes it to the nearer end. With `nil` it stays where it has got to.
    ///   - flings: whether it goes on at `velocity` first.
    init(
        offset: CGFloat, limit: CGFloat, velocity: CGFloat, snap: ExpressiveSpring?, flings: Bool = true,
        at time: TimeInterval
    ) {
        self.offset = offset
        self.limit = limit
        self.snap = snap
        origin = offset
        start = time

        let fraction = limit < 0 ? offset / limit : 0
        if fraction < 0.01 || fraction >= 1 {
            phase = .done
        } else if flings, abs(velocity) > 1 {
            phase = .fling(CarouselDecay(velocity: velocity))
        } else {
            phase = .snap
        }
    }

    var isDone: Bool { phase == .done }

    mutating func advance(to time: TimeInterval) {
        let elapsed = max(0, time - start)
        switch phase {
        case let .fling(decay):
            let wanted = origin + decay.travelled(at: elapsed)
            offset = min(max(wanted, limit), 0)
            if abs(wanted - offset) > 0.5 || elapsed >= decay.duration {
                phase = .snap
                origin = offset
                start = time
            }
        case .snap:
            guard let snap, offset < 0, offset > limit else { return phase = .done }
            let target = origin / limit < 0.5 ? 0 : limit
            let motion = CarouselMotion(
                curve: .spring(snap, target: target, stopsAtTarget: false), start: start, origin: origin, velocity: 0
            )
            let sample = motion.sample(at: time)
            offset = min(max(sample.offset, limit), 0)
            if sample.isFinished { phase = .done }
        case .done:
            break
        }
    }
}

/// Runs an ``ExpressiveBarSettle`` on the screen's clock.
@MainActor
final class ExpressiveBarSettling {
    private let clock: ExpressiveFrameClock

    init(clock: ExpressiveFrameClock? = nil) {
        self.clock = clock ?? ExpressiveFrameClock()
    }

    /// - Parameter move: given where the bar is now, on every frame.
    func start(
        from offset: CGFloat, limit: CGFloat, velocity: CGFloat, snap: ExpressiveSpring?, flings: Bool = true,
        move: @escaping (CGFloat) -> Void
    ) {
        stop()
        var settle = ExpressiveBarSettle(
            offset: offset, limit: limit, velocity: velocity, snap: snap, flings: flings, at: 0
        )
        guard !settle.isDone else { return }
        clock.start { [weak self] elapsed in
            settle.advance(to: elapsed)
            // `move` may start another.
            if settle.isDone { self?.stop() }
            move(settle.offset)
        }
    }

    /// Leaves the bar where it is.
    func stop() { clock.stop() }
}
