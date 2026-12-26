import SwiftUI

/// Something beside a scroll view that goes along with it: a bar that collapses, a toolbar that gets
/// out of the way. `NestedScrollConnection`, as the behaviours of the bars use it.
///
/// Distances are Compose's, in points: positive is a finger going down and content coming back from
/// its start, negative is content going on towards its end.
///
/// ```swift
/// ScrollView { … }
///     .expressiveNestedScroll(connection)
/// ```
@MainActor
protocol ExpressiveScrollConnection: AnyObject {
    /// The scroll view being followed. Set by the scroll view, and to be kept weakly.
    var scroll: ExpressiveScrollFollower? { get set }

    /// How much shorter this has become above the content. See ``ExpressiveScrollFollower/carry(_:)``.
    var taken: CGFloat { get }
    /// How much shorter it can become.
    var takesAtMost: CGFloat { get }

    /// A finger has begun to move the content.
    func scrollBegan()
    /// `onPreScroll`. Returns what it takes of the movement before the content has any of it.
    func preScroll(_ available: CGFloat) -> CGFloat
    /// `onPostScroll`. `available` is what the content had no room for. Returns what it takes of that.
    func postScroll(consumed: CGFloat, available: CGFloat) -> CGFloat
    /// `onPostFling`. The content has come to rest, or to one of its ends with this much speed left.
    func postFling(_ available: CGFloat)
    /// The content is somewhere else, whoever moved it, or there is more or less of it. This comes
    /// after the calls above, and also when nobody scrolled.
    func contentMoved()
}

extension ExpressiveScrollConnection {
    var taken: CGFloat { 0 }
    var takesAtMost: CGFloat { 0 }
    func scrollBegan() {}
    func preScroll(_ available: CGFloat) -> CGFloat { 0 }
    func postScroll(consumed: CGFloat, available: CGFloat) -> CGFloat { 0 }
    func postFling(_ available: CGFloat) {}
    func contentMoved() {}
}

extension View {
    /// Tells `connection` what the vertical `ScrollView`, `List` or `Form` in this view does —
    /// `Modifier.nestedScroll`.
    ///
    /// It may arrive late, or be exchanged for another. With several of them the one last touched counts.
    func expressiveNestedScroll(_ connection: some ExpressiveScrollConnection) -> some View {
        modifier(ExpressiveNestedScroll(connection: connection))
    }
}

private struct ExpressiveNestedScroll: ViewModifier {
    let connection: any ExpressiveScrollConnection
    @StateObject private var room = ExpressiveScrollRoom()

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Color.clear
                    .frame(height: room.height)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .onChange(of: room.height) { room.laidOut = $0 }
            .overlay {
                ExpressiveOnScreen { ExpressiveScrollProbe(connection: connection, room: room) }
            }
    }
}

/// Space below content that is too short to scroll. Compose's bars collapse over that too, and here
/// they only can if the content goes along. It is a safe area, because SwiftUI sets the scroll view's own
/// inset, and content margins that come to more than the scroll view push the screen apart.
@MainActor
final class ExpressiveScrollRoom: ObservableObject {
    @Published fileprivate(set) var height: CGFloat = 0
    /// How much of it is in the scroll view already.
    fileprivate(set) var laidOut: CGFloat = 0
}

/// Where a scroll view is, in its own coordinates, and between which two offsets it can rest.
struct ExpressiveScrollGeometry: Equatable {
    var offset: CGFloat
    /// Its offset with the content at its start. A large title moves this as it opens and closes.
    var start: CGFloat
    /// Its offset with the content at its end. The same as `start` if there is nothing to scroll.
    var end: CGFloat

    init(offset: CGFloat, start: CGFloat, end: CGFloat) {
        self.offset = offset
        self.start = start
        self.end = max(start, end)
    }

    /// How far the content has gone from its start. A bounce is not part of it.
    var distance: CGFloat { min(max(offset, start), end) - start }
    // The offsets come rounded to pixels.
    var isAtStart: Bool { offset <= start + 0.5 }
    var isAtEnd: Bool { offset >= end - 0.5 }
}

