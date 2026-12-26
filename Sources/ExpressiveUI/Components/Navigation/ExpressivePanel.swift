import SwiftUI

// What a navigation drawer and a side sheet have in common: a panel that slides in from one side of
// the screen, over the page or beside it.

/// Drags a panel from anywhere on the page.
struct ExpressiveDrawerDrag: ViewModifier {
    @Environment(\.layoutDirection) private var layoutDirection
    let state: ExpressiveDrawerState
    let edge: HorizontalEdge
    let isEnabled: Bool

    func body(content: Content) -> some View {
        // Positive is into the screen, whichever side the panel is on.
        let direction = edge.direction(in: layoutDirection)
        content.expressiveDrag(
            .horizontal,
            ExpressiveDragTarget(
                isEnabled: { [isEnabled] in isEnabled },
                catchesTouches: { [state] in state.isAnimationRunning },
                hold: { [state] in state.drag.hold() },
                move: { [state] in state.drag.drag(by: $0 * direction) * direction },
                release: { [state] in state.release(velocity: $0 * direction) },
                hasRoom: { [state] in state.drag.room }
            )
        )
    }
}

/// The panel and the scrim behind it.
struct ExpressiveModalPanel<Panel: View>: View {
    @ObservedObject var state: ExpressiveDrawerState
    @State private var width: CGFloat = 0
    let edge: HorizontalEdge
    let scrimColor: Color?
    let labels: ExpressiveDrawerLabels
    let closesOnScrimTap: Bool
    let panel: Panel

    var body: some View {
        ZStack {
            ExpressivePanelScrim(
                position: state.position, width: width, color: scrimColor, label: labels.scrim,
                onTap: state.isOpen ? { if closesOnScrimTap { state.requestClose() } } : nil
            )
            ExpressivePanel(
                state: state, edge: edge, label: labels.drawer, isModal: true, width: $width, panel: panel
            )
        }
        // The panel and the page behind it together, because that is the button that closes it.
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(state.isOpen ? .isModal : [])
    }
}

/// As dark as the panel is open. Unlike a bottom sheet's, it follows the finger.
private struct ExpressivePanelScrim: View {
    @Environment(\.expressiveColors) private var colors
    @ObservedObject var position: ExpressiveDraggedPosition
    let width: CGFloat
    let color: Color?
    let label: LocalizedStringKey
    let onTap: (() -> Void)?

    var body: some View {
        // `ScrimTokens.ContainerOpacity`.
        (color ?? colors.scrim.opacity(0.32))
            .opacity(position.openness(width: width))
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture { onTap?() }
            .allowsHitTesting(onTap != nil)
            .accessibilityElement()
            .accessibilityLabel(Text(label))
            .accessibilityAddTraits(.isButton)
            .accessibilityHidden(onTap == nil)
    }
}

/// The panel itself, laid out over the whole height of the screen and moved sideways.
struct ExpressivePanel<Panel: View>: View {
    @Environment(\.expressiveMotion) private var motion
    @ObservedObject var state: ExpressiveDrawerState
    let edge: HorizontalEdge
    let label: LocalizedStringKey
    let isModal: Bool
    @Binding var width: CGFloat
    let panel: Panel

    var body: some View {
        let _ = state.motion = motion
        GeometryReader { proxy in
            let safeArea = proxy.safeAreaInsets
            panel
                .environment(\.expressivePanelPosition, state.position)
                .environment(\.expressivePanelInsets, safeArea.only(edge == .leading ? [.vertical, .leading] : [.vertical, .trailing]))
                .background(
                    GeometryReader { Color.clear.preference(key: ExpressivePanelWidthKey.self, value: $0.size.width) }
                )
                .onPreferenceChange(ExpressivePanelWidthKey.self) { width in
                    self.width = width
                    state.update(width: width)
                }
                .expressiveNamedContainer(label)
                .expressiveEscape(isActive: state.isOpen) { state.requestClose() }
                .onChange(of: state.isOpen) { isOpen in
                    if isModal, isOpen { Self.moveVoiceOver() }
                }
                .modifier(ExpressivePanelVisibility(position: state.position, width: width))
                .modifier(ExpressivePanelOffset(position: state.position, edge: edge, rest: 0))
                .frame(
                    width: proxy.size.width + safeArea.leading + safeArea.trailing,
                    height: proxy.size.height + safeArea.top + safeArea.bottom,
                    alignment: edge == .leading ? .topLeading : .topTrailing
                )
                .ignoresSafeArea()
        }
        // A field on the page behind brings the keyboard up, and that is nothing to a drawer.
        .ignoresSafeArea(.keyboard)
    }

