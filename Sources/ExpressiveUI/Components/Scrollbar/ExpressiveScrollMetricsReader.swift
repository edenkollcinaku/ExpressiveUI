import SwiftUI

/// Reports how far the scroll view inside this modifier has scrolled.
///
/// From iOS 18 SwiftUI says so itself. Before that, only a view inside the scrolled content could
/// tell, by way of a coordinate space, and the caller would have to put it there. The platform's
/// scroll view behind SwiftUI's knows as well, so an invisible view looks for that one and watches
/// it, and the call is the same on every version.
///
/// Content that scrolls across from the right is always watched. SwiftUI's own offset is out there by
/// the insets of both sides together.
struct ExpressiveScrollMetricsReader: ViewModifier {
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.expressiveWatchesPlatformScrollView) private var watchesPlatformScrollView

    let axis: Axis
    let onChange: (ExpressiveScrollMetrics) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18, macOS 15, *), !watchesPlatformScrollView, axis == .vertical || !isRightToLeft {
            content.onScrollGeometryChange(for: ExpressiveScrollMetrics.self) { geometry in
                ExpressiveScrollMetrics(
                    axis: axis, isRightToLeft: false,
                    offset: geometry.contentOffset, content: geometry.contentSize, visible: geometry.bounds.size,
                    insets: geometry.contentInsets, visibleIncludesInsets: false
                )
            } action: { _, metrics in
                onChange(metrics)
            }
        } else {
            content.background {
                ExpressiveOnScreen {
                    PlatformScrollViewWatcher(axis: axis, isRightToLeft: isRightToLeft, onChange: onChange)
                }
            }
        }
    }

    private var isRightToLeft: Bool { layoutDirection == .rightToLeft }
}

extension ExpressiveScrollMetrics {
    /// From what a scroll view reports, which is an offset that starts at minus the inset.
    ///
    /// - Parameter isRightToLeft: Whether the content starts at the right and `offset` is counted from
    ///   the left all the same, as the platforms' own scroll views do.
    /// - Parameter visibleIncludesInsets: Whether `visible` is the whole scroll view, bars and all.
    init(
        axis: Axis, isRightToLeft: Bool, offset: CGPoint, content: CGSize, visible: CGSize, insets: EdgeInsets,
        visibleIncludesInsets: Bool = true
    ) {
        switch axis {
        case .vertical:
            self.offset = offset.y + insets.top
            contentLength = content.height
            viewportLength = visible.height - (visibleIncludesInsets ? insets.top + insets.bottom : 0)
        case .horizontal:
            contentLength = content.width
            viewportLength = visible.width - (visibleIncludesInsets ? insets.leading + insets.trailing : 0)
            let fromLeft = offset.x + (isRightToLeft ? insets.trailing : insets.leading)
            self.offset = isRightToLeft ? contentLength - viewportLength - fromLeft : fromLeft
        }
    }
}

private struct ExpressiveWatchesPlatformScrollViewKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Reads scroll views the way iOS 16 and 17 have to, on a system that need not. For trying it.
    var expressiveWatchesPlatformScrollView: Bool {
        get { self[ExpressiveWatchesPlatformScrollViewKey.self] }
        set { self[ExpressiveWatchesPlatformScrollViewKey.self] = newValue }
    }
}

#if canImport(UIKit)
private typealias PlatformView = UIView
private typealias PlatformScrollView = UIScrollView
#else
private typealias PlatformView = NSView
private typealias PlatformScrollView = NSScrollView
#endif

private struct PlatformScrollViewWatcher {
    let axis: Axis
    let isRightToLeft: Bool
    let onChange: (ExpressiveScrollMetrics) -> Void

    /// Lies behind the scroll view, at its size.
    final class Watcher: PlatformView {
        var axis = Axis.vertical
        var isRightToLeft = false
        var onChange: ((ExpressiveScrollMetrics) -> Void)?
        private weak var watched: PlatformScrollView?
        private var observations: [Any] = []