/// Follows one scroll view, and shares its movements out as Compose's nested scrolling does.
///
/// A scroll view on iOS does not ask anybody before it moves, so nothing is taken from it. Instead the
/// content is inset by a bar's full height, and what a bar takes is how much shorter it becomes: the
/// content has moved by then, the bar follows its edge, and to the eye that is the same thing. The
/// content's offset in Compose's sense is what is left of the distance.
@MainActor
final class ExpressiveScrollFollower {
    private(set) var geometry = ExpressiveScrollGeometry(offset: 0, start: 0, end: 0)
    /// Whether a finger is moving the content.
    private(set) var isDragging = false
    /// Whether the content is still moving after a finger let it go.
    var isFlinging: Bool { fling != nil }

    /// Puts the scroll view at an offset.
    var move: (CGFloat) -> Void = { _ in }

    private struct Weak {
        weak var connection: (any ExpressiveScrollConnection)?
        weak var room: ExpressiveScrollRoom?
    }
    private var held: [Weak] = []
    private var connections: [any ExpressiveScrollConnection] { held.compactMap(\.connection) }

    /// Content nobody has scrolled yet starts below the bars as they are.
    private var isFresh = true
    private var isCarrying = false
    /// Where the content was last sent. It stops at the nearest pixel, and what that leaves over from every
    /// frame of a bar that settles would add up.
    private var aim: CGFloat?
    private var fling: Fling?

    private struct Fling {
        let velocity: CGFloat
        let origin: CGFloat
        /// The speed it had left at the end it came to, waiting for the bounce there to be over.
        var remainder: CGFloat?
    }

    /// How far the content is scrolled, beyond what the bars have made room for —
    /// `ScrollIndicatorState.scrollOffset`.
    var contentOffset: CGFloat { max(0, geometry.distance - taken) }
    var isAtStart: Bool { contentOffset <= 0.5 }
    var isAtEnd: Bool { geometry.isAtEnd }

    /// By how much the bars are too short for where the content is. Code that scrolls to the start can
    /// leave a gap between a collapsed bar and the content, and the bars grow to close it.
    var gap: CGFloat {
        let taken = taken, gap = taken - geometry.distance
        // Less than half a point is only the content's pixel.
        return gap > 0.5 && geometry.end - geometry.start >= taken ? gap : 0
    }

    private var taken: CGFloat { connections.reduce(0) { $0 + $1.taken } }
    private var takesAtMost: CGFloat { connections.reduce(0) { $0 + $1.takesAtMost } }

    func connect(_ connection: any ExpressiveScrollConnection, room: ExpressiveScrollRoom? = nil) {
        guard !held.contains(where: { $0.connection === connection }) else { return }
        held.removeAll { $0.connection == nil }
        held.append(Weak(connection: connection, room: room))
        connection.scroll = self
        settleIn()
        connection.contentMoved()
    }

    func disconnect(_ connection: any ExpressiveScrollConnection) {
        held.first { $0.connection === connection }?.room?.height = 0
        held.removeAll { $0.connection == nil || $0.connection === connection }
        if connection.scroll === self { connection.scroll = nil }
    }

    // MARK: What the scroll view does

    func beginDrag() {
        isDragging = true
        isFresh = false
        fling = nil
        connections.forEach { $0.scrollBegan() }
    }

    /// The content was moved by a finger, or by the fling that came of it.
    ///
    /// - Parameter finger: how far the finger went. At its end the content goes less far than that.
    func scroll(to next: ExpressiveScrollGeometry, finger: CGFloat = 0) {
        let last = geometry
        geometry = next

        // An inset that changes moves nothing by itself. A large title that opens moves both, and the
        // distance stays the same.
        var movement = next.offset == last.offset ? 0 : last.distance - next.distance
        if finger < 0, next.isAtEnd { movement = min(movement, finger) }
        if finger > 0, next.isAtStart { movement = max(movement, finger) }

        if movement != 0 { share(movement, from: last.distance) }
        connections.forEach { $0.contentMoved() }

        // Compose ends a fling where the content does, with the speed it still has. The bounce is
        // only for the eye.
        if !isDragging, let fling, fling.remainder == nil,
           fling.velocity > 0 ? next.isAtStart : next.isAtEnd {
            let left = remainder(of: fling, at: next.offset)
            // A bar that has stopped half way takes the content with it, so that has to be at rest.
            if isBetween { self.fling?.remainder = left } else { finish(with: left) }
        }
    }

