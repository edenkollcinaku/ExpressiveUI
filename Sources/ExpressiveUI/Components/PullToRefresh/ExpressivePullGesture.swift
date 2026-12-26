#if canImport(UIKit)
import SwiftUI
import UIKit

/// Finds the scroll view under the finger, and turns drags beyond its top into a pull.
///
/// SwiftUI has no word for a drag that a scroll view has no more use for, and Compose's nested
/// scrolling is just that. The scroll view's own pan is listened to instead: whatever it cannot
/// use at the top goes into the pull, and until the pull is all taken back the scroll view gets
/// nothing.
struct PullGesture: UIViewRepresentable {
    let pull: ExpressivePull

    func makeUIView(context: Context) -> PullGestureView { PullGestureView(pull: pull) }

    func updateUIView(_ view: PullGestureView, context: Context) {}
}

final class PullGestureView: UIView {
    private let pull: ExpressivePull
    private weak var scrollView: UIScrollView?
    private var offsetObservation: NSKeyValueObservation?

    /// Whether the content is being kept at the top, instead of bouncing.
    private var isHolding = false
    /// Whether the last movement would have taken the content beyond the top. Being at the top is not
    /// enough, as it is there all the while that a large title is opening.
    private var isPastTop = false
    /// Where it is being kept while there is a pull.
    private var heldOffset: CGFloat = 0
    /// Set while the content is being moved from here, as that is heard of again by `hold`.
    private var isMoving = false
    private var lastTranslation: CGFloat = 0
    private var lastOffset: CGFloat = 0

    init(pull: ExpressivePull) {
        self.pull = pull
        super.init(frame: .zero)
        accessibilityElementsHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        guard newWindow == nil else { return }
        detach()
        pull.cancel()
    }

    /// This lies over the content, so every finger is offered to it first. It takes none of them, but
    /// it is the moment to look for the scroll view: whichever is under the finger, however late it
    /// came and whatever is beside it.
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        // A second finger does not take the pull from the first.
        if bounds.contains(point), scrollView?.isDragging != true { attach(to: findScrollView(at: point)) }
        return nil
    }

    private func attach(to found: UIScrollView?) {
        // Something short enough to fit can be pulled too.
        if pull.canPull { found?.alwaysBounceVertical = true }
        guard found !== scrollView else { return }
        detach()
        scrollView = found
        offsetObservation = found?.observe(\.contentOffset) { [weak self] scrollView, _ in
            MainActor.assumeIsolated { self?.hold(scrollView) }
        }
        found?.panGestureRecognizer.addTarget(self, action: #selector(panned))
    }

    private func detach() {
        scrollView?.panGestureRecognizer.removeTarget(self, action: nil)
        offsetObservation = nil
        scrollView = nil
        isHolding = false
    }

    /// The nearest scroll view that is under `point`, looking further out until there is one.
    private func findScrollView(at point: CGPoint) -> UIScrollView? {
        var last: UIView = self
        while let parent = last.superview {
            for sibling in parent.subviews.reversed() where sibling !== last {
                if let found = search(sibling, at: point) { return found }
            }
            last = parent
        }
        return nil
    }

    private func search(_ view: UIView, at point: CGPoint) -> UIScrollView? {
        guard !view.isHidden, view.alpha > 0.01 else { return nil }
        if let scrollView = view as? UIScrollView, !(view is UITextView), !scrollsSideways(scrollView),
           scrollView.bounds.contains(convert(point, to: scrollView)) { return scrollView }
        for subview in view.subviews.reversed() {
            if let found = search(subview, at: point) { return found }
        }
        return nil
    }

    /// A row of cards has no top to pull at. What it is in may.
    private func scrollsSideways(_ scrollView: UIScrollView) -> Bool {
        scrollView.contentSize.width > scrollView.bounds.width
            && scrollView.contentSize.height <= scrollView.bounds.height
    }

    /// Where the content rests at its top. Under a large title this moves as the title opens and
    /// closes, and it does so from inside `contentOffset`'s setter.
    private func top(of scrollView: UIScrollView) -> CGFloat { -scrollView.adjustedContentInset.top }

    private func move(_ scrollView: UIScrollView, to offset: CGFloat) {
        guard !isMoving, scrollView.contentOffset.y != offset else { return }
        isMoving = true
        scrollView.contentOffset.y = offset
        isMoving = false
    }

    /// The content does not follow the finger beyond the top while the finger is pulling.
    private func hold(_ scrollView: UIScrollView) {
        guard isHolding, !isMoving else { return }
        if pull.distance > 0 {
            move(scrollView, to: heldOffset)
        } else if scrollView.contentOffset.y < top(of: scrollView) {
            isPastTop = true
            move(scrollView, to: top(of: scrollView))
        }
    }

    @objc private func panned(_ pan: UIPanGestureRecognizer) {
        guard let scrollView else { return }
        let translation = pan.translation(in: scrollView).y
        switch pan.state {
        case .began:
            isHolding = pull.canPull
            isPastTop = scrollView.contentOffset.y < top(of: scrollView)
            lastTranslation = 0
            lastOffset = scrollView.contentOffset.y
            fallthrough
        case .changed:
            let movement = translation - lastTranslation
            if isHolding, pull.distance > 0 {
                // Up takes it back. The content was held through this movement, so what the pull had
                // no use for is passed on by hand.
                let used = pull.drag(by: movement)
                if pull.distance == 0 { move(scrollView, to: heldOffset - (movement - used)) }
            } else if isHolding, isPastTop, movement > 0 {
                // Scrolling back to the top came first, and the pull has what was left of it.
                heldOffset = top(of: scrollView)
                move(scrollView, to: heldOffset)
                pull.drag(by: max(0, movement - max(0, lastOffset - heldOffset)))
            } else if movement > 0, scrollView.contentOffset.y == lastOffset {
                // Too little to have moved anything yet, so it is counted with the next.
                return
            }
            isPastTop = false
            lastTranslation = translation
            lastOffset = scrollView.contentOffset.y
        case .ended, .cancelled, .failed:
            if isHolding { pull.release() }
            // A fling that is still on its way to the top may bounce there.
            isHolding = isHolding && scrollView.contentOffset.y <= top(of: scrollView)
        default:
            break
        }
    }
}
#endif
