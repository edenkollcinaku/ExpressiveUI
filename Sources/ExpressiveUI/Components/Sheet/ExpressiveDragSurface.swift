import SwiftUI

/// What a drag moves: a bottom sheet or a drawer.
@MainActor
struct ExpressiveDragTarget {
    /// Whether a touch that lands now counts.
    var isEnabled: () -> Bool
    /// Whether a touch takes hold at once, without having to move first. Compose's
    /// `startDragImmediately`.
    var catchesTouches: () -> Bool
    var hold: () -> Void
    /// Moves by a distance in points, and returns how much of it there was room for.
    var move: (CGFloat) -> CGFloat
    var release: (_ velocity: CGFloat) -> Void
    /// Whether there is anywhere to go in the direction of a negative and of a positive movement.
    var hasRoom: () -> (backward: Bool, forward: Bool)
}

extension View {
    /// Lets a drag anywhere on this view move `target`: Compose's `anchoredDraggable`, together with
    /// the nested scroll connection that has a list and the sheet it is in share one finger.
    func expressiveDrag(_ axis: Axis, _ target: ExpressiveDragTarget) -> some View {
        modifier(ExpressiveDragModifier(axis: axis, target: target))
    }
}

/// Compose's `VelocityTracker` takes a finger that has not moved for 40ms to have stopped. The
/// systems here go on reporting the speed it last had, and a sheet put down with care would fly off.
struct ExpressiveStillness {
    /// `AssumePointerMoveStoppedMilliseconds`.
    static let limit: TimeInterval = 0.04

    private var lastMove: TimeInterval = 0

    mutating func moved(at time: TimeInterval) { lastMove = time }

    /// What `velocity` is worth when the finger is lifted at `time`.
    func velocity(_ velocity: CGFloat, at time: TimeInterval) -> CGFloat {
        time - lastMove > Self.limit ? 0 : velocity
    }
}

#if canImport(UIKit)
import UIKit
import UIKit.UIGestureRecognizerSubclass

private struct ExpressiveDragModifier: ViewModifier {
    let axis: Axis
    let target: ExpressiveDragTarget

    func body(content: Content) -> some View {
        content.background(
            ExpressiveOnScreen { ExpressiveDragProbe(axis: axis, target: target) }
                .ignoresSafeArea()
                .accessibilityHidden(true)
        )
    }
}

/// Fills the view that can be dragged, and recognises drags on whatever is drawn over it.
///
/// SwiftUI's own `DragGesture` cannot do this. It either loses to a scroll view or runs beside it, and
/// here the two have to share: a finger that pulls a list down past its top is pulling the sheet from
/// there on, without letting go. So the recogniser is UIKit's, on the hosting view, and a scroll view
/// under the finger is followed through its own.
private struct ExpressiveDragProbe: UIViewRepresentable {
    let axis: Axis
    let target: ExpressiveDragTarget

    func makeUIView(context: Context) -> ExpressiveDragProbeView {
        ExpressiveDragProbeView(axis: axis, target: target)
    }

    func updateUIView(_ view: ExpressiveDragProbeView, context: Context) {
        view.target = target
    }
}

private final class ExpressiveDragProbeView: UIView, UIGestureRecognizerDelegate {
    private let axis: Axis
    var target: ExpressiveDragTarget

    private let pan = CatchingPanGestureRecognizer()
    private lazy var scroll = ExpressiveSharedScroll { [unowned self] in target }

    /// `ViewConfiguration.touchSlop`: how far a finger moves before it is a drag.
    private static let slop: CGFloat = 8
    private var last: CGFloat = 0
    private var stillness = ExpressiveStillness()
    private var isHolding = false