        /// The scroll view may be made after this view, or made again, so it is looked for whenever
        /// this one is laid out.
        func watch() {
            if let watched, watched.window != nil { return report() }
            guard window != nil, !bounds.isEmpty, let found = nearestScrollView() else { return }
            watched = found
            observe(found)
            report()
        }

        /// The first scroll view under the middle of this view, starting with the views closest to
        /// it. One with narrow content is narrower than this view when a bar over it is wide.
        private func nearestScrollView() -> PlatformScrollView? {
            let middle = CGPoint(x: bounds.midX, y: bounds.midY)
            var ancestor = superview
            while let container = ancestor {
                var queue: [PlatformView] = container.subviews
                while !queue.isEmpty {
                    let view = queue.removeFirst()
                    if let scrollView = view as? PlatformScrollView,
                       scrollView.convert(scrollView.bounds, to: self).contains(middle) {
                        return scrollView
                    }
                    queue += view.subviews
                }
                ancestor = container.superview
            }
            return nil
        }

        #if canImport(UIKit)
        override func didMoveToWindow() {
            super.didMoveToWindow()
            DispatchQueue.main.async { [weak self] in self?.watch() }
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            DispatchQueue.main.async { [weak self] in self?.watch() }
        }

        private func observe(_ scrollView: UIScrollView) {
            observations = [
                scrollView.observe(\.contentOffset) { [weak self] _, _ in self?.report() },
                scrollView.observe(\.contentSize) { [weak self] _, _ in self?.report() },
            ]
        }

        private func report() {
            guard let watched else { return }
            let insets = watched.adjustedContentInset
            onChange?(
                ExpressiveScrollMetrics(
                    axis: axis, isRightToLeft: isRightToLeft,
                    offset: watched.contentOffset, content: watched.contentSize, visible: watched.bounds.size,
                    insets: EdgeInsets(
                        top: insets.top, leading: isRightToLeft ? insets.right : insets.left,
                        bottom: insets.bottom, trailing: isRightToLeft ? insets.left : insets.right
                    )
                )
            )
        }
        #else
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            DispatchQueue.main.async { [weak self] in self?.watch() }
        }

        override func layout() {
            super.layout()
            DispatchQueue.main.async { [weak self] in self?.watch() }
        }

        private func observe(_ scrollView: NSScrollView) {
            scrollView.contentView.postsBoundsChangedNotifications = true
            scrollView.documentView?.postsFrameChangedNotifications = true
            observations = [
                (NSView.boundsDidChangeNotification, scrollView.contentView),
                (NSView.frameDidChangeNotification, scrollView.documentView),
            ].map { name, view in
                NotificationCenter.default.addObserver(forName: name, object: view, queue: .main) { [weak self] _ in
                    self?.report()
                }
            }
        }

        private func report() {
            guard let watched, let document = watched.documentView else { return }
            let insets = watched.contentInsets
            onChange?(
                ExpressiveScrollMetrics(
                    axis: axis, isRightToLeft: isRightToLeft,
                    offset: watched.contentView.bounds.origin, content: document.frame.size,
                    visible: watched.contentView.bounds.size,
                    insets: EdgeInsets(
                        top: insets.top, leading: isRightToLeft ? insets.right : insets.left,
                        bottom: insets.bottom, trailing: isRightToLeft ? insets.left : insets.right
                    )
                )
            )
        }

        deinit { observations.forEach(NotificationCenter.default.removeObserver) }
        #endif
    }

    private func update(_ view: Watcher) {
        view.axis = axis
        view.isRightToLeft = isRightToLeft
        view.onChange = onChange
        // A view may not change another's state while SwiftUI is updating.
        DispatchQueue.main.async { [weak view] in view?.watch() }
    }
}

#if canImport(UIKit)
extension PlatformScrollViewWatcher: UIViewRepresentable {
    func makeUIView(context: Context) -> Watcher {
        let view = Watcher()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: Watcher, context: Context) { update(view) }
}
#else
extension PlatformScrollViewWatcher: NSViewRepresentable {
    func makeNSView(context: Context) -> Watcher { Watcher() }
    func updateNSView(_ view: Watcher, context: Context) { update(view) }
}
#endif