    /// What `next` says happened without anybody scrolling: code moved the content, there is more of
    /// it, the phone was turned.
    func update(to next: ExpressiveScrollGeometry) {
        guard next != geometry else { return }
        geometry = next
        guard !isCarrying else { return }
        settleIn()
        connections.forEach { $0.contentMoved() }
    }

    /// - Parameter velocity: the finger's, in points per second.
    func endDrag(velocity: CGFloat) {
        guard isDragging else { return }
        isDragging = false
        let velocity = velocity.isFinite ? velocity : 0
        let isLeaving = velocity > 0 ? geometry.isAtStart : velocity < 0 && geometry.isAtEnd
        fling = Fling(velocity: velocity, origin: geometry.offset, remainder: isLeaving ? velocity : nil)
        if isLeaving, !isBetween { finish(with: velocity) }
    }

    /// The scroll view has stopped, and no finger is on it.
    func rest() {
        guard !isDragging, let fling else { return }
        finish(with: fling.remainder ?? 0)
    }

    private func finish(with velocity: CGFloat) {
        fling = nil
        connections.forEach { $0.postFling(velocity) }
    }

    /// `UIScrollView.DecelerationRate.normal` leaves 0.998 of the speed after every millisecond, which
    /// comes to this much of it lost for every point.
    private static let friction = -1000 * log(0.998)

    private func remainder(of fling: Fling, at offset: CGFloat) -> CGFloat {
        let left = max(0, abs(fling.velocity) - Self.friction * abs(offset - fling.origin))
        return fling.velocity < 0 ? -left : left
    }

    private var isBetween: Bool {
        let taken = taken
        return taken > 0.5 && taken < takesAtMost - 0.5
    }

    // MARK: What the bars make of it

    private func share(_ movement: CGFloat, from distance: CGFloat) {
        let connections = connections
        let before = max(0, distance - taken)

        var rest = movement
        for connection in connections { rest -= connection.preScroll(rest) }

        let after = max(0, geometry.distance - taken)
        let consumed = rest < 0 ? min(0, before - after) : rest > 0 ? max(0, before - after) : 0

        rest -= consumed
        for connection in connections { rest -= connection.postScroll(consumed: consumed, available: rest) }
    }

    /// Sees to it that the content can go far enough for every bar to become as short as it can.
    ///
    /// - Parameters:
    ///   - viewport: the height of the scroll view.
    ///   - insets: what it keeps free at the top and the bottom.
    func makeRoom(content: CGFloat, viewport: CGFloat, insets: CGFloat) {
        let insets = insets - held.reduce(0) { $0 + ($1.room?.laidOut ?? 0) }
        let most = takesAtMost
        // A bar that does not know yet how short it can be, or a scroll view with no size, has no answer.
        // More than there is between the insets would push the screen apart, so content that is shorter
        // than what the bars could give up only lets them give up as much as itself.
        let free = max(0, viewport - insets)
        var missing = most > 0 && most < viewport ? min(max(0, most + free - content).rounded(.up), free) : 0
        for held in held {
            let height = (held.connection?.takesAtMost ?? 0) > 0 ? missing : 0
            missing -= height
            if let room = held.room, abs(room.height - height) > 0.5 { room.height = height }
        }
    }

    /// Changes how much a bar has taken, and takes the content along. In Compose the content's padding
    /// is the bar's height, so it does that by itself.
    func carry(_ change: () -> Void) {
        let before = taken
        change()
        let distance = taken - before
        guard distance != 0 else { return }
        let origin = aim.flatMap { abs($0 - geometry.offset) < 0.5 ? $0 : nil } ?? geometry.offset
        aim = origin + distance
        isCarrying = true
        move(origin + distance)
        isCarrying = false
        connections.forEach { $0.contentMoved() }
    }

    /// New content under a bar that has collapsed belongs right below it, and not where the bar's
    /// lower edge would be.
    private func settleIn() {
        guard isFresh else { return }
        let taken = taken
        if geometry.distance < taken, geometry.end - geometry.start >= taken {
            isCarrying = true
            move(geometry.start + taken)
            isCarrying = false
        } else if geometry.distance > taken + 1 {
            isFresh = false
        }
    }
}

// MARK: - The scroll view

