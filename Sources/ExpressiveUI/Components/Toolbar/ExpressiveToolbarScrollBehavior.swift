import SwiftUI

// Ported from `ExitAlwaysFloatingToolbarScrollBehavior` in FloatingToolbar.kt and
// `ExitAlwaysScrollBehavior` in AppBar.kt of `androidx.compose.material3`.

/// Takes a toolbar out of the way as the content goes on towards its end, and brings it back as soon as
/// the content turns round. Compose's `FloatingToolbarDefaults.exitAlwaysScrollBehavior` and
/// `BottomAppBarDefaults.exitAlwaysScrollBehavior`.
///
/// ```swift
/// @StateObject private var behavior = ExpressiveToolbarScrollBehavior()
///
/// ScrollView { … }
///     .expressiveScrollBehavior(behavior)
///     .expressiveFloatingToolbar(alignment: .bottom, scrollBehavior: behavior) {
///         ExpressiveFloatingToolbar(items: actions)
///     }
/// ```
///
/// A docked toolbar takes it as a parameter of its own.
///
/// It goes point for point with the content, and never stops half way: let go there, it springs to
/// whichever end is nearer. The toolbar itself can be dragged out and back as well.
///
/// While VoiceOver runs the toolbar stays, since nobody could find it where it goes.
@MainActor
public final class ExpressiveToolbarScrollBehavior: ObservableObject {
    /// The edge a floating toolbar leaves by. A docked one leaves by the one it is at.
    public let exitEdge: Edge
    /// Whether scrolling moves the toolbar: `canScroll`. It can be dragged all the same.
    public var isEnabled = true
    /// Whether a toolbar let go half way springs to the nearer end.
    public var snaps: Bool
    /// Whether it goes on by itself with the speed it had.
    public var flings: Bool
    /// Whether all of the toolbar is out of sight.
    @Published public private(set) var isHidden = false

    /// How far the toolbar has gone. Compose's `state`.
    public let state = ExpressiveToolbarState()
    weak var scroll: ExpressiveScrollFollower?

    private let settling = ExpressiveBarSettling()

    public init(exitEdge: Edge = .bottom, snaps: Bool = true, flings: Bool = true) {
        self.exitEdge = exitEdge
        self.snaps = snaps
        self.flings = flings
    }

    /// Brings the toolbar back, whatever the content does: for a screen that has turned to something
    /// else.
    public func show() { go(to: 0) }

    /// Takes the toolbar away.
    public func hide() { go(to: state.offsetLimit) }

    private func go(to offset: CGFloat) {
        settling.stop()
        withAnimation(state.snap.animation) { set(offset) }
    }

    /// - Parameter distance: how far the toolbar has to go to be out of sight.
    func measure(_ distance: CGFloat) {
        let limit = -max(distance, 0)
        guard limit != state.offsetLimit else { return }
        let wasHidden = isHidden
        state.offsetLimit = limit
        set(wasHidden ? limit : state.offset)
    }

    /// The toolbar has been taken hold of.
    func dragBegan() { settling.stop() }

    /// - Parameter distance: positive is back on to the screen.
    /// - Returns: how much of it there was room for.
    @discardableResult
    func drag(_ distance: CGFloat) -> CGFloat {
        let start = state.offset
        set(start + distance)
        return state.offset - start
    }

    /// `settleFloatingToolbar` and `settleAppBarBottom`.
    func settle(velocity: CGFloat) {
        settling.start(
            from: state.offset, limit: state.offsetLimit, velocity: velocity,
            snap: snaps ? state.snap : nil, flings: flings
        ) { [weak self] in self?.set($0) }
    }

    private func set(_ offset: CGFloat) {
        let offset = min(max(offset, state.offsetLimit), 0)
        if offset != state.offset { state.offset = offset }
        let isHidden = state.offsetLimit < 0 && offset <= state.offsetLimit
        if isHidden != self.isHidden { self.isHidden = isHidden }
    }
}

