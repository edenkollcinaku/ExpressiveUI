import SwiftUI

// Ported from `TopAppBarState` and the three scroll behaviours in AppBar.kt of
// `androidx.compose.material3`.

/// How far a top app bar has collapsed, and over what. Compose's `TopAppBarState`.
///
/// Keep one per screen. The bar gets it inside a scroll behaviour, and the content beside it:
///
/// ```swift
/// @StateObject private var appBar = ExpressiveTopAppBarState()
///
/// ExpressiveScaffold { padding in
///     ScrollView { Rows().padding(padding) }
///         .expressiveScrollBehavior(appBar)
/// } topBar: {
///     ExpressiveTopAppBar("Inbox", size: .large, scrollBehavior: .exitUntilCollapsed(appBar))
/// }
/// ```
@MainActor
public final class ExpressiveTopAppBarState: ObservableObject {
    /// `heightOffset` when the bar is as short as it gets. The bar sets it once it knows how tall it is.
    public private(set) var heightOffsetLimit: CGFloat
    /// How much shorter the bar is than it can be: 0 when it is whole, and negative from there down to
    /// `heightOffsetLimit`. The content comes along when it is set, so to bring the bar back for a screen
    /// that has turned to something else, make it 0.
    public var heightOffset: CGFloat {
        get { offset }
        set {
            settling.stop()
            move(to: newValue)
        }
    }
    private var offset: CGFloat
    /// How far the content has gone below the bar: 0 at its start, and negative from there.
    public private(set) var contentOffset: CGFloat

    weak var scroll: ExpressiveScrollFollower?

    /// What the bar follows the content by. The bar says, whenever it is drawn, and keeps it: a behaviour
    /// has the state in it, and what it asks through `canScroll` may well have too.
    weak var rules: ExpressiveTopAppBarRules?
    private var behavior: ExpressiveTopAppBarScrollBehavior? { rules?.behavior }

    private let settling: ExpressiveBarSettling

    /// The parameters are for a bar that is not to start out whole, as in a preview.
    public convenience init(
        heightOffsetLimit: CGFloat = -.infinity, heightOffset: CGFloat = 0, contentOffset: CGFloat = 0
    ) {
        self.init(
            heightOffsetLimit: heightOffsetLimit, heightOffset: heightOffset, contentOffset: contentOffset, clock: nil
        )
    }

    init(
        heightOffsetLimit: CGFloat = -.infinity, heightOffset: CGFloat = 0, contentOffset: CGFloat = 0,
        clock: ExpressiveFrameClock?
    ) {
        let limit = heightOffsetLimit.isNaN ? -.infinity : min(heightOffsetLimit, 0)
        self.heightOffsetLimit = limit
        offset = heightOffset.isNaN ? 0 : min(max(heightOffset, limit), 0)
        self.contentOffset = contentOffset
        settling = ExpressiveBarSettling(clock: clock)
    }

    /// The state of a bar that follows nothing.
    static let still = ExpressiveTopAppBarState()

    /// What the bar has lost. One that has not been measured yet does not know what it can lose, and is
    /// whole until it does.
    var measuredOffset: CGFloat { heightOffsetLimit.isFinite ? offset : 0 }

    /// 0 with the whole bar there, 1 with as little of it as it leaves.
    public var collapsedFraction: CGFloat {
        heightOffsetLimit < 0 ? measuredOffset / heightOffsetLimit : 0
    }

    /// How much of the bar has content under it: 0 while the content is at its start, 1 once it has gone
    /// the bar's height. A small bar changes colour as soon as this is not 0.
    public var overlappedFraction: CGFloat {
        guard heightOffsetLimit < 0 else { return 0 }
        // A bar that has not been measured yet has no height for the content to go.
        guard heightOffsetLimit.isFinite else { return contentOffset == 0 ? 0 : 1 }
        return min(abs(contentOffset) / -heightOffsetLimit, 1)
    }

    /// The bar has been laid out, and can lose this much of its height.
    func measure(_ height: CGFloat) {
        let limit = -max(height, 0)
        guard abs(limit - heightOffsetLimit) > 0.01 else { return }
        // Larger text makes a taller bar. One that had collapsed stays that way.
        let hadCollapsed = heightOffsetLimit.isFinite && offset < 0 && offset <= heightOffsetLimit + 0.5
        change {
            heightOffsetLimit = limit
            offset = hadCollapsed ? limit : max(offset, limit)
        }
    }

    // MARK: Moving the bar

    /// Takes the content along, which in Compose has the bar's height for a padding.
    private func move(to wanted: CGFloat) {
        let wanted = min(max(wanted, heightOffsetLimit), 0)
        guard wanted != offset, !wanted.isNaN else { return }
        change { offset = wanted }
    }

    private func change(_ change: () -> Void) {
        objectWillChange.send()
        if let scroll { scroll.carry(change) } else { change() }
    }

    /// The bar moves after the content. Returns how far it went.
    private func follow(_ distance: CGFloat) -> CGFloat {
        guard heightOffsetLimit.isFinite else { return 0 }
        let next = min(max(offset + distance, heightOffsetLimit), 0)
        let moved = next - offset
        if moved != 0 {
            objectWillChange.send()
            offset = next
        }
        return moved
    }

    /// The bar has been taken hold of.
    func dragBegan() { settling.stop() }

    /// Returns how much of it there was room for.
    @discardableResult
    func drag(_ distance: CGFloat) -> CGFloat {
        let start = offset
        move(to: start + distance)
        return offset - start
    }

