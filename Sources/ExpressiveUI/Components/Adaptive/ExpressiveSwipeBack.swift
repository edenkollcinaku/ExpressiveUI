import SwiftUI

extension View {
    /// Calls `action` for a swipe in from the leading edge of the window: what the system does in a
    /// `NavigationStack`, for something that goes back by itself.
    func expressiveSwipeBack(isActive: Bool, perform action: @escaping () -> Void) -> some View {
        #if canImport(UIKit)
        background(
            ExpressiveOnScreen { ExpressiveSwipeBackProbe(isActive: isActive, action: action) }
                .ignoresSafeArea()
                .accessibilityHidden(true)
        )
        #else
        self
        #endif
    }
}

#if canImport(UIKit)
import UIKit

private struct ExpressiveSwipeBackProbe: UIViewRepresentable {
    @Environment(\.layoutDirection) private var layoutDirection
    let isActive: Bool
    let action: () -> Void

    func makeUIView(context: Context) -> ExpressiveSwipeBackView { ExpressiveSwipeBackView() }

    func updateUIView(_ view: ExpressiveSwipeBackView, context: Context) {
        view.isActive = isActive
        view.action = action
        view.edge = layoutDirection == .leftToRight ? .left : .right
    }
}

/// The recogniser is the system's own for the edges of the screen, and it is on the hosting view, so
/// that it hears of a touch wherever on the edge that lands.
private final class ExpressiveSwipeBackView: UIView, UIGestureRecognizerDelegate {
    var isActive = false {
        didSet { if isActive != oldValue { restStacks() } }
    }
    var action: () -> Void = {}
    var edge = UIRectEdge.left {
        didSet { swipe.edges = edge }
    }

    private let swipe = UIScreenEdgePanGestureRecognizer()
    /// What has been switched off and is to be switched on again.
    private var resting: [UIGestureRecognizer] = []
    /// How far in the finger has to have come when it is lifted.
    private static let distance: CGFloat = 48

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        swipe.edges = edge
        swipe.delegate = self
        swipe.addTarget(self, action: #selector(swiped))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        swipe.view?.removeGestureRecognizer(swipe)
        restStacks()
        guard window != nil else { return }
        var host = superview
        while let view = host, !(view.next is UIViewController), let next = view.superview { host = next }
        host?.addGestureRecognizer(swipe)
    }

    /// From iOS 26 on, a stack goes back for a swipe anywhere on the page, which would take the page away
    /// with the detail still open. So the stack that the scaffold is on does without that one while the
    /// scaffold has something to go back to. What the edge does is settled below.
    private func restStacks() {
        for recognizer in resting { recognizer.isEnabled = true }
        resting = []
        #if compiler(>=6.2)
        guard #available(iOS 26, *), isActive, window != nil else { return }
        for case let stack as UINavigationController in sequence(first: self as UIResponder, next: \.next) {
            guard let recognizer = stack.interactiveContentPopGestureRecognizer, recognizer.isEnabled else { continue }
            recognizer.isEnabled = false
            resting.append(recognizer)
        }
        #endif
    }

    @objc private func swiped() {
        guard swipe.state == .ended else { return }
        let inwards: CGFloat = edge == .left ? 1 : -1
        // One that is on its way back out has thought better of it.
        guard swipe.translation(in: self).x * inwards >= Self.distance, swipe.velocity(in: self).x * inwards >= 0 else { return }
        action()
    }

    // MARK: UIGestureRecognizerDelegate

    /// A navigation stack in one of the panes that has something to go back to goes first.
    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        let place = touch.location(in: self)
        guard isActive, place.y >= 0, place.y <= bounds.height else { return false }
        var responder: UIResponder? = touch.view
        while let next = responder, next !== swipe.view {
            if let stack = next as? UINavigationController, stack.viewControllers.count > 1 { return false }
            responder = next.next
        }
        return true
    }

    /// A list under the finger waits to hear that this is no swipe, and so does a stack that the whole
    /// scaffold is on: it is the detail that is to go, and not the page.
    func gestureRecognizer(
        _ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
    ) -> Bool {
        other is UIPanGestureRecognizer
    }
}
#endif
