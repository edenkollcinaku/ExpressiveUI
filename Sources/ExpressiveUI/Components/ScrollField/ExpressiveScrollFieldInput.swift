import SwiftUI

/// Drags the wheel.
///
/// A field is often inside something that scrolls the same way, a sheet or a form, and there the
/// field has to win. SwiftUI leaves that to chance, so from iOS 18, which can take a recogniser of
/// UIKit's, the scroll view is told to wait for this one.
struct ScrollFieldDragging: ViewModifier {
    let isEnabled: Bool
    let began: () -> Void
    /// How far the wheel has gone since it was taken hold of. Down is positive.
    let moved: (CGFloat) -> Void
    /// The finger's whole travel, and its velocity.
    let ended: (CGFloat, CGFloat) -> Void

    func body(content: Content) -> some View {
        #if os(iOS)
        if #available(iOS 18, *) {
            content.gesture(ScrollFieldPan(isEnabled: isEnabled, began: began, moved: moved, ended: ended))
        } else {
            content.modifier(PlainDrag(isEnabled: isEnabled, began: began, moved: moved, ended: ended))
        }
        #else
        content.modifier(PlainDrag(isEnabled: isEnabled, began: began, moved: moved, ended: ended))
        #endif
    }
}

/// How long a finger is still before it no longer counts as moving. It lifts without a word about its
/// speed, and the last one heard of may be from well before. The time in Compose's `VelocityTracker`.
private let stillness: TimeInterval = 0.04

private struct PlainDrag: ViewModifier {
    let isEnabled: Bool
    let began: () -> Void
    let moved: (CGFloat) -> Void
    let ended: (CGFloat, CGFloat) -> Void

    /// Goes back to false when the drag ends, and also when a scroll view takes it away, which
    /// `onEnded` says nothing about.
    @GestureState private var isHeld = false
    @State private var last: DragGesture.Value?
    @State private var slop = ExpressiveTouchSlop()

    func body(content: Content) -> some View {
        content
            .highPriorityGesture(
                DragGesture(minimumDistance: ExpressiveTouchSlop.length)
                    .updating($isHeld) { _, isHeld, _ in isHeld = true }
                    .onChanged { value in
                        if last == nil {
                            slop = ExpressiveTouchSlop(crossedAt: value.translation.height)
                            began()
                        }
                        last = value
                        moved(slop.distance(after: value.translation.height))
                    }
                    .onEnded { value in
                        // Not the velocity in `value`. It counts the lift as a step that went nowhere,
                        // which makes a third less of it, and it takes no notice of a rest.
                        let isMoving = last.map { value.time.timeIntervalSince($0.time) < stillness } ?? false
                        ended(value.translation.height, isMoving ? last?.velocity.height ?? 0 : 0)
                        last = nil
                    },
                including: isEnabled ? .all : .subviews
            )
            .onChange(of: isHeld) { isHeld in
                guard !isHeld, let last else { return }
                ended(last.translation.height, 0)
                self.last = nil
            }
    }
}

#if os(iOS)
@available(iOS 18, *)
private struct ScrollFieldPan: UIGestureRecognizerRepresentable {
    let isEnabled: Bool
    let began: () -> Void
    let moved: (CGFloat) -> Void
    let ended: (CGFloat, CGFloat) -> Void

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        /// The finger that has the wheel.
        private weak var finger: UITouch?
        /// Where it landed. The recogniser's own count starts some way after that.
        private var landed: CGPoint?
        /// When it last moved.
        private var moved: TimeInterval = 0
        private var slop = ExpressiveTouchSlop()

        func begin(_ pan: UIPanGestureRecognizer) {
            // A trackpad has no finger to land.
            if pan.numberOfTouches == 0 { landed = nil }
            slop = landed == nil ? ExpressiveTouchSlop() : ExpressiveTouchSlop(crossedAt: travel(of: pan))
        }

        /// How far the finger has gone since it landed.
        func travel(of pan: UIPanGestureRecognizer) -> CGFloat {
            guard let landed else { return pan.translation(in: pan.view).y }
            return pan.location(in: pan.view).y - landed.y
        }

        /// How far the wheel has gone.
        func distance(of pan: UIPanGestureRecognizer) -> CGFloat {
            moved = now
            return slop.distance(after: travel(of: pan))
        }

        /// The velocity to let go with. The recogniser's own is still that of the last movement when the
        /// finger has rested since.
        func velocity(of pan: UIPanGestureRecognizer) -> CGFloat {
            pan.state == .ended && now - moved < stillness ? pan.velocity(in: pan.view).y : 0
        }

        /// The time on the finger's last event, or for a trackpad, which has none, the time it is.
        private var now: TimeInterval { landed == nil ? ProcessInfo.processInfo.systemUptime : finger?.timestamp ?? 0 }

        /// Asked about every finger. The recogniser would go by the middle of two, which jumps when the
        /// second one lands, so there is only ever one.
        func gestureRecognizer(_ recogniser: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            if let finger, finger !== touch, finger.phase != .ended, finger.phase != .cancelled { return false }
            finger = touch
            landed = touch.location(in: recogniser.view)
            return true
        }