#if canImport(UIKit)
typealias ExpressivePlatformView = UIView
typealias ExpressivePlatformScrollView = UIScrollView
#else
typealias ExpressivePlatformView = NSView
typealias ExpressivePlatformScrollView = NSScrollView
#endif

extension ExpressivePlatformView {
    /// The nearest scroll view that is under `point` and goes up and down, looking further out until
    /// there is one. A row of cards has no top. What it is in may.
    func expressiveScrollView(at point: CGPoint) -> ExpressivePlatformScrollView? {
        var last: ExpressivePlatformView = self
        while let parent = last.superview {
            for sibling in parent.subviews.reversed() where sibling !== last {
                if let found = search(sibling, at: point) { return found }
            }
            last = parent
        }
        return nil
    }

    private func search(_ view: ExpressivePlatformView, at point: CGPoint) -> ExpressivePlatformScrollView? {
        guard view.isVisible else { return nil }
        if let scrollView = view as? ExpressivePlatformScrollView, scrollView.hasStart,
           scrollView.bounds.contains(convert(point, to: scrollView)) { return scrollView }
        for subview in view.subviews.reversed() {
            if let found = search(subview, at: point) { return found }
        }
        return nil
    }
}

private struct ExpressiveScrollProbe {
    let connection: any ExpressiveScrollConnection
    let room: ExpressiveScrollRoom
}

/// Lies over the content without being touched, and finds the scroll view in it.
private final class ExpressiveScrollProbeView: ExpressivePlatformView {
    var connection: (any ExpressiveScrollConnection)? {
        didSet {
            guard oldValue !== connection else { return }
            if let oldValue { watch?.follower.disconnect(oldValue) }
            // The new one is told where the content is, and SwiftUI is in the middle of an update.
            scrollView = nil
        }
    }

    var room: ExpressiveScrollRoom?

    private weak var scrollView: ExpressivePlatformScrollView?
    private var watch: ExpressiveScrollWatch? { scrollView.map(ExpressiveScrollWatch.of) }
    private var observer: CFRunLoopObserver?

    /// Every finger is offered to this first. It takes none of them, but with two lists side by side
    /// it says which one counts.
    private func offer(_ point: CGPoint) {
        guard bounds.contains(point), watch?.follower.isDragging != true,
              let found = expressiveScrollView(at: point) else { return }
        attach(to: found)
    }

    /// Nobody says that a list has arrived, or has made way for another. So this looks whenever the
    /// app has done something, once Core Animation (2,000,000) has put it on the screen.
    private func windowChanged() {
        if let observer { CFRunLoopObserverInvalidate(observer) }
        observer = nil
        guard window != nil else { return attach(to: nil) }
        observer = CFRunLoopObserverCreateWithHandler(
            nil, CFRunLoopActivity.beforeWaiting.rawValue, true, 2_000_001
        ) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.look() }
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
    }

    private func look() {
        guard window != nil, !bounds.isEmpty else { return }
        if let scrollView, scrollView.window === window,
           scrollView.convert(scrollView.bounds, to: self).intersects(bounds) {
            watch?.refresh()
        } else {
            attach(to: expressiveScrollView(at: CGPoint(x: bounds.midX, y: bounds.midY)))
        }
    }

    private func attach(to found: ExpressivePlatformScrollView?) {
        guard found !== scrollView else { return }
        if let connection { watch?.follower.disconnect(connection) }
        scrollView = found
        guard let connection, let watch else { return }
        watch.follower.connect(connection, room: room)
        watch.refresh()
    }

    #if canImport(UIKit)
    override func didMoveToWindow() {
        super.didMoveToWindow()
        windowChanged()
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        offer(point)
        return nil
    }
    #else
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        windowChanged()
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        offer(convert(point, from: superview))
        return nil
    }
    #endif
}

#if canImport(UIKit)
extension ExpressiveScrollProbe: UIViewRepresentable {
    func makeUIView(context: Context) -> ExpressiveScrollProbeView {
        let view = ExpressiveScrollProbeView()
        view.accessibilityElementsHidden = true
        return view
    }

    func updateUIView(_ view: ExpressiveScrollProbeView, context: Context) {
        view.room = room
        view.connection = connection
    }
}

private extension UIView {
    var isVisible: Bool { !isHidden && alpha > 0.01 }
}

