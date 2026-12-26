import SwiftUI

// What counts as a tap or a drag is `detectTapGestures` and `detectDragGestures`, as `ClockDialNode` in
// androidx.compose.material3's TimePicker.kt uses them.

/// What a finger, or a mouse, has done to the dial. It says nothing until it has either lifted or moved:
/// a press shows nothing on Android either.
enum TimePickerDialTouchEvent: Equatable {
    /// Lifted without having moved, and where.
    case tapped(CGPoint)
    /// Moving, and where the hand is to point. That is a little behind the finger, which had to move some
    /// way before it counted.
    case dragged(CGPoint)
    case ended
    /// Something else took the finger away.
    case cancelled
}

/// A drag from the moment it is one. The dial has no axis, so any way will do.
struct TimePickerDialDrag: Equatable {
    /// `ViewConfiguration.touchSlop`.
    static let finger: CGFloat = 8
    /// The same for a mouse, which does not wobble: `mouseToTouchSlopRatio` of it.
    static let mouse: CGFloat = 8 * 0.125 / 18

    /// How far the hand is behind the finger.
    private let lag: CGSize

    /// Nil until the finger has gone far enough.
    init?(from start: CGPoint, to current: CGPoint, slop: CGFloat) {
        let moved = CGSize(width: current.x - start.x, height: current.y - start.y)
        let distance = hypot(moved.width, moved.height)
        guard distance > 0, distance >= slop else { return nil }
        lag = CGSize(width: moved.width / distance * slop, height: moved.height / distance * slop)
    }

    func point(for finger: CGPoint) -> CGPoint {
        CGPoint(x: finger.x - lag.width, y: finger.y - lag.height)
    }
}

/// Lies over the dial and reports what touches it.
struct TimePickerDialTouch: View {
    let isEnabled: Bool
    let onTouch: (TimePickerDialTouchEvent) -> Void

    var body: some View {
        #if canImport(UIKit)
        ExpressiveOnScreen { TimePickerDialTouchSurface(isEnabled: isEnabled, onTouch: onTouch) }
        #else
        TimePickerDialMouseSurface(isEnabled: isEnabled, onTouch: onTouch)
        #endif
    }
}

#if canImport(UIKit)
import UIKit

/// UIKit rather than a `DragGesture` because of the scroll view the dial may be in. There the dial has to
/// win once the finger has moved, whichever way, and a scroll view would take half of the drags.
private struct TimePickerDialTouchSurface: UIViewRepresentable {
    let isEnabled: Bool
    let onTouch: (TimePickerDialTouchEvent) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        let recognizer = Recognizer(target: context.coordinator, action: #selector(Coordinator.touch))
        recognizer.delegate = context.coordinator
        view.addGestureRecognizer(recognizer)
        updateUIView(view, context: context)
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.onTouch = onTouch
        view.gestureRecognizers?.forEach { $0.isEnabled = isEnabled }
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var onTouch: (TimePickerDialTouchEvent) -> Void = { _ in }

        @objc fileprivate func touch(_ recognizer: Recognizer) {
            switch recognizer.state {
            case .began, .changed:
                onTouch(.dragged(recognizer.point))
            case .ended:
                onTouch(recognizer.isDragging ? .ended : .tapped(recognizer.point))
            case .cancelled where recognizer.isDragging:
                onTouch(.cancelled)
            default:
                break
            }
        }

        /// The page waits to see whether the finger is the dial's. It hears in the same event that the
        /// finger has moved, so nothing is lost by it.
        func gestureRecognizer(
            _ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
        ) -> Bool {
            (other.view as? UIScrollView)?.panGestureRecognizer === other
        }
    }

    fileprivate final class Recognizer: UIGestureRecognizer {
        private var touch: UITouch?
        private var start = CGPoint.zero
        private var drag: TimePickerDialDrag?
        private(set) var point = CGPoint.zero

        var isDragging: Bool { drag != nil }

        private var slop: CGFloat {
            touch?.type == .indirectPointer ? TimePickerDialDrag.mouse : TimePickerDialDrag.finger
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            for touch in touches {
                // One finger at a time.
                guard self.touch == nil else { ignore(touch, for: event); continue }
                self.touch = touch
                start = touch.location(in: view)
                point = start
            }
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
            guard let touch, touches.contains(touch) else { return }
            let current = touch.location(in: view)
            if let drag {
                point = drag.point(for: current)
                state = .changed
            } else if let drag = TimePickerDialDrag(from: start, to: current, slop: slop) {
                self.drag = drag
                point = drag.point(for: current)
                state = .began
            } else {
                point = current
            }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
            guard let touch, touches.contains(touch) else { return }
            state = .ended
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
            guard let touch, touches.contains(touch) else { return }
            state = state == .possible ? .failed : .cancelled
        }

        override func reset() {
            super.reset()
            touch = nil
            drag = nil
        }
    }
}
#else
/// A mouse scrolls with its wheel, so there is no page to compete with and a `DragGesture` is enough.
private struct TimePickerDialMouseSurface: View {
    let isEnabled: Bool
    let onTouch: (TimePickerDialTouchEvent) -> Void

    @State private var drag: TimePickerDialDrag?
    /// Goes false by itself when a drag is cancelled, which `onEnded` does not hear about.
    @GestureState private var isDown = false

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($isDown) { _, isDown, _ in isDown = true }
                    .onChanged { value in
                        drag = drag ?? TimePickerDialDrag(
                            from: value.startLocation, to: value.location, slop: TimePickerDialDrag.mouse
                        )
                        if let drag { onTouch(.dragged(drag.point(for: value.location))) }
                    }
                    .onEnded { value in
                        onTouch(drag == nil ? .tapped(value.location) : .ended)
                        drag = nil
                    },
                including: isEnabled ? .all : .none
            )
            .onChange(of: isDown) { isDown in
                guard !isDown, drag != nil else { return }
                drag = nil
                onTouch(.cancelled)
            }
    }
}
#endif
