import SwiftUI

/// A page with a bottom sheet that is always part of it, showing its top edge until it is pulled up.
/// Compose's `BottomSheetScaffold`.
///
/// ```swift
/// ExpressiveBottomSheetScaffold(peekHeight: 128) {
///     MapView()
/// } sheet: {
///     Text("Nearby").expressiveTextStyle(\.titleLarge).padding(.horizontal, 16)
///     PlaceList()
/// }
/// ```
///
/// Nothing is dimmed and the page stays in use whatever the sheet does. The page reaches down behind
/// the sheet, with the peek height as a safe area, so a list in it scrolls clear of the sheet.
///
/// Fill the screen with it: the peek height is measured from the bottom of the screen, home
/// indicator included, as it is on Android.
public struct ExpressiveBottomSheetScaffold<Content: View, Sheet: View, TopBar: View, Snackbar: View, DragHandle: View>: View {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.expressiveContentColor) private var surrounding
    @Environment(\.expressiveCorners) private var corners
    @Environment(\.expressiveMotion) private var motion

    @StateObject private var ownState = ExpressiveSheetState(
        initialValue: .partiallyExpanded, enabledValues: [.partiallyExpanded, .expanded]
    )

    private let givenState: ExpressiveSheetState?
    private let peekHeight: CGFloat
    private let sheetMaxWidth: CGFloat?
    private let sheetShape: ExpressiveCornerShape?
    private let sheetContainerColor: Color?
    private let sheetContentColor: Color?
    private let sheetShadowElevation: ExpressiveElevation
    private let gesturesEnabled: Bool
    private let containerColor: Color?
    private let contentColor: Color?
    private let labels: ExpressiveSheetLabels
    private let content: Content
    private let sheet: Sheet
    private let topBar: TopBar
    private let snackbar: Snackbar
    private let dragHandle: DragHandle

    /// - Parameters:
    ///   - state: Pass one to move the sheet from code. Unless it is given
    ///     ``ExpressiveSheetValue/hidden`` among its values, the sheet cannot be put away.
    ///   - peekHeight: How much of the sheet shows when it is partially expanded.
    ///     `BottomSheetDefaults.SheetPeekHeight`.
    ///   - sheetMaxWidth: `BottomSheetDefaults.SheetMaxWidth`. Nil for a sheet as wide as the screen.
    ///   - sheetShape: Defaults to the theme's extra large corner at the top.
    ///   - sheetContainerColor: Defaults to `surfaceContainerLow`.
    ///   - sheetContentColor: Defaults to the colour that goes with the sheet's container.
    ///   - gesturesEnabled: Whether the sheet can be dragged. Compose's `sheetSwipeEnabled`.
    ///   - containerColor: The page's colour. Defaults to `surface`.
    ///   - contentColor: Defaults to the colour that goes with the page's.
    ///   - labels: What the sheet says to VoiceOver.
    ///   - content: The page.
    ///   - sheet: What is in the sheet, laid out from the top against the leading edge.
    ///   - topBar: Above the page, and behind the sheet.
    ///   - snackbar: Usually an ``ExpressiveSnackbarHost``. It sits on the sheet's top edge while the
    ///     sheet is partially expanded, and at the bottom of the screen otherwise.
    ///   - dragHandle: Pass an `EmptyView` for a sheet without one.
    public init(
        state: ExpressiveSheetState? = nil,
        peekHeight: CGFloat = 56,
        sheetMaxWidth: CGFloat? = 640,
        sheetShape: ExpressiveCornerShape? = nil,
        sheetContainerColor: Color? = nil,
        sheetContentColor: Color? = nil,
        sheetShadowElevation: ExpressiveElevation = .level1,
        gesturesEnabled: Bool = true,
        containerColor: Color? = nil,
        contentColor: Color? = nil,
        labels: ExpressiveSheetLabels = ExpressiveSheetLabels(),
        @ViewBuilder content: () -> Content,
        @ViewBuilder sheet: () -> Sheet,
        @ViewBuilder topBar: () -> TopBar = { EmptyView() },
        @ViewBuilder snackbar: () -> Snackbar = { EmptyView() },
        @ViewBuilder dragHandle: () -> DragHandle = { ExpressiveSheetDragHandle() }
    ) {
        givenState = state
        self.peekHeight = peekHeight > 0 ? peekHeight : 0
        self.sheetMaxWidth = sheetMaxWidth
        self.sheetShape = sheetShape
        self.sheetContainerColor = sheetContainerColor
        self.sheetContentColor = sheetContentColor
        self.sheetShadowElevation = sheetShadowElevation
        self.gesturesEnabled = gesturesEnabled
        self.containerColor = containerColor
        self.contentColor = contentColor
        self.labels = labels
        self.content = content()
        self.sheet = sheet()
        self.topBar = topBar()
        self.snackbar = snackbar()
        self.dragHandle = dragHandle()
    }

    private var state: ExpressiveSheetState { givenState ?? ownState }

    public var body: some View {
        let _ = state.motion = motion
        let page = containerColor ?? colors.surface
        GeometryReader { proxy in
            let safeArea = proxy.safeAreaInsets
            let height = proxy.size.height + safeArea.top + safeArea.bottom
            ZStack(alignment: .top) {
                VStack(spacing: 0) {
                    // Over the page, so that a shadow it casts falls on it.
                    topBar.zIndex(1)
                    content
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        // The peek is measured from the bottom of the screen, and this from the top
                        // of the home indicator.
                        .safeAreaInset(edge: .bottom, spacing: 0) {
                            Color.clear.frame(height: max(peekHeight - safeArea.bottom, 0)).accessibilityHidden(true)
                        }
                }
                // The sheet reaches into the safe area, and the stack would grow the page to match it.
                .frame(width: proxy.size.width, height: proxy.size.height)
                surface(fullHeight: height, insets: safeArea.only(.vertical))
                    .frame(maxWidth: sheetMaxWidth ?? .infinity)
                    .frame(width: proxy.size.width, height: height, alignment: .top)
                    .ignoresSafeArea()
                ExpressiveScaffoldSnackbar(
                    state: state, position: state.position, fullHeight: height,
                    bottomInset: safeArea.bottom, snackbar: snackbar
                )
                .frame(width: proxy.size.width, height: height, alignment: .top)
                .ignoresSafeArea()
            }
        }
        .expressiveContentColor(contentColor ?? colors.contentColor(for: page) ?? surrounding)
        .background(page.ignoresSafeArea())
    }

    private func surface(fullHeight: CGFloat, insets: EdgeInsets) -> some View {
        let container = sheetContainerColor ?? colors.surfaceContainerLow
        let foreground = sheetContentColor ?? colors.contentColor(for: container) ?? surrounding
        return ExpressiveSheetSurface(
            state: state,
            shape: sheetShape ?? ExpressiveCornerShape(top: corners.extraLarge),
            containerColor: container,
            contentColor: foreground,
            elevation: sheetShadowElevation,
            minHeight: peekHeight,
            fullHeight: fullHeight,
            insets: EdgeInsets(top: insets.top, leading: 0, bottom: 0, trailing: 0),
            isDraggable: { [gesturesEnabled] in gesturesEnabled },
            release: { [state] in state.release(velocity: $0, dampens: false) },
            layout: { [state, peekHeight] sheetHeight in
                let anchors = ExpressiveSheetGeometry.scaffoldAnchors(
                    layoutHeight: fullHeight, sheetHeight: sheetHeight, peekHeight: peekHeight,
                    enabled: state.enabledValues, isFirstLayout: state.drag.anchors.values.isEmpty,
                    restsPartiallyExpanded: state.currentValue == .partiallyExpanded && !state.isAnimationRunning
                )
                return (anchors, ExpressiveSheetGeometry.scaffoldTarget(state.targetValue, in: anchors))
            },
            handleButton: {
                if DragHandle.self != EmptyView.self {
                    ExpressiveScaffoldSheetHandle(
                        state: state, labels: labels, contentColor: foreground,
                        gesturesEnabled: gesturesEnabled, handle: dragHandle
                    )
                }
            },
            content: VStack(alignment: .leading, spacing: 0) { sheet }
                .frame(maxWidth: .infinity, alignment: .leading)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    Color.clear.frame(height: insets.bottom).accessibilityHidden(true)
                }
        )
    }
}