private extension UIScrollView {
    var hasStart: Bool {
        !(self is UITextView) && (contentSize.width <= bounds.width || contentSize.height > bounds.height)
    }
}

/// Listens to one scroll view for everybody who follows it. The scroll view keeps it.
@MainActor
private final class ExpressiveScrollWatch: NSObject {
    let follower = ExpressiveScrollFollower()
    private weak var scrollView: UIScrollView?
    private var observation: NSKeyValueObservation?
    private let clock = ExpressiveFrameClock()
    private var lastTranslation: CGFloat = 0
    private var lastMovement: TimeInterval = 0
    /// `AssumePointerMoveStoppedMilliseconds`. A finger that rested this long before it lifted was not
    /// flinging anything, and UIKit still says how fast it came.
    private static let restingTime: TimeInterval = 0.04

    private static var key = 0

    static func of(_ scrollView: UIScrollView) -> ExpressiveScrollWatch {
        if let watch = objc_getAssociatedObject(scrollView, &key) as? ExpressiveScrollWatch { return watch }
        let watch = ExpressiveScrollWatch(scrollView)
        objc_setAssociatedObject(scrollView, &key, watch, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        return watch
    }

    private init(_ scrollView: UIScrollView) {
        self.scrollView = scrollView
        super.init()
        follower.update(to: geometry(of: scrollView))
        follower.move = { [weak self] offset in self?.move(to: offset) }
        observation = scrollView.observe(\.contentOffset) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.offsetChanged() }
        }
        scrollView.panGestureRecognizer.addTarget(self, action: #selector(panned))
    }

    private func geometry(of scrollView: UIScrollView) -> ExpressiveScrollGeometry {
        let inset = scrollView.adjustedContentInset
        return ExpressiveScrollGeometry(
            offset: scrollView.contentOffset.y,
            start: -inset.top,
            end: scrollView.contentSize.height + inset.bottom - scrollView.bounds.height
        )
    }

    private func move(to offset: CGFloat) {
        guard let scrollView, scrollView.contentOffset.y != offset else { return }
        // This stops a scroll view that is still moving. Setting the property does not.
        scrollView.setContentOffset(CGPoint(x: scrollView.contentOffset.x, y: offset), animated: false)
        follower.update(to: geometry(of: scrollView))
    }

    private func offsetChanged() {
        guard let scrollView else { return }
        switch scrollView.panGestureRecognizer.state {
        case .began, .changed, .ended:
            // `panned` comes right after this, and knows how far the finger went as well.
            return
        default:
            break
        }
        if follower.isFlinging {
            follower.scroll(to: geometry(of: scrollView))
        } else {
            follower.update(to: geometry(of: scrollView))
        }
    }

    /// Looks for what a scroll view does not announce: more content, another inset, another size.
    func refresh() {
        guard let scrollView, !follower.isDragging, !follower.isFlinging else { return }
        let inset = scrollView.adjustedContentInset
        follower.makeRoom(
            content: scrollView.contentSize.height, viewport: scrollView.bounds.height, insets: inset.top + inset.bottom
        )
        follower.update(to: geometry(of: scrollView))
    }

    @objc private func panned(_ pan: UIPanGestureRecognizer) {
        guard let scrollView else { return }
        let translation = pan.translation(in: scrollView).y
        switch pan.state {
        case .began:
            follower.beginDrag()
            // The content does not make up for the way it took to call this a drag.
            follower.scroll(to: geometry(of: scrollView))
            clock.start { [weak self] _ in self?.checkForRest() }
        case .changed:
            follower.scroll(to: geometry(of: scrollView), finger: translation - lastTranslation)
        case .ended, .cancelled, .failed:
            follower.scroll(to: geometry(of: scrollView))
            let isFling = pan.state == .ended
                && ProcessInfo.processInfo.systemUptime - lastMovement < Self.restingTime
            follower.endDrag(velocity: isFling ? pan.velocity(in: scrollView).y : 0)
        default:
            break
        }
        if translation != lastTranslation { lastMovement = ProcessInfo.processInfo.systemUptime }
        lastTranslation = translation
    }