    init(axis: Axis, target: ExpressiveDragTarget) {
        self.axis = axis
        self.target = target
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        pan.delegate = self
        pan.maximumNumberOfTouches = 1
        pan.catchesTouches = { [unowned self] in self.target.catchesTouches() }
        pan.addTarget(self, action: #selector(panned))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        pan.view?.removeGestureRecognizer(pan)
        guard window != nil else {
            // A recogniser that is taken away in the middle of a drag never says that it ended.
            if isHolding { release(velocity: 0) }
            scroll.unfollow()
            return
        }
        // The view of the nearest controller holds everything SwiftUI draws in the same tree, and
        // nothing of the pages next to it.
        var host = superview
        while let view = host, !(view.next is UIViewController), let next = view.superview { host = next }
        host?.addGestureRecognizer(pan)
    }

    @objc private func panned(_ pan: UIPanGestureRecognizer) {
        let movement = along(self.pan.movement)
        switch pan.state {
        case .began:
            isHolding = true
            target.hold()
            // The movement that made it a drag is not part of it.
            last = min(max(movement, -Self.slop), Self.slop)
            advance(to: movement)
        case .changed:
            advance(to: movement)
        case .ended:
            advance(to: movement)
            release(velocity: stillness.velocity(along(pan.velocity(in: window)), at: CACurrentMediaTime()))
        case .cancelled, .failed:
            release(velocity: 0)
        default:
            break
        }
    }

    private func release(velocity: CGFloat) {
        isHolding = false
        target.release(velocity)
    }

    private func advance(to movement: CGFloat) {
        if movement != last { stillness.moved(at: CACurrentMediaTime()) }
        _ = target.move(movement - last)
        last = movement
    }

    private func along(_ point: CGPoint) -> CGFloat { axis == .vertical ? point.y : point.x }

    // MARK: UIGestureRecognizerDelegate

    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard target.isEnabled(), bounds.contains(touch.location(in: self)) else { return false }
        guard axis == .vertical, let scrollView = verticalScrollView(around: touch.view) else { return true }
        if target.catchesTouches() { return true }
        scroll.follow(scrollView)
        return false
    }

    override func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
        guard recognizer === pan, !target.catchesTouches() else { return true }
        let across = axis == .vertical ? pan.movement.x : pan.movement.y
        return abs(along(pan.movement)) > abs(across)
    }

    /// The system's own swipe back from the edge of the screen goes first, as it does on Android. So does
    /// the swipe that uncovers what a row of a list can do: in Compose the row would hear of it first,
    /// unless the drawer is moving. Then the finger is for catching it.
    func gestureRecognizer(
        _ recognizer: UIGestureRecognizer, shouldRequireFailureOf other: UIGestureRecognizer
    ) -> Bool {
        if other is UIScreenEdgePanGestureRecognizer { return true }
        guard axis == .horizontal, !target.catchesTouches(), let list = other.view as? UIScrollView else { return false }
        return other is UIPanGestureRecognizer && other !== list.panGestureRecognizer
    }

    private func verticalScrollView(around view: UIView?) -> UIScrollView? {
        var view = view
        while let candidate = view, candidate !== pan.view {
            if let scrollView = candidate as? UIScrollView, scrollView.isScrollEnabled,
               scrollView.alwaysBounceVertical || scrollView.contentSize.height > scrollView.bounds.height {
                return scrollView
            }
            view = candidate.superview
        }
        return nil
    }
}

/// A pan that can take hold on the touch itself, for something caught in flight.
private final class CatchingPanGestureRecognizer: UIPanGestureRecognizer {
    var catchesTouches: () -> Bool = { false }
    private var start = CGPoint.zero

    /// A tooltip that comes up takes the touch from everything else, by switching it off and on. The
    /// button is to lose it, but on Android a sheet held by its handle can still be dragged from there.
    override var isEnabled: Bool {
        get { super.isEnabled }
        set {}
    }

    /// How far the finger is from where it landed. The pan's own translation will not do: it leaves out
    /// what made it a pan, which for a flick is all there is when it asks whether to begin.
    var movement: CGPoint {
        let place = location(in: nil)
        return CGPoint(x: place.x - start.x, y: place.y - start.y)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesBegan(touches, with: event)
        if state == .possible { start = location(in: nil) }
        if state == .possible, catchesTouches() { state = .began }
    }
}

/// Shares a finger between a sheet and the scroll view inside it. Compose's
/// `ConsumeSwipeWithinBottomSheetBoundsNestedScrollConnection`: upwards the sheet moves first and the
/// list gets what is left, downwards it is the other way round, and a fling goes to whichever of the
/// two the finger was moving.
///
/// It listens to the scroll view's own recogniser, after the scroll view has. So by the time it hears
/// of a movement the list has made all of it, and what it does is take back the sheet's share.
@MainActor
private final class ExpressiveSharedScroll: NSObject {
    private let target: () -> ExpressiveDragTarget
    private weak var scrollView: UIScrollView?
    private var last: CGFloat = 0
    /// Where the list was before the movement that is being shared.
    private var scrolled: CGFloat = 0
    private var stillness = ExpressiveStillness()
    private var isHolding = false

    init(target: @escaping () -> ExpressiveDragTarget) {
        self.target = target
    }

