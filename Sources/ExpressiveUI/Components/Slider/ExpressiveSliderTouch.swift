import SwiftUI

// What counts as a tap or a drag, and which handle it takes, is `sliderTapModifier` and
// `rangeSliderPressDragModifier` from androidx.compose.material3's Slider.kt.

/// What a finger, or a mouse, has done to a slider.
///
/// A press, then either a tap or a drag, then the end of it. Landing on a slider changes nothing but
/// the handle's width: the value waits until the finger lifts, or until it has moved far enough along
/// the slider to be dragging it. That is what lets a page scroll under a finger that happened to land
/// on one.
enum ExpressiveSliderTouchEvent: Equatable {
    case pressed(CGPoint)
    /// The slop has been passed and the touch is the slider's. It can come after `ended`: a finger that
    /// slides off the slider lets go of the handle, and takes it up again if it goes on along it.
    case dragBegan(from: CGPoint, to: CGPoint, slop: CGFloat)
    case dragged(to: CGPoint)
    /// Lifted without dragging. The point is where it landed rather than where it left.
    case tapped(CGPoint)
    /// The handle has been let go: the finger lifted or slid off, a scroll took it, or the slider was
    /// disabled under it.
    case ended
}

/// When a touch turns into a drag.
struct ExpressiveSliderSlop: Equatable {
    /// `ViewConfiguration.touchSlop` on Android.
    static let finger: CGFloat = 8
    /// The same for a mouse, which does not wobble: `mouseToTouchSlopRatio` of it.
    static let mouse: CGFloat = 8 * 0.125 / 18

    enum Verdict: Equatable {
        case undecided
        /// Off the slider and not along it. Lifting now is not a tap, but it can still turn into a drag.
        case slidOff
        case drags
        /// Moved across the slider first. The slider lets go and does not pick the touch up again.
        case givesUp
    }

    var axis: Axis
    /// A range slider measures how far the finger has gone in any direction and then asks which way
    /// it went. The others only measure along themselves, and leave giving up to whatever scrolls
    /// around them; what ends a tap there is leaving the slider, in `waitForUpOrCancellation`.
    /// `rangeSliderPressDragModifier`, and `sliderTapModifier` with `Modifier.draggable`.
    var isRange: Bool

    func verdict(from start: CGPoint, to current: CGPoint, in size: CGSize, slop: CGFloat) -> Verdict {
        let moved = CGSize(width: current.x - start.x, height: current.y - start.y)
        let along = abs(axis == .horizontal ? moved.width : moved.height)
        let across = abs(axis == .horizontal ? moved.height : moved.width)
        guard isRange else {
            if along >= slop { return .drags }
            return CGRect(origin: .zero, size: size).contains(current) ? .undecided : .slidOff
        }
        guard along * along + across * across >= slop * slop else { return .undecided }
        return along > across ? .drags : .givesUp
    }
}

/// The touch a slider is following, and which handle it moves.
struct ExpressiveSliderTouch: Equatable {
    var handle: ExpressiveSliderHandle
    var isDragging = false
    /// How far the handle trails the finger. `Modifier.draggable` spends the slop before it starts
    /// counting, so a one-handled slider follows from 8pt behind; a range slider does not.
    var lag: CGFloat = 0

    /// The handle nearest a press, by distance along the slider. When they are as near as each other,
    /// usually because one is on top of the other, the side the press is on decides.
    static func handle(at distance: CGFloat, lowerX: CGFloat, upperX: CGFloat) -> ExpressiveSliderHandle {
        let toLower = abs(lowerX - distance)
        let toUpper = abs(upperX - distance)
        if toLower == toUpper { return lowerX > distance ? .lower : .upper }
        return toLower < toUpper ? .lower : .upper
    }

    /// The handle a drag takes. With both of them under the finger where it landed says nothing, so
    /// the way it moved does: back takes the lower handle and on takes the upper, which is what opens
    /// a range that has been closed up.
    static func handle(
        _ pressed: ExpressiveSliderHandle,
        draggedFrom start: CGFloat,
        to end: CGFloat,
        lowerX: CGFloat,
        upperX: CGFloat,
        slop: CGFloat
    ) -> ExpressiveSliderHandle {
        guard abs(lowerX - start) < slop, abs(upperX - start) < slop else { return pressed }
        return end < start ? .lower : .upper
    }
}

// MARK: - Following it

#if canImport(UIKit)
import UIKit

