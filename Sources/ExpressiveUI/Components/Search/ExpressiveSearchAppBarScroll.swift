// Ported from `SearchBarScrollState` and `EnterAlwaysSearchBarScrollBehavior` in Compose Material3's
// `SearchBar.kt`. Copyright 2024 The Android Open Source Project, Apache License 2.0.

import SwiftUI

/// The bar over its page, and what has the page say where it is.
struct ExpressiveSearchAppBarModifier<Bar: View>: ViewModifier {
    /// Not observed here, or the page would be gone through again for every point it scrolls.
    @State private var behavior = ExpressiveSearchBarScrollBehavior()

    let scrollsAway: Bool
    let bar: Bar

    func body(content: Content) -> some View {
        content
            .expressiveNestedScroll(behavior)
            .safeAreaInset(edge: .top, spacing: 0) {
                ExpressiveScrolledSearchBar(behavior: behavior, scrollsAway: scrollsAway, bar: bar)
            }
    }
}

private struct ExpressiveScrolledSearchBar<Bar: View>: View {
    @Environment(\.expressiveMotion) private var motion
    @ObservedObject var behavior: ExpressiveSearchBarScrollBehavior
    let scrollsAway: Bool
    let bar: Bar

    var body: some View {
        bar
            .environment(\.expressiveSearchAppBarIsOverlapping, behavior.isOverlapping)
            // `Modifier.draggable`. The bar is over the page and not in it, so what drags the page does
            // not reach it.
            .expressiveDrag(.vertical, ExpressiveDragTarget(
                isEnabled: { behavior.isEnabled },
                catchesTouches: { false },
                hold: behavior.scrollBegan,
                move: behavior.drag(by:),
                release: behavior.settle(velocity:),
                hasRoom: { (false, false) }
            ))
            .offset(y: behavior.offset)
            // Out here, where the bar does not move.
            .background {
                GeometryReader { proxy in
                    let height = proxy.size.height + proxy.safeAreaInsets.top
                    Color.clear
                        .onAppear { behavior.measure(height) }
                        .onChange(of: height) { behavior.measure($0) }
                }
                .accessibilityHidden(true)
            }
            .onAppear {
                behavior.isEnabled = scrollsAway
                behavior.snap = motion.defaultEffectsSpring
            }
            .onChange(of: scrollsAway) { behavior.isEnabled = $0 }
            .onChange(of: motion) { behavior.snap = $0.defaultEffectsSpring }
    }
}

/// The bar goes with the content as soon as that is scrolled up, and comes back as soon as it is
/// scrolled down.
@MainActor
final class ExpressiveSearchBarScrollBehavior: ObservableObject {
    /// `scrollOffset`: how far the bar has gone off the top, from `limit` to 0.
    @Published private(set) var offset: CGFloat = 0
    /// `scrollOffsetLimit`: where all of it has gone, the status bar it stands under included.
    private(set) var limit: CGFloat = 0
    /// Whether the content is under the bar.
    @Published private(set) var isOverlapping = false

    /// `canScroll`. A bar that stays is all there, and stays the colour it is.
    var isEnabled = true {
        didSet {
            guard isEnabled != oldValue else { return }
            settling.stop()
            if !isEnabled { move(to: 0) }
            contentMoved()
        }
    }

    /// `snapAnimationSpec`, `MotionSchemeKeyTokens.DefaultEffects`.
    var snap = ExpressiveMotionScheme.expressive.defaultEffectsSpring

    weak var scroll: ExpressiveScrollFollower?
    private let settling = ExpressiveBarSettling()

    /// The bar has been laid out, and has this far to go.
    func measure(_ height: CGFloat) {
        let limit = height.isFinite ? -max(height, 0) : 0
        guard limit != self.limit else { return }
        let wasGone = self.limit < 0 && offset <= self.limit
        change {
            self.limit = limit
            offset = wasGone ? limit : max(offset, limit)
        }
        contentMoved()
    }

    /// The bar itself is dragged, and takes the content along. Returns how much of it there was room
    /// for.
    func drag(by distance: CGFloat) -> CGFloat {
        let start = offset
        move(to: offset + distance)
        return offset - start
    }

    /// `settleSearchBar`.
    func settle(velocity: CGFloat) {
        settling.start(from: offset, limit: limit, velocity: velocity, snap: snap) { [weak self] in
            self?.move(to: $0)
        }
    }

    private func move(to wanted: CGFloat) {
        let wanted = min(max(wanted, limit), 0)
        if wanted != offset { change { offset = wanted } }
    }

    /// In Compose the content starts where the bar ends, so it comes along by itself.
    private func change(_ change: () -> Void) {
        if let scroll { scroll.carry(change) } else { change() }
    }

    /// The bar moves after the content. Returns how far it went.
    private func follow(_ distance: CGFloat) -> CGFloat {
        let start = offset
        let next = min(max(offset + distance, limit), 0)
        if next != offset { offset = next }
        return next - start
    }
}

extension ExpressiveSearchBarScrollBehavior: ExpressiveScrollConnection {
    var taken: CGFloat { -offset }
    var takesAtMost: CGFloat { isEnabled ? -limit : 0 }

    func scrollBegan() { settling.stop() }

    func preScroll(_ available: CGFloat) -> CGFloat { isEnabled ? follow(available) : 0 }

    func postFling(_ available: CGFloat) {
        if isEnabled { settle(velocity: available) }
    }

    func contentMoved() {
        guard let scroll else { return }
        // Code has moved the content away from under the bar.
        let gap = scroll.gap
        if gap > 0 { _ = follow(gap) }
        // `overlappedFraction() > 0.01`.
        let isOverlapping = isEnabled && limit < 0 && scroll.contentOffset > 0.01 * -limit
        if isOverlapping != self.isOverlapping { self.isOverlapping = isOverlapping }
    }
}