/// How far a toolbar has gone out of the way. Compose's `FloatingToolbarState` and `BottomAppBarState`.
///
/// It changes with every frame of a scroll, and the behaviour it belongs to does not. So a view that goes
/// along with the toolbar observes this one, and the screen around it is left alone:
///
/// ```swift
/// struct Hint: View {
///     @ObservedObject var toolbar: ExpressiveToolbarState
///
///     var body: some View { Text("Tap to edit").opacity(1 - toolbar.collapsedFraction) }
/// }
///
/// Hint(toolbar: behavior.state)
/// ```
@MainActor
public final class ExpressiveToolbarState: ObservableObject {
    /// 0 when all of the toolbar is there, and negative from there down to `offsetLimit`.
    @Published public fileprivate(set) var offset: CGFloat = 0
    /// `offset` when the toolbar is out of sight. It is 0, and nothing moves, before the toolbar has said how
    /// far it is to the edge.
    @Published public fileprivate(set) var offsetLimit: CGFloat = 0

    /// 0 with the whole toolbar there, 1 with none of it.
    public var collapsedFraction: CGFloat { offsetLimit < 0 ? offset / offsetLimit : 0 }

    /// What takes the toolbar to the nearer end: the toolbar's, since it has the theme.
    var snap = ExpressiveMotionScheme.expressive.defaultEffectsSpring

    init() {}
}

extension ExpressiveToolbarScrollBehavior: ExpressiveScrollConnection {
    func scrollBegan() { settling.stop() }

    func postScroll(consumed: CGFloat, available: CGFloat) -> CGFloat {
        if isEnabled { set(state.offset + consumed) }
        return 0
    }

    func postFling(_ available: CGFloat) { settle(velocity: available) }
}

public extension View {
    /// Moves a toolbar along with the `ScrollView`, `List` or `Form` in this view. Give the toolbar the
    /// same behaviour.
    func expressiveScrollBehavior(_ behavior: ExpressiveToolbarScrollBehavior) -> some View {
        expressiveNestedScroll(behavior)
    }
}

// MARK: - The toolbar's side

/// `floatingScrollBehaviorModifier`: puts a floating toolbar where the behaviour has it.
struct ExpressiveToolbarExit: ViewModifier {
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn
    @Environment(\.layoutDirection) private var direction
    @Environment(\.expressiveMotion) private var motion
    @ObservedObject private var state: ExpressiveToolbarState
    @ObservedObject private var behavior: ExpressiveToolbarScrollBehavior

    /// What the toolbar lies over, in a coordinate space of that name.
    private let container: GeometryProxy
    private let space: AnyHashable

    init(behavior: ExpressiveToolbarScrollBehavior, container: GeometryProxy, space: AnyHashable) {
        self.behavior = behavior
        self.container = container
        self.space = space
        state = behavior.state
    }

    func body(content: Content) -> some View {
        content
            // Off the screen is out of the keyboard's reach too. It greys nothing that can be seen.
            .disabled(isHidden)
            .expressiveAccessibilityHidden(isHidden)
            .modifier(ExpressiveToolbarDragging(behavior: behavior, sign: sign, axis: axis, isEnabled: !isVoiceOverOn))
            .offset(offset)
            .background {
                GeometryReader { toolbar in
                    Color.clear.preference(
                        key: ExpressiveToolbarExitDistance.self, value: distance(of: toolbar.frame(in: .named(space)))
                    )
                }
                .accessibilityHidden(true)
            }
            .onPreferenceChange(ExpressiveToolbarExitDistance.self) { distance in
                guard let distance else { return }
                behavior.measure(distance)
            }
            .onAppear { state.snap = motion.defaultEffectsSpring }
            .onChange(of: motion) { state.snap = $0.defaultEffectsSpring }
    }

    private var isHidden: Bool { behavior.isHidden && !isVoiceOverOn }

    private var axis: Axis { [.top, .bottom].contains(behavior.exitEdge) ? .vertical : .horizontal }

    /// Which way on the screen brings the toolbar back.
    private var sign: CGFloat {
        switch behavior.exitEdge {
        case .top: return 1
        case .bottom: return -1
        case .leading: return direction == .rightToLeft ? -1 : 1
        case .trailing: return direction == .rightToLeft ? 1 : -1
        }
    }

