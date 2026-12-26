import Combine
import QuartzCore
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// What moves a carousel: the finger while there is one, and a ``CarouselMotion`` once there is not.
///
/// It is apart from ``ExpressiveCarouselState`` because it changes on every frame. Only the carousel's
/// own viewport watches it, so a screen holding the state is not drawn again for each of them.
///
/// Every movement is a function of time that this asks for a value once a frame, rather than a SwiftUI
/// animation. A SwiftUI animation tells nobody where it has got to, and both the size of an item and
/// where a finger picks the carousel up from depend on that.
@MainActor
final class CarouselScroller: ObservableObject {
    @Published private(set) var position: CarouselPosition
    /// How far the finger has pulled past the end of the list, or past the start if negative. Android
    /// shows it by stretching the row. See ``CarouselStretch``.
    @Published private(set) var pull: CGFloat = 0
    private(set) var metrics = CarouselMetrics.empty
    private(set) var isDragging = false
    var fling: ExpressiveCarouselFling = .singleAdvance
    /// A slow finger leaves it at whichever item is closer, as a `LazyRow` that snaps does. A pager, which
    /// is what a carousel is, goes by how far the finger went from where it landed.
    var landsOnNearest = false
    /// Called after the position changes, or whether it is moving does.
    var onChange: () -> Void = {}

    private var motion: CarouselMotion?
    /// The stretch letting go, which it does by itself while the carousel goes where it is going.
    private var recoil: CarouselMotion?
    /// What the motion does next: a fling that has run out is landed by a spring.
    private var landsWhenFinished = false
    /// The item code asked for, while the carousel is on its way there.
    private var destination: (item: Int, spring: ExpressiveSpring)?
    /// How far the finger has gone since it landed, positive towards the end of the list. It includes
    /// what it took to be called a drag, though the items do not move by that.
    private var dragged: CGFloat = 0

    private let clock: CarouselClock
    private let now: () -> TimeInterval

    init(position: CarouselPosition, now: @escaping () -> TimeInterval = CACurrentMediaTime) {
        self.position = position
        self.now = now
        clock = CarouselClock()
        clock.scroller = self
    }

    var isMoving: Bool { motion != nil }

    /// Where the carousel is in a layout. The position is kept as an item and a fraction, so this has
    /// an answer for a layout the scroller has not been told about yet.
    func offset(in metrics: CarouselMetrics) -> CGFloat {
        metrics.offset(at: position)
    }

    private var offset: CGFloat { offset(in: metrics) }

    // MARK: Layout

    /// Takes a new width, a new arrangement or a different number of items. The item in focus stays in
    /// focus, and anything under way is worked out again from where it had got to.
    func layOut(_ metrics: CarouselMetrics) {
        let previous = self.metrics
        guard metrics != previous else { return }
        self.metrics = metrics
        if pull != 0 { pull = 0 }
        recoil = nil
        // With nothing to show yet, the item to start at is kept for when there is.
        guard !metrics.isEmpty else { return stop() }

        if position.item >= metrics.itemCount {
            move(to: metrics.restingOffset(of: metrics.itemCount - 1))
        }
        guard let motion else { return }
        // Items that come or go beyond where it is heading are no reason to start again.
        if metrics.strategy == previous.strategy,
           motion.target < min(metrics.maxScrollOffset, previous.maxScrollOffset),
           metrics.position(at: motion.target) == previous.position(at: motion.target) { return }

        if let destination {
            animate(to: destination.item, spring: destination.spring)
        } else {
            let velocity = motion.sample(at: now()).velocity
            self.motion = nil
            dragged = 0
            release(velocity: velocity)
        }
    }

    // MARK: Dragging

    /// A finger landing stops whatever was moving, where it is.
    ///
    /// - Parameter slop: How far the finger went before this was a drag, positive towards the end of the
    ///   list.
    func beginDrag(slop: CGFloat = 0) {
        motion = nil
        recoil = nil
        destination = nil
        landsWhenFinished = false
        clock.stop()
        dragged = slop
        isDragging = true
        onChange()
    }

