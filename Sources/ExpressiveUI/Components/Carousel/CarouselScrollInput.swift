import SwiftUI

/// Everything that scrolls a carousel by hand: a finger, a trackpad, a wheel.
///
/// On iOS this is a `UIPanGestureRecognizer`, because that is the one thing the scroll views and the
/// buttons around it know how to share a finger with. SwiftUI's `DragGesture` does not wait to see
/// which way the finger goes, so a carousel using one takes vertical drags away from the page it is
/// on; and it is not told when it is interrupted.
#if canImport(UIKit)
struct CarouselScrollInput: UIViewRepresentable {
    let scroller: CarouselScroller
    let isEnabled: Bool
    let isRightToLeft: Bool

    func makeUIView(context: Context) -> CarouselScrollProbe { CarouselScrollProbe() }

    func updateUIView(_ view: CarouselScrollProbe, context: Context) {
        view.scroller = scroller
        view.isScrollEnabled = isEnabled
        view.isRightToLeft = isRightToLeft
    }

    static func dismantleUIView(_ view: CarouselScrollProbe, coordinator: ()) {
        view.detach()
    }
}

/// Lies over the carousel without being touched, and puts the recogniser on the window, where it sees
/// every touch that lands on the content underneath.
final class CarouselScrollProbe: UIView, UIGestureRecognizerDelegate {
    var scroller: CarouselScroller?
    var isRightToLeft = false
    var isScrollEnabled = true {
        didSet { pan.isEnabled = isScrollEnabled }
    }

    private let pan = CarouselPanGestureRecognizer()
    /// When hit testing last came through here. A touch on something in front of the carousel, a
    /// snackbar say, is inside its bounds but never asks it.
    private var lastHit: TimeInterval?
    private var lastMovement: TimeInterval = 0

    init() {
        super.init(frame: .zero)
        backgroundColor = .clear
        pan.addTarget(self, action: #selector(panned))
        pan.delegate = self
        pan.maximumNumberOfTouches = 1
        // A trackpad's two-finger swipe and a mouse's wheel arrive as a pan with no touches in it. A
        // pointer dragging with its button down is not a scroll, on iPadOS or in Compose.
        pan.allowedScrollTypesMask = .all
        pan.allowedTouchTypes = [
            NSNumber(value: UITouch.TouchType.direct.rawValue),
            NSNumber(value: UITouch.TouchType.pencil.rawValue),
        ]
        pan.grabs = { [weak self] in self?.scroller?.isMoving ?? false }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        if bounds.contains(point) { lastHit = event?.timestamp }
        return nil
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard pan.view !== window else { return }
        detach()
        window?.addGestureRecognizer(pan)
    }

    func detach() {
        pan.view?.removeGestureRecognizer(pan)
        // A recogniser that is taken away does not say that its pan is over.
        scroller?.endDrag(velocity: 0)
    }

    // MARK: Scrolling

    private func distanceTowardsEnd(_ x: CGFloat) -> CGFloat {
        isRightToLeft ? x : -x
    }

    /// How far a finger goes before UIKit calls it a pan.
    private static let hysteresis: CGFloat = 10
    /// `AssumePointerMoveStoppedMilliseconds`. A finger that rested this long before it lifted was not
    /// flinging anything.
    private static let restingTime: TimeInterval = 0.04

    @objc private func panned() {
        guard let scroller else { return }
        let time = ProcessInfo.processInfo.systemUptime

        switch pan.state {
        case .began:
            // The content starts to follow from where the finger was recognised, not from where it
            // landed, so nothing jumps by the slop.
            let translation = distanceTowardsEnd(pan.translation(in: self).x)
            let slop = min(max(translation, -Self.hysteresis), Self.hysteresis)
            pan.setTranslation(.zero, in: self)
            scroller.beginDrag(slop: slop)
            scroller.drag(by: translation - slop)
            lastMovement = time
        case .changed:
            let distance = distanceTowardsEnd(pan.translation(in: self).x)
            pan.setTranslation(.zero, in: self)
            guard distance != 0 else { return }
            scroller.drag(by: distance)
            lastMovement = time
        case .ended:
            let isResting = time - lastMovement > Self.restingTime
            scroller.endDrag(velocity: isResting ? 0 : distanceTowardsEnd(pan.velocity(in: self).x))
        case .cancelled, .failed:
            // Interrupted by a call, an alert or another gesture: it still has to land on an item.
            scroller.endDrag(velocity: 0)
        default:
            break
        }
    }

    // MARK: Sharing the finger

    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive event: UIEvent) -> Bool {
        lastHit != nil && lastHit == event.timestamp
    }

