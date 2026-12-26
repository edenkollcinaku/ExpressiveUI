import SwiftUI

/// A bottom sheet drawn where it is put, over whatever is under it in the layout. Compose's
/// `BottomSheet`.
///
/// It fills the space it is given and slides up from the bottom of that, with no scrim and nothing
/// kept from being touched. For the usual kind, over the whole window with the page dimmed behind it,
/// use ``SwiftUI/View/expressiveBottomSheet(isPresented:state:maxWidth:gesturesEnabled:shape:containerColor:contentColor:shadowElevation:scrimColor:insetEdges:dismissesOnScrimTap:dismissesOnEscape:labels:content:dragHandle:)``.
/// For one that belongs to the page, use ``ExpressiveBottomSheetScaffold``.
///
/// ```swift
/// @StateObject private var sheet = ExpressiveSheetState()
///
/// ZStack {
///     Map()
///     ExpressiveBottomSheet(state: sheet) { PlaceDetails() }
/// }
/// ```
public struct ExpressiveBottomSheet<Content: View, DragHandle: View>: View {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.expressiveContentColor) private var surrounding
    @Environment(\.expressiveCorners) private var corners
    @Environment(\.expressiveMotion) private var motion

    private let state: ExpressiveSheetState
    private let maxWidth: CGFloat?
    private let gesturesEnabled: Bool
    private let shape: ExpressiveCornerShape?
    private let containerColor: Color?
    private let contentColor: Color?
    private let shadowElevation: ExpressiveElevation
    private let insetEdges: Edge.Set
    private let dismissesOnEscape: Bool
    private let labels: ExpressiveSheetLabels
    private let content: Content
    private let dragHandle: DragHandle

    /// - Parameters:
    ///   - state: Where the sheet is, and the means of moving it.
    ///   - maxWidth: `BottomSheetDefaults.SheetMaxWidth`. Nil for a sheet as wide as the screen.
    ///   - gesturesEnabled: Whether the sheet can be dragged.
    ///   - shape: Defaults to the theme's extra large corner at the top.
    ///   - containerColor: Defaults to `surfaceContainerLow`.
    ///   - contentColor: Defaults to the colour that goes with the container.
    ///   - insetEdges: The edges of the safe area the content keeps clear of.
    ///   - dismissesOnEscape: Whether the Escape key and VoiceOver's scrub close it. They stand in for
    ///     Android's back gesture, so a sheet that is fully open goes back to half first.
    ///   - labels: What the sheet says to VoiceOver.
    ///   - content: Laid out from the top, against the leading edge.
    ///   - dragHandle: Pass an `EmptyView` for a sheet without one.
    public init(
        state: ExpressiveSheetState,
        maxWidth: CGFloat? = 640,
        gesturesEnabled: Bool = true,
        shape: ExpressiveCornerShape? = nil,
        containerColor: Color? = nil,
        contentColor: Color? = nil,
        shadowElevation: ExpressiveElevation = .level0,
        insetEdges: Edge.Set = .bottom,
        dismissesOnEscape: Bool = true,
        labels: ExpressiveSheetLabels = ExpressiveSheetLabels(),
        @ViewBuilder content: () -> Content,
        @ViewBuilder dragHandle: () -> DragHandle = { ExpressiveSheetDragHandle() }
    ) {
        self.state = state
        self.maxWidth = maxWidth
        self.gesturesEnabled = gesturesEnabled
        self.shape = shape
        self.containerColor = containerColor
        self.contentColor = contentColor
        self.shadowElevation = shadowElevation
        self.insetEdges = insetEdges
        self.dismissesOnEscape = dismissesOnEscape
        self.labels = labels
        self.content = content()
        self.dragHandle = dragHandle()
    }

    public var body: some View {
        let _ = state.motion = motion
        GeometryReader { proxy in
            let safeArea = proxy.safeAreaInsets
            let width = proxy.size.width + safeArea.leading + safeArea.trailing
            let height = proxy.size.height + safeArea.top + safeArea.bottom
            surface(fullHeight: height, insets: safeArea.only(insetEdges))
                .frame(maxWidth: maxWidth ?? .infinity)
                .frame(width: width, height: height, alignment: .top)
                .ignoresSafeArea()
        }
    }

    private func surface(fullHeight: CGFloat, insets: EdgeInsets) -> some View {
        let container = containerColor ?? colors.surfaceContainerLow
        let foreground = contentColor ?? colors.contentColor(for: container) ?? surrounding
        return ExpressiveSheetSurface(
            state: state,
            shape: shape ?? ExpressiveCornerShape(top: corners.extraLarge),
            containerColor: container,
            contentColor: foreground,
            elevation: shadowElevation,
            minHeight: 0,
            fullHeight: fullHeight,
            insets: insets,
            // A sheet on its way in is not to be caught, only one that has arrived.
            isDraggable: { [state, gesturesEnabled] in gesturesEnabled && state.currentValue != .hidden },
            release: { [state] in state.release(velocity: $0, dampens: true) },
            layout: { [state] sheetHeight in
                let anchors = ExpressiveSheetGeometry.anchors(
                    fullHeight: fullHeight, sheetHeight: sheetHeight, enabled: state.enabledValues
                )
                let target = ExpressiveSheetGeometry.target(state.targetValue, from: state.drag.anchors, to: anchors)
                return (anchors, target)
            },
            handleButton: {
                if DragHandle.self != EmptyView.self {
                    ExpressiveModalSheetHandle(
                        state: state, labels: labels, contentColor: foreground,
                        gesturesEnabled: gesturesEnabled, handle: dragHandle
                    )
                }
            },
            content: content
        )
        .expressiveNamedContainer(labels.sheet)
        .modifier(ExpressiveSheetEscape(state: state, isEnabled: dismissesOnEscape))
    }
}