    /// Compose gives the focus to a drawer that has opened. VoiceOver stays on the button that opened it
    /// until it is told that there is something else to read, and then takes the first thing there is.
    private static func moveVoiceOver() {
        #if canImport(UIKit)
        UIAccessibility.post(notification: .screenChanged, argument: nil)
        #endif
    }
}

/// Compose does not place a closed drawer at all, so that nothing in it can be reached.
private struct ExpressivePanelVisibility: ViewModifier {
    @ObservedObject var position: ExpressiveDraggedPosition
    let width: CGFloat

    func body(content: Content) -> some View {
        let isVisible = position.openness(width: width) > 0
        content
            .opacity(isVisible ? 1 : 0)
            .disabled(!isVisible)
            .accessibilityHidden(!isVisible)
    }
}

/// Moves a panel, or the page it pushes along, with the drag.
struct ExpressivePanelOffset: ViewModifier {
    @Environment(\.displayScale) private var displayScale
    @ObservedObject var position: ExpressiveDraggedPosition
    let edge: HorizontalEdge
    /// Where the view is when the panel is open.
    let rest: CGFloat

    func body(content: Content) -> some View {
        let offset = rest + (position.offset ?? -rest)
        let rounded = (offset * displayScale).rounded() / displayScale
        // SwiftUI turns an offset round by itself in a right-to-left layout.
        content.offset(x: edge == .leading ? rounded : -rounded)
    }
}

/// A panel's shape and shadow, and the clip its content gets. A spring that carries the panel too far
/// leaves a gap at the side of the screen, and the surface is made longer to fill it.
struct ExpressivePanelContainer: ViewModifier {
    @ObservedObject var position: ExpressiveDraggedPosition
    let edge: HorizontalEdge
    let shape: ExpressiveCornerShape
    let color: Color
    let elevation: ExpressiveElevation

    func body(content: Content) -> some View {
        let shape = ExpressivePanelShape(shape: shape, extra: position.overflow, edge: edge)
        content
            .clipShape(shape)
            .background(shape.fill(color).expressiveElevation(elevation))
    }
}

struct ExpressivePanelShape: Shape {
    let shape: ExpressiveCornerShape
    var extra: CGFloat
    let edge: HorizontalEdge

    func path(in rect: CGRect) -> Path {
        var rect = rect
        if edge == .leading { rect.origin.x -= extra }
        rect.size.width += extra
        return shape.path(in: rect)
    }

    /// As the corners are, so that the extra length is still at the edge of the screen.
    @available(iOS 17.0, macOS 14.0, *)
    var layoutDirectionBehavior: LayoutDirectionBehavior { .mirrors }
}

private struct ExpressivePanelWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

extension ExpressiveDraggedPosition {
    /// For a panel that is never dragged.
    static let still = ExpressiveDraggedPosition()

    /// How much of a panel this wide has come in, from 0 to 1. Compose's `calculateFraction`.
    func openness(width: CGFloat) -> Double {
        guard width > 0, let offset else { return 0 }
        return min(max(1 + offset / width, 0), 1)
    }
}

extension HorizontalEdge {
    /// Which way a finger opens the panel: 1 for one that comes in from the left, and -1 for one that
    /// comes in from the right.
    func direction(in layoutDirection: LayoutDirection) -> CGFloat {
        (self == .leading) == (layoutDirection == .leftToRight) ? 1 : -1
    }
}