private struct ExpressiveScaffoldSheetHandle<Handle: View>: View {
    @ObservedObject var state: ExpressiveSheetState
    let labels: ExpressiveSheetLabels
    let contentColor: Color
    let gesturesEnabled: Bool
    let handle: Handle

    var body: some View {
        // There have to be two places to go between.
        let hasActions = gesturesEnabled && state.drag.anchors.values.count > 1
        let isPartial = state.currentValue == .partiallyExpanded
        ExpressiveSheetHandleButton(
            state: state, labels: labels, contentColor: contentColor,
            press: press,
            expand: hasActions && isPartial ? { run { await $0.expand() } } : nil,
            collapse: hasActions && !isPartial && state.hasPartiallyExpandedState
                ? { run { await $0.partialExpand() } } : nil,
            dismiss: hasActions && state.enabledValues.contains(.hidden) ? { run { await $0.hide() } } : nil,
            handle: handle
        )
    }

    private func press() {
        switch state.currentValue {
        case .expanded:
            if state.enabledValues.contains(.hidden) {
                run { await $0.hide() }
            } else if state.enabledValues.contains(.partiallyExpanded) {
                run { await $0.partialExpand() }
            }
        case .partiallyExpanded: run { await $0.expand() }
        case .hidden: run { await $0.show() }
        }
    }

    private func run(_ movement: @escaping @MainActor (ExpressiveSheetState) async -> Bool) {
        Task { [state] in _ = await movement(state) }
    }
}

/// Rides on the sheet while that is partially expanded, and lies over it otherwise.
private struct ExpressiveScaffoldSnackbar<Snackbar: View>: View {
    @ObservedObject var state: ExpressiveSheetState
    @ObservedObject var position: ExpressiveDraggedPosition
    let fullHeight: CGFloat
    let bottomInset: CGFloat
    let snackbar: Snackbar

    var body: some View {
        let bottom = state.currentValue == .partiallyExpanded
            ? position.offset ?? fullHeight
            : fullHeight - bottomInset
        snackbar.frame(height: max(bottom, 0), alignment: .bottom)
    }
}