/// Only the sheet on the screen answers to the key.
private struct ExpressiveSheetEscape: ViewModifier {
    @ObservedObject var state: ExpressiveSheetState
    let isEnabled: Bool

    func body(content: Content) -> some View {
        content.expressiveEscape(isActive: isEnabled && state.isVisible) { state.back() }
    }
}

private struct ExpressiveModalSheetHandle<Handle: View>: View {
    @ObservedObject var state: ExpressiveSheetState
    let labels: ExpressiveSheetLabels
    let contentColor: Color
    let gesturesEnabled: Bool
    let handle: Handle

    var body: some View {
        ExpressiveSheetHandleButton(
            state: state, labels: labels, contentColor: contentColor,
            press: press,
            expand: gesturesEnabled && state.currentValue == .partiallyExpanded ? { run { await $0.expand() } } : nil,
            collapse: gesturesEnabled && state.currentValue != .partiallyExpanded && state.hasPartiallyExpandedState
                ? { run { await $0.partialExpand() } } : nil,
            dismiss: gesturesEnabled && state.enabledValues.contains(.hidden) ? { run { await $0.hide() } } : nil,
            handle: handle
        )
    }

    private func press() {
        switch state.currentValue {
        case .expanded: if state.enabledValues.contains(.hidden) { run { await $0.hide() } }
        case .partiallyExpanded: run { await $0.expand() }
        case .hidden: run { await $0.show() }
        }
    }

    private func run(_ movement: @escaping @MainActor (ExpressiveSheetState) async -> Bool) {
        Task { [state] in _ = await movement(state) }
    }
}

extension EdgeInsets {
    /// These insets on some edges, and none on the others.
    func only(_ edges: Edge.Set) -> EdgeInsets {
        EdgeInsets(
            top: edges.contains(.top) ? top : 0,
            leading: edges.contains(.leading) ? leading : 0,
            bottom: edges.contains(.bottom) ? bottom : 0,
            trailing: edges.contains(.trailing) ? trailing : 0
        )
    }
}