    override func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
        guard recognizer === pan, let scroller else { return true }
        // A finger that stopped a moving carousel has it already.
        if scroller.isMoving, pan.numberOfTouches > 0 { return true }

        let translation = pan.translation(in: self)
        let movement = translation == .zero ? pan.velocity(in: self) : translation
        guard abs(movement.x) > abs(movement.y) else { return false }
        // Dragged past its end with a pager behind it, the carousel leaves the drag to the pager.
        return scroller.canScroll(distanceTowardsEnd(movement.x)) || !isInsideHorizontalScrollView
    }

    /// Scroll views, sheets and drawers behind the carousel wait until it has decided. It decides as
    /// soon as the finger has gone far enough to have a direction. Going back from the edge of the
    /// screen does not wait.
    func gestureRecognizer(
        _ recognizer: UIGestureRecognizer,
        shouldBeRequiredToFailBy other: UIGestureRecognizer
    ) -> Bool {
        guard other is UIPanGestureRecognizer,
              !(other is UIScreenEdgePanGestureRecognizer),
              !(other is CarouselPanGestureRecognizer),
              let view = other.view
        else { return false }
        return isDescendant(of: view)
    }

    func gestureRecognizer(
        _ recognizer: UIGestureRecognizer,
        shouldRequireFailureOf other: UIGestureRecognizer
    ) -> Bool {
        other is UIScreenEdgePanGestureRecognizer
    }

    private var isInsideHorizontalScrollView: Bool {
        var view = superview
        while let current = view {
            if let scrollView = current as? UIScrollView, scrollView.contentSize.width > scrollView.bounds.width {
                return true
            }
            view = current.superview
        }
        return false
    }
}

/// A pan that begins the moment a finger lands on a carousel that is still moving, so that the finger
/// catches it and the item underneath does not take the touch for a tap.
final class CarouselPanGestureRecognizer: UIPanGestureRecognizer {
    var grabs: () -> Bool = { false }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesBegan(touches, with: event)
        if state == .possible, grabs() { state = .began }
    }
}
#else
struct CarouselScrollInput: NSViewRepresentable {
    let scroller: CarouselScroller
    let isEnabled: Bool
    let isRightToLeft: Bool

    func makeNSView(context: Context) -> CarouselScrollProbe { CarouselScrollProbe() }

    func updateNSView(_ view: CarouselScrollProbe, context: Context) {
        view.scroller = scroller
        view.isScrollEnabled = isEnabled
        view.isRightToLeft = isRightToLeft
    }
}

/// Lies over the carousel for scroll events only, so a click goes through to the item underneath.
final class CarouselScrollProbe: NSView {
    var scroller: CarouselScroller?
    var isScrollEnabled = true
    var isRightToLeft = false

    /// Who a two-finger swipe belongs to, decided when it begins. The momentum that follows it belongs
    /// to the same one.
    private enum Owner {
        case carousel, parent
    }