        func gestureRecognizerShouldBegin(_ recogniser: UIGestureRecognizer) -> Bool {
            guard let pan = recogniser as? UIPanGestureRecognizer else { return true }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.y) >= abs(velocity.x)
        }

        func gestureRecognizer(
            _ recogniser: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
        ) -> Bool {
            (other.view as? UIScrollView)?.panGestureRecognizer === other
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        // A trackpad or a mouse wheel moves it as well.
        pan.allowedScrollTypesMask = .all
        pan.isEnabled = isEnabled
        return pan
    }

    func updateUIGestureRecognizer(_ pan: UIPanGestureRecognizer, context: Context) {
        pan.isEnabled = isEnabled
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        let coordinator = context.coordinator
        switch pan.state {
        case .began:
            coordinator.begin(pan)
            began()
            moved(coordinator.distance(of: pan))
        case .changed:
            moved(coordinator.distance(of: pan))
        case .ended, .cancelled, .failed:
            ended(coordinator.travel(of: pan), coordinator.velocity(of: pan))
        default:
            break
        }
    }
}
#endif

/// The keyboard's focus and what it does: the up and down keys, and the state layer over the field.
///
/// It lies over the field rather than being the field. Everything inside a focused view counts as
/// focused, and every value would light up with it.
struct ScrollFieldFocus<S: Shape>: View {
    let color: Color
    let shape: S
    let isEnabled: Bool
    let step: (Int) -> Void

    var body: some View {
        layer
            // A pointer over the field is not over this: only the values light up under one.
            .allowsHitTesting(false)
    }

    @ViewBuilder private var layer: some View {
        let layer = Color.clear.expressiveStateLayer(color, in: shape, isPressed: false, isEnabled: isEnabled)
        if #available(iOS 17, macOS 14, *) {
            layer
                .focusable(isEnabled)
                .focusEffectDisabled()
                .onKeyPress(keys: [.upArrow, .downArrow], phases: [.down, .repeat]) { press in
                    step(press.key == .downArrow ? 1 : -1)
                    return .handled
                }
        } else {
            #if os(macOS)
            layer
                .focusable(isEnabled)
                .onMoveCommand { direction in
                    if direction == .down { step(1) }
                    if direction == .up { step(-1) }
                }
            #else
            layer
            #endif
        }
    }
}

/// Keeps the values out of the way of the Tab key: the field is one stop, not three.
struct OutOfFocus: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 17, macOS 14, *) {
            content.focusable(false)
        } else {
            content
        }
    }
}

/// The mouse wheel and the trackpad on a Mac, where a drag gesture hears neither.
struct ScrollFieldWheelScrolling: ViewModifier {
    let isEnabled: Bool
    let began: () -> Void
    let moved: (CGFloat) -> Void
    let ended: (CGFloat, CGFloat) -> Void
    let step: (Int) -> Void

    func body(content: Content) -> some View {
        #if os(macOS)
        content.background {
            ExpressiveOnScreen {
                ScrollEventListener(isEnabled: isEnabled, began: began, moved: moved, ended: ended, step: step)
            }
        }
        #else
        content
        #endif
    }
}

#if os(macOS)
private struct ScrollEventListener: NSViewRepresentable {
    let isEnabled: Bool
    let began: () -> Void
    let moved: (CGFloat) -> Void
    let ended: (CGFloat, CGFloat) -> Void
    let step: (Int) -> Void

    /// The event goes to whatever SwiftUI has under the pointer, which passes over a view behind it,
    /// so this one listens to the window's.
    final class Listener: NSView {
        var settings: ScrollEventListener?
        private var monitor: Any?
        private var travel: CGFloat?
        private var velocity: CGFloat = 0
        private var time: TimeInterval = 0

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = window == nil ? nil : NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
                self?.handle(event) == true ? nil : event
            }
        }

        private func handle(_ event: NSEvent) -> Bool {
            guard let settings, let window, event.window === window else { return false }
            guard settings.isEnabled else {
                if let travel { settings.ended(travel, 0) }
                travel = nil
                return false
            }
            guard travel != nil || bounds.contains(convert(event.locationInWindow, from: nil)) else { return false }
            guard event.hasPreciseScrollingDeltas else {
                // A wheel with notches: one value for each.
                if event.scrollingDeltaY != 0 { settings.step(event.scrollingDeltaY > 0 ? -1 : 1) }
                return true
            }
            switch event.phase {
            case .began:
                (travel, velocity, time) = (0, 0, event.timestamp)
                settings.began()
            case .changed:
                guard let sofar = travel else { return true }
                let elapsed = event.timestamp - time
                if elapsed > 0 { velocity = event.scrollingDeltaY / elapsed }
                (travel, time) = (sofar + event.scrollingDeltaY, event.timestamp)
                settings.moved(sofar + event.scrollingDeltaY)
            case .ended, .cancelled:
                let isMoving = event.phase == .ended && event.timestamp - time < stillness
                if let travel { settings.ended(travel, isMoving ? velocity : 0) }
                travel = nil
            default:
                // The momentum that follows a flick. The wheel is already on its way.
                break
            }
            return true
        }

        deinit {
            if let monitor { NSEvent.removeMonitor(monitor) }
        }
    }

    func makeNSView(context: Context) -> Listener { Listener() }
    func updateNSView(_ view: Listener, context: Context) { view.settings = self }
}
#endif