    /// A scroll view tells only its delegate that it has stopped, and SwiftUI has that place.
    private func checkForRest() {
        guard let scrollView, scrollView.window != nil else { return clock.stop() }
        guard !scrollView.isTracking, !scrollView.isDragging, !scrollView.isDecelerating else { return }
        clock.stop()
        follower.rest()
    }
}
#else
extension ExpressiveScrollProbe: NSViewRepresentable {
    func makeNSView(context: Context) -> ExpressiveScrollProbeView { ExpressiveScrollProbeView() }

    func updateNSView(_ view: ExpressiveScrollProbeView, context: Context) {
        view.room = room
        view.connection = connection
    }
}

private extension NSView {
    var isVisible: Bool { !isHidden && alphaValue > 0.01 }
}

private extension NSScrollView {
    var hasStart: Bool {
        guard let documentView else { return false }
        return !(documentView is NSTextView)
            && (documentView.frame.width <= contentView.bounds.width || documentView.frame.height > contentView.bounds.height)
    }
}

/// Listens to one scroll view for everybody who follows it. The scroll view keeps it.
///
/// AppKit counts the momentum after a swipe as part of it, and does not say how fast it was.
@MainActor
private final class ExpressiveScrollWatch: NSObject {
    let follower = ExpressiveScrollFollower()
    private weak var scrollView: NSScrollView?
    /// Runs out when a wheel, which has no beginning and no end, has not turned for a while.
    private var wheel: DispatchWorkItem?

    private static var key = 0

    static func of(_ scrollView: NSScrollView) -> ExpressiveScrollWatch {
        if let watch = objc_getAssociatedObject(scrollView, &key) as? ExpressiveScrollWatch { return watch }
        let watch = ExpressiveScrollWatch(scrollView)
        objc_setAssociatedObject(scrollView, &key, watch, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        return watch
    }

    private init(_ scrollView: NSScrollView) {
        self.scrollView = scrollView
        super.init()
        follower.update(to: geometry(of: scrollView))
        follower.move = { [weak self] offset in self?.move(to: offset) }
        scrollView.contentView.postsBoundsChangedNotifications = true
        for (name, object, selector) in [
            (NSScrollView.willStartLiveScrollNotification, scrollView, #selector(began)),
            (NSScrollView.didLiveScrollNotification, scrollView, #selector(scrolled)),
            (NSScrollView.didEndLiveScrollNotification, scrollView, #selector(ended)),
            (NSView.boundsDidChangeNotification, scrollView.contentView, #selector(boundsChanged)),
        ] as [(Notification.Name, NSView, Selector)] {
            NotificationCenter.default.addObserver(self, selector: selector, name: name, object: object)
        }
    }

    private func geometry(of scrollView: NSScrollView) -> ExpressiveScrollGeometry {
        let inset = scrollView.contentInsets
        let clip = scrollView.contentView.bounds
        return ExpressiveScrollGeometry(
            offset: clip.minY,
            start: -inset.top,
            end: (scrollView.documentView?.frame.height ?? 0) + inset.bottom - clip.height
        )
    }

    private func move(to offset: CGFloat) {
        guard let scrollView else { return }
        scrollView.contentView.scroll(to: CGPoint(x: scrollView.contentView.bounds.minX, y: offset))
        scrollView.reflectScrolledClipView(scrollView.contentView)
        follower.update(to: geometry(of: scrollView))
    }

    func refresh() {
        guard let scrollView, !follower.isDragging else { return }
        let inset = scrollView.contentInsets
        follower.makeRoom(
            content: scrollView.documentView?.frame.height ?? 0, viewport: scrollView.contentView.bounds.height,
            insets: inset.top + inset.bottom
        )
        follower.update(to: geometry(of: scrollView))
    }

    @objc private func began() {
        wheel?.cancel()
        wheel = nil
        if !follower.isDragging { follower.beginDrag() }
    }

    @objc private func scrolled() {
        if !follower.isDragging || wheel != nil {
            if !follower.isDragging { follower.beginDrag() }
            wheel?.cancel()
            let work = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { self?.ended() } }
            wheel = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1, execute: work)
        }
        boundsChanged()
    }

    @objc private func ended() {
        boundsChanged()
        wheel = nil
        follower.endDrag(velocity: 0)
        follower.rest()
    }

    @objc private func boundsChanged() {
        guard let scrollView else { return }
        if follower.isDragging {
            follower.scroll(to: geometry(of: scrollView))
        } else {
            follower.update(to: geometry(of: scrollView))
        }
    }
}
#endif