    /// - Parameters:
    ///   - distance: Points towards the end of the list.
    ///   - stretches: Whether the row gives way past its ends.
    func drag(by distance: CGFloat, stretches: Bool = true) {
        guard isDragging, distance.isFinite, distance != 0 else { return }
        dragged += distance
        // A pull is let out again before the items move.
        let relaxed = pull * distance < 0 ? min(max(distance, -abs(pull)), abs(pull)) : 0
        let target = offset + distance - relaxed
        move(to: target)
        // A carousel with nowhere to scroll does not stretch either.
        guard stretches, metrics.maxScrollOffset > 0 else { return }
        let width = metrics.strategy.availableSpace
        let pull = min(max(pull + relaxed + target - metrics.clampedOffset(target), -width), width)
        if pull != self.pull { self.pull = pull }
    }

    /// - Parameter velocity: Points per second towards the end of the list.
    func endDrag(velocity: CGFloat) {
        guard isDragging else { return }
        isDragging = false
        release(velocity: velocity)
        guard pull != 0 else { return }
        recoil = CarouselMotion(
            curve: .spring(CarouselStretch.spring, target: 0, stopsAtTarget: true),
            start: now(),
            origin: pull,
            velocity: 0
        )
        clock.start()
    }

    /// `maximumFlingVelocity`.
    private static let maximumVelocity: CGFloat = 8000

    private func release(velocity: CGFloat) {
        guard !metrics.isEmpty else { return stop() }
        let velocity = velocity.isFinite
            ? min(max(velocity, -Self.maximumVelocity), Self.maximumVelocity)
            : 0

        switch fling.behavior {
        case .noSnap:
            glide(velocity: velocity, distance: .infinity, landsWhenFinished: false)
        case .singleAdvance:
            land(velocity: velocity)
        case .multiBrowse:
            let approach = metrics.approachDistance(from: offset, velocity: velocity)
            if approach == 0 {
                land(velocity: velocity)
            } else {
                glide(velocity: velocity, distance: approach, landsWhenFinished: true)
            }
        }
    }

    /// Lets the carousel run down, as far as `distance` and no further than either end of the list. It
    /// stops dead there, as it does on Android, where only a finger stretches it.
    private func glide(velocity: CGFloat, distance: CGFloat, landsWhenFinished: Bool) {
        let decay = CarouselDecay(velocity: velocity)
        let reach = min(abs(decay.distance), abs(distance)) * (velocity < 0 ? -1 : 1)
        let target = metrics.clampedOffset(offset + reach)
        guard target != offset else { return landsWhenFinished ? land(velocity: 0) : stop() }
        self.landsWhenFinished = landsWhenFinished
        start(.decay(decay, distance: target - offset), velocity: velocity)
    }

    /// Springs onto the item this movement ends at.
    private func land(velocity: CGFloat) {
        let target = metrics.snapOffset(from: offset, velocity: velocity, dragged: landsOnNearest ? 0 : dragged)
        landsWhenFinished = false
        guard abs(target - offset) > 0.01 else {
            move(to: target)
            return stop()
        }
        start(.spring(fling.snapSpring, target: target, stopsAtTarget: true), velocity: velocity)
    }

    /// Whether there is anything left to scroll to in that direction.
    func canScroll(_ distance: CGFloat) -> Bool {
        distance < 0 ? offset > 0.01 : offset < metrics.maxScrollOffset - 0.01
    }

    // MARK: Wheels

    /// `AndroidConfig` scrolls 64dp for one notch of a wheel.
    static let wheelNotch: CGFloat = 64

    /// Turns the wheel of a mouse. One notch of it is enough of a fling to move a carousel that lands
    /// on its items one item on, and moves one that does not by the notch.
    func turnWheel(by notches: CGFloat) {
        guard !isDragging, !metrics.isEmpty, notches != 0 else { return }
        if fling.behavior == .noSnap {
            let target = metrics.clampedOffset((wheelTarget ?? offset) + notches * Self.wheelNotch)
            guard target != offset else { return }
            start(.spring(fling.snapSpring, target: target, stopsAtTarget: true), velocity: 0)
        } else {
            // Notches come faster than the carousel does, and each counts for an item.
            animate(to: (destination?.item ?? position.item) + (notches > 0 ? 1 : -1), spring: fling.snapSpring)
        }
    }

    private var wheelTarget: CGFloat? {
        guard case let .spring(_, target, _)? = motion?.curve else { return nil }
        return target
    }