    private var owner = Owner.parent
    private var velocity = CarouselVelocityTracker()
    /// The end of a turn of a smooth wheel, which is however long after its last event.
    private var endOfTurn: DispatchWorkItem?
    /// `ScrollProgressTimeout`.
    private static let turnTimeout: TimeInterval = 0.05

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window == nil else { return }
        if owner == .carousel { scroller?.endDrag(velocity: 0) }
        endOfTurn?.perform()
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard isScrollEnabled, NSApp.currentEvent?.type == .scrollWheel else { return nil }
        return super.hitTest(point)
    }

    override func scrollWheel(with event: NSEvent) {
        guard let scroller else { return super.scrollWheel(with: event) }
        let distance = (isRightToLeft ? 1 : -1) * event.scrollingDeltaX
        let isHorizontal = abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY)

        // Another hand on it ends the turn of a wheel.
        if !event.phase.isEmpty { endOfTurn?.perform() }

        // Fingers resting on the trackpad stop the carousel as a finger on it would.
        if event.phase.contains(.mayBegin), scroller.isMoving {
            owner = .carousel
            scroller.beginDrag()
            return
        }

        if event.phase.contains(.began) {
            owner = scroller.isDragging || isHorizontal ? .carousel : .parent
            velocity = CarouselVelocityTracker()
            if owner == .carousel, !scroller.isDragging { scroller.beginDrag() }
        }

        // A wheel has no phases, only notches, or else a stream of points.
        if event.phase.isEmpty, event.momentumPhase.isEmpty {
            guard isHorizontal else { return super.scrollWheel(with: event) }
            guard event.hasPreciseScrollingDeltas else { return scroller.turnWheel(by: distance) }
            turn(by: distance, at: event.timestamp, with: event)
            return
        }

        guard owner == .carousel else { return super.scrollWheel(with: event) }
        // The carousel has a fling of its own.
        guard event.momentumPhase.isEmpty else { return }

        if event.phase.contains(.began) || event.phase.contains(.changed) {
            scroller.drag(by: distance)
            velocity.add(distance, at: event.timestamp)
        } else if event.phase.contains(.ended) {
            scroller.endDrag(velocity: velocity.velocity(at: event.timestamp))
        } else if event.phase.contains(.cancelled) {
            scroller.endDrag(velocity: 0)
        }
    }

    /// A wheel without notches: the row goes along with it, and lands when no more comes, as in
    /// `MouseWheelScrollingLogic`. Many small events are one turn.
    private func turn(by distance: CGFloat, at time: TimeInterval, with event: NSEvent) {
        guard let scroller else { return }
        if endOfTurn == nil {
            guard !scroller.isDragging, scroller.canScroll(distance) else { return super.scrollWheel(with: event) }
            velocity = CarouselVelocityTracker()
            scroller.beginDrag()
        }
        // Nothing gives at the end of the list: only a finger stretches it.
        scroller.drag(by: distance, stretches: false)
        velocity.add(distance, at: time)

        endOfTurn?.cancel()
        let end = DispatchWorkItem { [weak self] in
            guard let self else { return }
            // It is still due after it has been brought forward, and would end the next turn.
            endOfTurn?.cancel()
            endOfTurn = nil
            let measured = velocity.velocity(at: time)
            // One event by itself has no velocity: it is taken for a tenth of a second, and no faster than
            // `AnimationSpeed`.
            let assumed = min(max(distance / 0.1, -1000), 1000)
            scroller.endDrag(velocity: measured == 0 ? assumed : measured)
        }
        endOfTurn = end
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.turnTimeout, execute: end)
    }
}
#endif

/// How fast a scroll is going, from the last tenth of a second of it. AppKit reports how far a swipe
/// went and leaves this to whoever asks.
struct CarouselVelocityTracker {
    /// `HorizonMilliseconds`.
    private static let horizon: TimeInterval = 0.1
    /// `AssumePointerMoveStoppedMilliseconds`.
    private static let restingTime: TimeInterval = 0.04

    private var samples: [(time: TimeInterval, distance: CGFloat)] = []

    mutating func add(_ distance: CGFloat, at time: TimeInterval) {
        samples.append((time, distance))
        samples.removeAll { time - $0.time > Self.horizon }
    }

    func velocity(at time: TimeInterval) -> CGFloat {
        guard let first = samples.first, let last = samples.last,
              last.time > first.time, time - last.time <= Self.restingTime
        else { return 0 }
        // The first sample is where the measuring starts, so what it moved is not part of it.
        let distance = samples.dropFirst().reduce(0) { $0 + $1.distance }
        return distance / CGFloat(last.time - first.time)
    }
}