/// Lies over a slider and reports what touches it.
///
/// UIKit rather than a `DragGesture` because of the scroll view the slider is usually in. A
/// `DragGesture` that sees the finger land either stops the page from scrolling or never hears that
/// it has. A recogniser takes part properly: it can watch the finger land without claiming it, takes
/// it only once it moves along the slider, and is told when the page takes it instead.
struct ExpressiveSliderTouchSurface: UIViewRepresentable {
    let slop: ExpressiveSliderSlop
    let isEnabled: Bool
    let onTouch: (ExpressiveSliderTouchEvent) -> Void
    /// Where a pointer is, or nil once it has gone.
    let onHover: (CGPoint?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        let touch = Recognizer(target: context.coordinator, action: #selector(Coordinator.touch))
        let hover = UIHoverGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.hover))
        context.coordinator.recognizer = touch
        view.addGestureRecognizer(touch)
        view.addGestureRecognizer(hover)
        updateUIView(view, context: context)
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.surface = self
        context.coordinator.recognizer?.slop = slop
        context.coordinator.recognizer?.onPress = onTouch
        view.gestureRecognizers?.forEach { $0.isEnabled = isEnabled }
    }

    @MainActor
    final class Coordinator: NSObject {
        var surface: ExpressiveSliderTouchSurface?
        fileprivate var recognizer: Recognizer?

        @objc fileprivate func touch(_ recognizer: Recognizer) {
            guard let surface else { return }
            switch recognizer.state {
            case .began:
                surface.onTouch(.dragBegan(from: recognizer.start, to: recognizer.current, slop: recognizer.distance))
            case .changed:
                surface.onTouch(.dragged(to: recognizer.current))
            case .ended where !recognizer.isDragging:
                surface.onTouch(.tapped(recognizer.start))
            default:
                break
            }
        }

        @objc fileprivate func hover(_ recognizer: UIHoverGestureRecognizer) {
            switch recognizer.state {
            case .began, .changed: surface?.onHover(recognizer.location(in: recognizer.view))
            default: surface?.onHover(nil)
            }
        }
    }

    fileprivate final class Recognizer: UIGestureRecognizer {
        var slop = ExpressiveSliderSlop(axis: .horizontal, isRange: false)
        /// The press and the end of it are reported from here rather than through the action, which
        /// UIKit only calls for a gesture that has been recognised.
        var onPress: (ExpressiveSliderTouchEvent) -> Void = { _ in }

        private var touch: UITouch?
        private(set) var start = CGPoint.zero
        private(set) var current = CGPoint.zero
        private(set) var isDragging = false
        private var hasSlidOff = false

        var distance: CGFloat {
            touch?.type == .indirectPointer ? ExpressiveSliderSlop.mouse : ExpressiveSliderSlop.finger
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            for touch in touches {
                // One finger at a time. A second one is left for whatever else wants it.
                guard self.touch == nil else { ignore(touch, for: event); continue }
                self.touch = touch
                start = touch.location(in: view)
                current = start
                onPress(.pressed(start))
            }
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
            guard let touch, touches.contains(touch) else { return }
            current = touch.location(in: view)
            guard state == .possible else {
                state = .changed
                return
            }
            switch slop.verdict(from: start, to: current, in: view?.bounds.size ?? .zero, slop: distance) {
            case .drags:
                isDragging = true
                state = .began
            case .givesUp:
                state = .failed
            case .slidOff where !hasSlidOff:
                hasSlidOff = true
                onPress(.ended)
            case .slidOff, .undecided:
                break
            }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
            guard let touch, touches.contains(touch) else { return }
            state = hasSlidOff && !isDragging ? .failed : .ended
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
            guard let touch, touches.contains(touch) else { return }
            state = state == .possible ? .failed : .cancelled
        }

        /// Called however the gesture finished, including when a scroll view took the touch.
        override func reset() {
            super.reset()
            isDragging = false
            hasSlidOff = false
            guard touch != nil else { return }
            touch = nil
            onPress(.ended)
        }
    }
}
#else
import AppKit

/// Lies over a slider and reports what the mouse does to it. A mouse scrolls with its wheel, so
/// there is no page to compete with and a `DragGesture` is enough.
struct ExpressiveSliderTouchSurface: View {
    let slop: ExpressiveSliderSlop
    let isEnabled: Bool
    let onTouch: (ExpressiveSliderTouchEvent) -> Void
    let onHover: (CGPoint?) -> Void

    private enum Phase { case idle, pressed, slidOff, dragging, givenUp }

    @State private var phase = Phase.idle
    /// Goes false by itself when a drag is cancelled, which `onEnded` does not hear about.
    @GestureState private var isDown = false

    var body: some View {
        GeometryReader { proxy in
            Color.clear
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .updating($isDown) { _, isDown, _ in isDown = true }
                        .onChanged { changed($0, in: proxy.size) }
                        .onEnded { drag in
                            if phase == .pressed { onTouch(.tapped(drag.startLocation)) }
                            end()
                        },
                    including: isEnabled ? .all : .none
                )
                .onChange(of: isDown) { isDown in
                    if !isDown { end() }
                }
                .onContinuousHover { hover in
                    if case let .active(point) = hover, isEnabled { onHover(point) } else { onHover(nil) }
                }
        }
    }

    private func changed(_ drag: DragGesture.Value, in size: CGSize) {
        if phase == .idle {
            phase = .pressed
            onTouch(.pressed(drag.startLocation))
        }
        switch phase {
        case .pressed, .slidOff:
            switch slop.verdict(from: drag.startLocation, to: drag.location, in: size, slop: ExpressiveSliderSlop.mouse) {
            case .drags:
                phase = .dragging
                onTouch(.dragBegan(from: drag.startLocation, to: drag.location, slop: ExpressiveSliderSlop.mouse))
            case .givesUp:
                phase = .givenUp
                onTouch(.ended)
            case .slidOff where phase == .pressed:
                phase = .slidOff
                onTouch(.ended)
            case .slidOff, .undecided:
                break
            }
        case .dragging:
            onTouch(.dragged(to: drag.location))
        case .idle, .givenUp:
            break
        }
    }

    private func end() {
        guard phase != .idle else { return }
        phase = .idle
        onTouch(.ended)
    }
}
#endif