    /// SwiftUI mirrors this by itself where text runs from right to left.
    private var offset: CGSize {
        let distance = isVoiceOverOn ? 0 : -state.offset
        switch behavior.exitEdge {
        case .top: return CGSize(width: 0, height: -distance)
        case .bottom: return CGSize(width: 0, height: distance)
        case .leading: return CGSize(width: -distance, height: 0)
        case .trailing: return CGSize(width: distance, height: 0)
        }
    }

    /// From the toolbar's inner edge to the container's outer one, and on over the safe area there: a
    /// toolbar that stopped at the home indicator would not be gone.
    private func distance(of toolbar: CGRect) -> CGFloat {
        let insets = container.safeAreaInsets
        let isAtRight = (behavior.exitEdge == .trailing) != (direction == .rightToLeft)
        switch behavior.exitEdge {
        case .top: return toolbar.maxY + insets.top
        case .bottom: return container.size.height - toolbar.minY + insets.bottom
        case .leading, .trailing:
            let inset = behavior.exitEdge == .leading ? insets.leading : insets.trailing
            return (isAtRight ? container.size.width - toolbar.minX : toolbar.maxX) + inset
        }
    }
}

/// The shrinking of `BottomAppBarLayout`. A docked toolbar gives the content its room as it goes, and
/// then leaves over the safe area, which is part of the bar in Compose.
struct ExpressiveDockedToolbarExit<Bar: View>: View {
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn
    @Environment(\.expressiveMotion) private var motion
    @ObservedObject private var state: ExpressiveToolbarState
    @ObservedObject private var behavior: ExpressiveToolbarScrollBehavior

    private let height: CGFloat
    private let bar: (_ height: CGFloat) -> Bar

    /// - Parameter bar: the toolbar at a height, its content at the top of it.
    init(behavior: ExpressiveToolbarScrollBehavior, height: CGFloat, @ViewBuilder bar: @escaping (CGFloat) -> Bar) {
        self.behavior = behavior
        self.height = height
        self.bar = bar
        state = behavior.state
    }

    var body: some View {
        let isHidden = behavior.isHidden && !isVoiceOverOn
        let gone = isVoiceOverOn ? 0 : -state.offset
        bar(max(height - gone, 0))
            .disabled(isHidden)
            .expressiveAccessibilityHidden(isHidden)
            .modifier(
                ExpressiveToolbarDragging(behavior: behavior, sign: -1, axis: .vertical, isEnabled: !isVoiceOverOn)
            )
            .offset(y: max(gone - height, 0))
            // Out here, where the bar does not move. There is less safe area below it the further it goes.
            .background {
                GeometryReader { proxy in
                    let inset = proxy.safeAreaInsets.bottom
                    Color.clear
                        .onAppear { behavior.measure(height + inset) }
                        .onChange(of: height + inset) { behavior.measure($0) }
                }
                .accessibilityHidden(true)
            }
            .onAppear { state.snap = motion.fastSpatialSpring }
            .onChange(of: motion) { state.snap = $0.fastSpatialSpring }
    }
}

private struct ExpressiveToolbarExitDistance: PreferenceKey {
    static let defaultValue: CGFloat? = nil
    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) { value = value ?? nextValue() }
}

/// `Modifier.draggable`, as a toolbar with a behaviour has it.
struct ExpressiveToolbarDragging: ViewModifier {
    let behavior: ExpressiveToolbarScrollBehavior
    /// Which way on the screen brings the toolbar back.
    let sign: CGFloat
    let axis: Axis
    let isEnabled: Bool

    func body(content: Content) -> some View {
        content.expressiveDrag(axis, ExpressiveDragTarget(
            isEnabled: { isEnabled },
            catchesTouches: { false },
            hold: behavior.dragBegan,
            move: { behavior.drag($0 * sign) * sign },
            release: { behavior.settle(velocity: $0 * sign) },
            hasRoom: { (false, false) }
        ))
    }
}