    /// `settleAppBar`.
    func settle(velocity: CGFloat) {
        guard let rules, let behavior, behavior.kind != .pinned else { return }
        settling.start(
            from: offset, limit: heightOffsetLimit, velocity: velocity,
            snap: behavior.snaps ? rules.snap : nil, flings: behavior.flings
        ) { [weak self] in self?.move(to: $0) }
    }
}

extension ExpressiveTopAppBarState: ExpressiveScrollConnection {
    private var follows: Bool { behavior?.canScroll() ?? false }

    var taken: CGFloat { -measuredOffset }
    var takesAtMost: CGFloat {
        guard let behavior, behavior.kind != .pinned, heightOffsetLimit.isFinite else { return taken }
        return -heightOffsetLimit
    }

    func scrollBegan() { settling.stop() }

    func preScroll(_ available: CGFloat) -> CGFloat {
        guard follows, let kind = behavior?.kind else { return 0 }
        switch kind {
        case .pinned: return 0
        case .enterAlways: return follow(available)
        case .exitUntilCollapsed: return available < 0 ? follow(available) : 0
        }
    }

    func postScroll(consumed: CGFloat, available: CGFloat) -> CGFloat {
        guard follows, behavior?.kind == .exitUntilCollapsed else { return 0 }
        return available > 0 ? follow(available) : 0
    }

    func postFling(_ available: CGFloat) { settle(velocity: available) }

    func contentMoved() {
        guard let scroll else { return }
        // Code has moved the content away from under the bar.
        let gap = scroll.gap
        if gap > 0 { _ = follow(gap) }

        guard behavior.map({ $0.canScroll() }) ?? true else { return }
        let before = overlappedFraction
        let gone = scroll.contentOffset < 0.5 ? 0 : -scroll.contentOffset
        guard gone != contentOffset else { return }
        contentOffset = gone
        // It goes on changing for as long as the content does. Nothing looks any different by then.
        if overlappedFraction != before { objectWillChange.send() }
    }
}

/// What a top app bar does as the content beside it scrolls. Compose's `TopAppBarScrollBehavior`.
public struct ExpressiveTopAppBarScrollBehavior {
    enum Kind: Equatable { case pinned, enterAlways, exitUntilCollapsed }

    let kind: Kind
    let state: ExpressiveTopAppBarState
    let snaps: Bool
    let flings: Bool
    let canScroll: () -> Bool

    /// The bar stays as it is, and takes its other colour while there is content under it.
    /// `pinnedScrollBehavior()`.
    ///
    /// - Parameter canScroll: Whether the bar takes any notice of the content.
    public static func pinned(
        _ state: ExpressiveTopAppBarState, canScroll: @escaping () -> Bool = { true }
    ) -> Self {
        Self(kind: .pinned, state: state, snaps: false, flings: false, canScroll: canScroll)
    }

    /// The bar goes as the content moves on, and comes back as soon as it turns round.
    /// `enterAlwaysScrollBehavior()`.
    ///
    /// - Parameters:
    ///   - snaps: Whether a bar let go half way springs to the nearer end.
    ///   - flings: Whether it goes on by itself with the speed the content was thrown at.
    ///   - canScroll: Whether the bar takes any notice of the content. It can be dragged all the same.
    public static func enterAlways(
        _ state: ExpressiveTopAppBarState, snaps: Bool = true, flings: Bool = true,
        canScroll: @escaping () -> Bool = { true }
    ) -> Self {
        Self(kind: .enterAlways, state: state, snaps: snaps, flings: flings, canScroll: canScroll)
    }

    /// The bar goes as the content moves on, and comes back once the content is at its start again.
    /// `exitUntilCollapsedScrollBehavior()`, for the bars of two rows.
    ///
    /// - Parameters:
    ///   - snaps: Whether a bar let go half way springs to the nearer end.
    ///   - flings: Whether it goes on by itself with the speed the content was thrown at.
    ///   - canScroll: Whether the bar takes any notice of the content. It can be dragged all the same.
    public static func exitUntilCollapsed(
        _ state: ExpressiveTopAppBarState, snaps: Bool = true, flings: Bool = true,
        canScroll: @escaping () -> Bool = { true }
    ) -> Self {
        Self(kind: .exitUntilCollapsed, state: state, snaps: snaps, flings: flings, canScroll: canScroll)
    }
}

/// What a bar tells its state about itself.
@MainActor
final class ExpressiveTopAppBarRules {
    var behavior: ExpressiveTopAppBarScrollBehavior?
    /// What takes a bar that was let go half way to the nearer end: the bar's, since it has the theme.
    var snap = ExpressiveMotionScheme.expressive.defaultEffectsSpring

    init(_ behavior: ExpressiveTopAppBarScrollBehavior? = nil) { self.behavior = behavior }
}

public extension View {
    /// Moves a top app bar along with the `ScrollView`, `List` or `Form` in this view. Give the bar a
    /// behaviour with the same state.
    ///
    /// The bar lies over the content, which is inset by the whole of it: an ``ExpressiveScaffold`` does
    /// that, and so does `safeAreaInset(edge: .top)`. A bar that is above the scroll view in a stack
    /// cannot give its room to it.
    func expressiveScrollBehavior(_ state: ExpressiveTopAppBarState) -> some View {
        expressiveNestedScroll(state)
    }
}
