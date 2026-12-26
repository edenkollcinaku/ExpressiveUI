import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// A sideways drag that leaves up and down to the scroll view around it. Foundation's
/// `anchoredDraggable`, as far as the finger goes.
///
/// Offsets and velocities are those of the screen, so they grow to the right.
struct ExpressiveSwipeGesture: ViewModifier {
    let isEnabled: Bool
    /// Whether a drag that sets off to the right, or to the left, is for this view. One that is not
    /// is left to whatever is behind.
    let canBegin: (_ isRightwards: Bool) -> Bool
    /// Returns the offset the drag starts from.
    let onBegin: () -> CGFloat
    let onChange: (CGFloat) -> Void
    let onEnd: (_ velocity: CGFloat) -> Void

    func body(content: Content) -> some View {
        #if os(iOS) && compiler(>=6.0)
        if #available(iOS 18.0, *) {
            content.gesture(ExpressivePanRecognizer(swipe: self))
        } else {
            content.modifier(ExpressiveDragSwipe(swipe: self))
        }
        #else
        content.modifier(ExpressiveDragSwipe(swipe: self))
        #endif
    }

    /// `AssumePointerMoveStoppedMilliseconds`: a finger that lifts this long after it last moved had
    /// stopped, whatever its speed was before.
    static let rest: TimeInterval = 0.04
}

#if os(iOS) && compiler(>=6.0)
/// From iOS 18 a UIKit recogniser can be attached to a SwiftUI view, and it can be asked whether it
/// wants a drag before it takes it.
@available(iOS 18.0, *)
private struct ExpressivePanRecognizer: UIGestureRecognizerRepresentable {
    let swipe: ExpressiveSwipeGesture

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var swipe: ExpressiveSwipeGesture?
        var origin: CGFloat = 0
        var lastMove: TimeInterval = 0

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return false }
            let velocity = pan.velocity(in: nil)
            return abs(velocity.x) > abs(velocity.y) && swipe?.canBegin(velocity.x > 0) == true
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let recognizer = UIPanGestureRecognizer()
        recognizer.maximumNumberOfTouches = 1
        recognizer.delegate = context.coordinator
        context.coordinator.swipe = swipe
        return recognizer
    }

    func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {
        context.coordinator.swipe = swipe
        recognizer.isEnabled = swipe.isEnabled
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        let coordinator = context.coordinator
        let now = ProcessInfo.processInfo.systemUptime
        switch recognizer.state {
        case .began:
            // The distance it took to tell this is a drag is not part of it, or the row would jump.
            recognizer.setTranslation(.zero, in: nil)
            coordinator.origin = swipe.onBegin()
            coordinator.lastMove = now
        case .changed:
            coordinator.lastMove = now
            swipe.onChange(coordinator.origin + recognizer.translation(in: nil).x)
        case .ended:
            let hasStopped = now - coordinator.lastMove > ExpressiveSwipeGesture.rest
            swipe.onEnd(hasStopped ? 0 : recognizer.velocity(in: nil).x)
        case .cancelled, .failed:
            swipe.onEnd(0)
        default:
            break
        }
    }
}
#endif

/// SwiftUI's own drag, which cannot decline one once it has been told about it. Its least distance is
/// longer than the one a scroll view needs, so that the scroll view is first when the finger goes up
/// or down.
private struct ExpressiveDragSwipe: ViewModifier {
    let swipe: ExpressiveSwipeGesture

    private static let distance: CGFloat = 16

    private enum Phase: Equatable {
        case idle, declined
        case dragging(origin: CGFloat, slop: CGFloat, moved: Date)
    }

    @State private var phase = Phase.idle
    /// Falls back to false when the drag ends in any way, also when something else takes it over and
    /// `onEnded` is never called.
    @GestureState private var isActive = false

    func body(content: Content) -> some View {
        content
            .gesture(
                DragGesture(minimumDistance: Self.distance, coordinateSpace: .global)
                    .updating($isActive) { _, isActive, _ in isActive = true }
                    .onChanged(change)
                    .onEnded { value in
                        guard case .dragging(_, _, let moved) = phase else { return }
                        let hasStopped = value.time.timeIntervalSince(moved) > ExpressiveSwipeGesture.rest
                        phase = .idle
                        swipe.onEnd(hasStopped ? 0 : value.velocity.width)
                    },
                including: swipe.isEnabled ? .all : .subviews
            )
            .onChange(of: isActive) { isActive in
                guard !isActive else { return }
                if case .dragging = phase { swipe.onEnd(0) }
                phase = .idle
            }
    }

    private func change(_ value: DragGesture.Value) {
        let translation = value.translation
        switch phase {
        case .declined:
            break
        case .idle:
            guard abs(translation.width) > abs(translation.height), swipe.canBegin(translation.width > 0)
            else {
                phase = .declined
                return
            }
            phase = .dragging(origin: swipe.onBegin(), slop: translation.width, moved: value.time)
        case .dragging(let origin, let slop, _):
            phase = .dragging(origin: origin, slop: slop, moved: value.time)
            swipe.onChange(origin + translation.width - slop)
        }
    }
}
