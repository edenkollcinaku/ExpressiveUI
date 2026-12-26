import SwiftUI

/// Brings the selected tab to the middle of a scrolling row. Compose's `ScrollableTabData`.
///
/// `ScrollViewReader` can do this, but the platform then animates the scroll by itself and starts a
/// few frames ahead of the indicator. The two move in opposite directions, so the indicator is seen
/// to dip back before it sets off. Here one spring of SwiftUI's drives both, frame by frame.
struct ExpressiveTabScroller: View {
    /// Which tab is selected, and where its middle is from the leading edge.
    struct Stop: Equatable {
        let index: Int
        let centre: CGFloat
    }

    let stop: Stop

    @State private var trip = Trip(number: 0, from: 0, to: 0)
    @State private var row = ScrolledRow()

    var body: some View {
        // A new view for every trip. Changed in place, the spring would carry the last trip's speed
        // into the next one, and Compose's `animateScrollTo` sets off from a standstill.
        TripDriver(trip: trip, row: row)
            .id(trip.number)
            // Compose scrolls the first time the row is laid out too, so a row that opens on its
            // seventh tab is seen to travel there.
            .task {
                row.stop = row.stop ?? stop
                // The platform's scroll view gets its size a moment after this view appears.
                for _ in 0..<60 where !row.isLaidOut { try? await Task.sleep(nanoseconds: 8_000_000) }
                scroll()
            }
            .onChange(of: stop) { new in
                let isAnotherTab = new.index != row.stop?.index
                row.stop = new
                // A tab that moves because the text grew is left alone.
                if isAnotherTab { scroll() }
            }
    }

    private func scroll() {
        guard let stop = row.stop, row.isLaidOut, let start = row.offset, let visible = row.visibleLength else { return }
        row.isLetGo = false
        let target = Self.target(centre: stop.centre, visible: visible, content: row.contentLength)
        trip = Trip(number: trip.number + 1, from: start, to: target)
    }

    /// `calculateTabOffset`: the tab in the middle, or as near to it as the row can scroll.
    static func target(centre: CGFloat, visible: CGFloat, content: CGFloat) -> CGFloat {
        min(max(centre - visible / 2, 0), max(content - visible, 0))
    }

    private struct Trip {
        let number: Int
        let from: CGFloat
        let to: CGFloat
    }

    private struct TripDriver: View {
        @Environment(\.expressiveMotion) private var motion
        @Environment(\.layoutDirection) private var layoutDirection

        let trip: Trip
        let row: ScrolledRow

        @State private var offset: CGFloat

        init(trip: Trip, row: ScrolledRow) {
            self.trip = trip
            self.row = row
            _offset = State(initialValue: trip.from)
        }

        var body: some View {
            Step(offset: offset, isRightToLeft: layoutDirection == .rightToLeft, row: row)
                .onAppear { withAnimation(motion.defaultSpatial) { offset = trip.to } }
        }
    }

    /// Tells the scroll view every step of the spring.
    private struct Step: View, Animatable {
        var offset: CGFloat
        let isRightToLeft: Bool
        let row: ScrolledRow

        var animatableData: CGFloat {
            get { offset }
            set { offset = newValue }
        }

        var body: some View { ScrolledRowView(offset: offset, isRightToLeft: isRightToLeft, row: row) }
    }
}

#if canImport(UIKit)
private typealias PlatformView = UIView
private typealias PlatformScrollView = UIScrollView
#else
private typealias PlatformView = NSView
private typealias PlatformScrollView = NSScrollView
#endif

/// The platform's scroll view around the tabs. Lengths are counted from the leading edge.
private final class ScrolledRow {
    weak var view: PlatformView?
    var isRightToLeft = false
    /// The tab last scrolled to, or the first one while the row is being laid out.
    var stop: ExpressiveTabScroller.Stop?
    /// Set once a finger has taken the row from the spring.
    var isLetGo = false
    private var asked: CGFloat = 0

    private var scrollView: PlatformScrollView? {
        var ancestor = view?.superview
        while let view = ancestor {
            if let scrollView = view as? PlatformScrollView { return scrollView }
            ancestor = view.superview
        }
        return nil
    }

    /// Whether the scroll view is there and knows how long the row in it is.
    var isLaidOut: Bool {
        guard let view, let visibleLength else { return false }
        return visibleLength > 0 && view.bounds.width > 0 && contentLength >= view.bounds.width - 1
    }

    var offset: CGFloat? {
        guard let scrollView, let visibleLength else { return nil }
        let fromLeft = Self.x(of: scrollView) + Self.insets(of: scrollView).left
        return isRightToLeft ? contentLength - visibleLength - fromLeft : fromLeft
    }

    var visibleLength: CGFloat? {
        scrollView.map { $0.bounds.width - Self.insets(of: $0).left - Self.insets(of: $0).right }
    }

    func scroll(to offset: CGFloat) {
        // SwiftUI asks again whenever the row is redrawn, and by then it may have been dragged away.
        guard offset != asked else { return }
        asked = offset
        guard let scrollView, let visibleLength else { return }
        #if canImport(UIKit)
        if scrollView.isTracking || scrollView.isDragging || scrollView.isDecelerating { isLetGo = true }
        #endif
        guard !isLetGo else { return }
        // The spring goes past its end, and the row does not go past its own.
        let reached = min(max(offset, 0), max(contentLength - visibleLength, 0))
        let fromLeft = isRightToLeft ? contentLength - visibleLength - reached : reached
        Self.set(fromLeft - Self.insets(of: scrollView).left, of: scrollView)
    }

    #if canImport(UIKit)
    var contentLength: CGFloat { scrollView?.contentSize.width ?? 0 }

    private static func insets(of view: UIScrollView) -> UIEdgeInsets { view.adjustedContentInset }
    private static func x(of view: UIScrollView) -> CGFloat { view.contentOffset.x }
    private static func set(_ x: CGFloat, of view: UIScrollView) {
        view.contentOffset = CGPoint(x: x, y: view.contentOffset.y)
    }
    #else
    var contentLength: CGFloat { scrollView?.documentView?.frame.width ?? 0 }

    private static func insets(of view: NSScrollView) -> NSEdgeInsets { view.contentInsets }
    private static func x(of view: NSScrollView) -> CGFloat { view.contentView.bounds.minX }
    private static func set(_ x: CGFloat, of view: NSScrollView) {
        view.contentView.scroll(to: CGPoint(x: x, y: view.contentView.bounds.minY))
        view.reflectScrolledClipView(view.contentView)
    }
    #endif
}

private struct ScrolledRowView {
    let offset: CGFloat
    let isRightToLeft: Bool
    let row: ScrolledRow

    private func update(_ view: PlatformView) {
        row.view = view
        row.isRightToLeft = isRightToLeft
        row.scroll(to: offset)
    }
}

#if canImport(UIKit)
extension ScrolledRowView: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: UIView, context: Context) { update(view) }
}
#else
extension ScrolledRowView: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { NSView() }
    func updateNSView(_ view: NSView, context: Context) { update(view) }
}
#endif
