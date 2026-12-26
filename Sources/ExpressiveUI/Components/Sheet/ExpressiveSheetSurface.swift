import SwiftUI

/// The part a bottom sheet over the page and one in a scaffold share: the surface that is measured,
/// dragged and moved.
struct ExpressiveSheetSurface<HandleButton: View, Content: View>: View {
    let state: ExpressiveSheetState
    let shape: ExpressiveCornerShape
    let containerColor: Color
    let contentColor: Color
    let elevation: ExpressiveElevation
    let minHeight: CGFloat
    /// The height the sheet moves in.
    let fullHeight: CGFloat
    let insets: EdgeInsets
    let isDraggable: () -> Bool
    let release: (CGFloat) -> Void
    /// The anchors for a sheet this high.
    let layout: (_ sheetHeight: CGFloat) -> (ExpressiveSheetGeometry.Anchors, ExpressiveSheetValue)
    @ViewBuilder let handleButton: () -> HandleButton
    let content: Content

    /// The animation of the update in progress. Whatever changes the sheet's height moves its top,
    /// and the two have to go together.
    private final class Layout {
        var animation: Animation?
    }

    @State private var pending = Layout()

    var body: some View {
        VStack(spacing: 0) {
            ExpressiveSheetTopInset(position: state.position, inset: insets.top)
            handleButton()
            VStack(alignment: .leading, spacing: 0) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, insets.leading)
                .padding(.trailing, insets.trailing)
                .padding(.bottom, insets.bottom)
        }
        .expressiveContentColor(contentColor)
        .frame(minHeight: minHeight, alignment: .top)
        .modifier(
            ExpressiveSheetContainer(
                position: state.position, shape: shape, color: containerColor, elevation: elevation
            )
        )
        .background(
            GeometryReader { proxy in
                Color.clear.preference(key: ExpressiveSheetHeightKey.self, value: proxy.size.height)
            }
        )
        .transaction { [pending] in pending.animation = $0.animation }
        .onPreferenceChange(ExpressiveSheetHeightKey.self) { height in
            guard let height else { return }
            update(sheetHeight: height)
        }
        .onChange(of: Space(height: fullHeight, minHeight: minHeight)) { _ in
            guard let height = state.sheetHeight else { return }
            update(sheetHeight: height)
        }
        .expressiveDrag(
            .vertical,
            ExpressiveDragTarget(
                isEnabled: isDraggable,
                catchesTouches: { [state] in state.isAnimationRunning },
                hold: { [state] in state.drag.hold() },
                move: { [state] in state.drag.drag(by: $0) },
                release: release,
                hasRoom: { [state] in state.drag.room }
            )
        )
        .modifier(ExpressiveSheetPlacement(position: state.position, hidden: fullHeight))
    }

    private struct Space: Equatable {
        let height: CGFloat
        let minHeight: CGFloat
    }

    private func update(sheetHeight: CGFloat) {
        state.sheetHeight = sheetHeight
        // What does not fit is cut off at the bottom, as by the constraints a sheet is measured with in
        // Compose.
        let (anchors, target) = layout(min(sheetHeight, fullHeight))
        state.update(anchors, target: target, animation: pending.animation)
    }
}

private struct ExpressiveSheetHeightKey: PreferenceKey {
    static let defaultValue: CGFloat? = nil
    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) { value = value ?? nextValue() }
}

/// Keeps the top of the sheet clear of the status bar, by as much of it as the sheet has reached.
private struct ExpressiveSheetTopInset: View {
    @ObservedObject var position: ExpressiveDraggedPosition
    let inset: CGFloat

    var body: some View {
        Color.clear.frame(height: max(inset - max(position.offset ?? inset, 0), 0))
    }
}

/// The sheet's own shape, its shadow, and the clip its content gets.
///
/// A spring that carries a sheet past its last anchor lifts it off the bottom of the screen. Compose
/// stretches the surface to cover the gap and squeezes the content back; making the surface longer
/// comes to the same.
private struct ExpressiveSheetContainer: ViewModifier {
    @ObservedObject var position: ExpressiveDraggedPosition
    let shape: ExpressiveCornerShape
    let color: Color
    let elevation: ExpressiveElevation

    func body(content: Content) -> some View {
        let shape = ExpressiveLongerShape(shape: shape, extra: position.overflow)
        content
            .clipShape(shape)
            .background(shape.fill(color).expressiveElevation(elevation))
    }
}

private struct ExpressiveLongerShape: Shape {
    let shape: ExpressiveCornerShape
    var extra: CGFloat

    func path(in rect: CGRect) -> Path {
        shape.path(in: CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height + extra))
    }
}

private struct ExpressiveSheetPlacement: ViewModifier {
    @Environment(\.displayScale) private var displayScale
    @ObservedObject var position: ExpressiveDraggedPosition
    let hidden: CGFloat

    func body(content: Content) -> some View {
        let offset = position.offset ?? hidden
        content
            .offset(y: (offset * displayScale).rounded() / displayScale)
            // Its shadow would still show along the bottom of the screen.
            .opacity(offset >= hidden ? 0 : 1)
            // Out of sight is out of reach on Android, and VoiceOver goes wherever it is not told not to.
            .expressiveAccessibilityHidden(offset >= hidden)
    }
}