    /// Called for every touch that lands on `scrollView`.
    func follow(_ scrollView: UIScrollView) {
        if scrollView !== self.scrollView {
            unfollow()
            self.scrollView = scrollView
            scrollView.panGestureRecognizer.addTarget(self, action: #selector(panned))
        }
        scrolled = scrollView.contentOffset.y
    }

    func unfollow() {
        if isHolding { letGo(velocity: 0) }
        scrollView?.panGestureRecognizer.removeTarget(self, action: #selector(panned))
        scrollView = nil
    }

    private func top(of scrollView: UIScrollView) -> CGFloat { -scrollView.adjustedContentInset.top }

    @objc private func panned(_ pan: UIPanGestureRecognizer) {
        guard let scrollView else { return }
        switch pan.state {
        case .began:
            isHolding = true
            target().hold()
            stillness.moved(at: CACurrentMediaTime())
            // The list may have come some way already, and a flick all of it.
            share(scrolled - scrollView.contentOffset.y, pan, scrollView)
        case .changed:
            advance(pan, scrollView)
        case .ended:
            advance(pan, scrollView)
            let velocity = pan.velocity(in: scrollView.window).y
            release(scrollView, velocity: stillness.velocity(velocity, at: CACurrentMediaTime()))
        case .cancelled, .failed:
            letGo(velocity: 0)
        default:
            break
        }
    }

    private func letGo(velocity: CGFloat) {
        isHolding = false
        target().release(velocity)
    }

    private func advance(_ pan: UIPanGestureRecognizer, _ scrollView: UIScrollView) {
        let delta = pan.translation(in: scrollView.window).y - last
        if delta != 0 { stillness.moved(at: CACurrentMediaTime()) }
        share(delta, pan, scrollView)
    }

    private func share(_ delta: CGFloat, _ pan: UIPanGestureRecognizer, _ scrollView: UIScrollView) {
        defer {
            last = pan.translation(in: scrollView.window).y
            scrolled = scrollView.contentOffset.y
        }

        let above = scrolled - top(of: scrollView)
        let offered: CGFloat
        if delta < 0 {
            // A list still springing back from beyond its top has that to do first.
            offered = above < 0 ? 0 : delta
        } else {
            // One that can be pulled to refresh wants the rest of the pull for itself.
            offered = scrollView.refreshControl == nil ? max(delta - max(above, 0), 0) : 0
        }
        guard offered != 0 else { return }
        let taken = target().move(offered)
        guard taken != 0 else { return }

        scrollView.contentOffset.y = scrolled - (delta - taken)
        // And as if the finger had never made the sheet's part of the movement.
        var translationInView = pan.translation(in: scrollView)
        translationInView.y -= taken
        pan.setTranslation(translationInView, in: scrollView)
    }

    private func release(_ scrollView: UIScrollView, velocity: CGFloat) {
        let distance = scrollView.contentOffset.y - top(of: scrollView)
        let room = target().hasRoom()
        if velocity < 0 {
            if room.backward { stop(scrollView) }
            letGo(velocity: room.backward ? velocity : 0)
        } else if distance <= 0 {
            if room.forward { stop(scrollView) }
            letGo(velocity: room.forward ? velocity : 0)
        } else {
            // A list that coasts to its top stops there. Compose does hand the sheet what is left of
            // the speed, but at rest on an anchor the nearest one downwards is the one it is on.
            letGo(velocity: 0)
        }
    }

    private func stop(_ scrollView: UIScrollView) {
        scrollView.setContentOffset(scrollView.contentOffset, animated: false)
    }
}
#else
private struct ExpressiveDragModifier: ViewModifier {
    let axis: Axis
    let target: ExpressiveDragTarget
    @State private var last: CGFloat?
    @State private var stillness = ExpressiveStillness()
    @GestureState private var isDragging = false

    /// A mouse drags a sheet and a wheel scrolls a list, so on a Mac the two never share.
    func body(content: Content) -> some View {
        content.gesture(
            DragGesture(minimumDistance: 8, coordinateSpace: .global)
                .updating($isDragging) { _, isDragging, _ in isDragging = true }
                .onChanged { value in
                    let translation = axis == .vertical ? value.translation.height : value.translation.width
                    if last == nil {
                        guard target.isEnabled() else { return }
                        target.hold()
                    }
                    _ = target.move(translation - (last ?? translation))
                    if translation != last { stillness.moved(at: value.time.timeIntervalSinceReferenceDate) }
                    last = translation
                }
                .onEnded { value in
                    guard last != nil else { return }
                    last = nil
                    // What SwiftUI predicts is a quarter of a second further on.
                    let ahead = axis == .vertical
                        ? value.predictedEndTranslation.height - value.translation.height
                        : value.predictedEndTranslation.width - value.translation.width
                    target.release(stillness.velocity(ahead * 4, at: value.time.timeIntervalSinceReferenceDate))
                }
        )
        // A gesture that is cancelled ends without `onEnded`.
        .onChange(of: isDragging) { isDragging in
            guard !isDragging, last != nil else { return }
            last = nil
            target.release(0)
        }
    }
}
#endif