    // MARK: From code

    func jump(to item: Int) {
        guard !isDragging else { return }
        position = CarouselPosition(item: metrics.isEmpty ? max(item, 0) : metrics.clampedItem(item))
        stop()
    }

    /// `animateScrollToPage`.
    func animate(to item: Int, spring: ExpressiveSpring) {
        guard !isDragging else { return }
        guard !metrics.isEmpty else { return jump(to: item) }
        let item = metrics.clampedItem(item)

        // From far away, start one viewport short of it rather than spin through everything between.
        let visible = metrics.visibleItems(at: offset)
        if !visible.contains(item), abs(item - visible.lowerBound) >= Self.longestAnimatedScroll {
            // Compose goes there even when that is behind it, and the row starts by jumping backwards.
            if item > visible.lowerBound {
                move(to: max(offset, metrics.restingOffset(of: metrics.clampedItem(item - visible.count))))
            } else {
                move(to: min(offset, metrics.restingOffset(of: metrics.clampedItem(item + visible.count))))
            }
        }

        landsWhenFinished = false
        let target = metrics.restingOffset(of: item)
        guard abs(target - offset) > 0.01 else {
            position = CarouselPosition(item: item)
            return stop()
        }
        destination = (item, spring)
        start(.spring(spring, target: target, stopsAtTarget: false), velocity: 0)
    }

    /// `MaxPagesForAnimateScroll`.
    private static let longestAnimatedScroll = 3

    // MARK: Moving

    private func start(_ curve: CarouselMotion.Curve, velocity: CGFloat) {
        motion = CarouselMotion(curve: curve, start: now(), origin: offset, velocity: velocity)
        clock.start()
        onChange()
    }

    func stop() {
        motion = nil
        destination = nil
        landsWhenFinished = false
        isDragging = false
        if recoil == nil { clock.stop() }
        onChange()
    }

    func advance(to time: TimeInterval) {
        if let recoil {
            let sample = recoil.sample(at: time)
            pull = sample.offset
            if sample.isFinished { self.recoil = nil }
        }
        guard let motion else {
            if recoil == nil { clock.stop() }
            return
        }
        let sample = motion.sample(at: time)
        move(to: sample.offset)
        guard sample.isFinished else { return }

        if landsWhenFinished {
            self.motion = nil
            land(velocity: sample.velocity)
        } else {
            if let destination { position = CarouselPosition(item: destination.item) }
            stop()
        }
    }

    private func move(to offset: CGFloat) {
        guard !metrics.isEmpty, offset.isFinite else { return }
        let position = metrics.position(at: metrics.clampedOffset(offset))
        guard position != self.position else { return }
        self.position = position
        onChange()
    }
}

/// Calls back once for every frame the screen draws, for as long as something is moving.
@MainActor
private final class CarouselClock: NSObject {
    weak var scroller: CarouselScroller?

    private var stopTicking: (() -> Void)?

    func start() {
        guard stopTicking == nil else { return }
        #if canImport(UIKit)
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        stopTicking = link.invalidate
        #else
        if #available(macOS 14, *), let link = NSScreen.main?.displayLink(target: self, selector: #selector(tick)) {
            link.add(to: .main, forMode: .common)
            stopTicking = link.invalidate
        } else {
            // macOS 13 has no display link to ask a screen for.
            let timer = Timer(timeInterval: 1 / 60, target: self, selector: #selector(fire), userInfo: nil, repeats: true)
            RunLoop.main.add(timer, forMode: .common)
            stopTicking = timer.invalidate
        }
        #endif
    }

    func stop() {
        stopTicking?()
        stopTicking = nil
    }

    /// The time the frame will be on screen, not the time it is being worked out.
    @available(macOS 14, *)
    @objc private func tick(_ link: CADisplayLink) {
        advance(to: link.targetTimestamp)
    }

    /// The display link keeps the clock alive, so a carousel that goes away while it is moving is
    /// noticed here.
    private func advance(to time: TimeInterval) {
        guard let scroller else { return stop() }
        scroller.advance(to: time)
    }

    #if !canImport(UIKit)
    @objc private func fire(_ timer: Timer) {
        advance(to: CACurrentMediaTime())
    }
    #endif
}
