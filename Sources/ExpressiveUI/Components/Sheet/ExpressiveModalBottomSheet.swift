import SwiftUI

public extension View {
    /// Presents a bottom sheet over the whole window, with the page dimmed behind it. Compose's
    /// `ModalBottomSheet`.
    ///
    /// ```swift
    /// @State private var isShowingFilters = false
    ///
    /// ResultsList()
    ///     .expressiveBottomSheet(isPresented: $isShowingFilters) {
    ///         Text("Filters").expressiveTextStyle(\.titleLarge).padding(.horizontal, 16)
    ///         FilterList()
    ///     }
    /// ```
    ///
    /// The sheet opens half way up the screen, or as far as its content reaches if that is less, and
    /// is dragged, thrown or stepped by its handle to the rest. A `ScrollView` or a `List` inside it
    /// shares the finger: the sheet opens fully before the list scrolls, and the list is back at its
    /// top before the sheet comes down.
    ///
    /// Dragging it away, a tap on the page behind and the Escape key all set `isPresented` false once
    /// the sheet has gone. Setting it false yourself sends the sheet off first, too.
    ///
    /// - Parameters:
    ///   - state: Pass one to move the sheet from code, to choose which positions it has or to
    ///     refuse some of them.
    ///   - maxWidth: `BottomSheetDefaults.SheetMaxWidth`. Nil for a sheet as wide as the screen.
    ///   - gesturesEnabled: Whether the sheet can be dragged.
    ///   - shape: Defaults to the theme's extra large corner at the top.
    ///   - containerColor: Defaults to `surfaceContainerLow`.
    ///   - contentColor: Defaults to the colour that goes with the container.
    ///   - scrimColor: What the page is covered with, opacity included. Defaults to `scrim` at 32%.
    ///   - insetEdges: The edges of the safe area the content keeps clear of. The keyboard is part of
    ///     the bottom one.
    ///   - dismissesOnScrimTap: Whether a tap outside closes the sheet.
    ///   - dismissesOnEscape: Whether the Escape key and VoiceOver's scrub close it. They stand in
    ///     for Android's back gesture, so a sheet that is fully open goes back to half first.
    ///   - labels: What the sheet says to VoiceOver.
    ///   - content: Laid out from the top, against the leading edge.
    ///   - dragHandle: Pass an `EmptyView` for a sheet without one.
    func expressiveBottomSheet<Content: View, DragHandle: View>(
        isPresented: Binding<Bool>,
        state: ExpressiveSheetState? = nil,
        maxWidth: CGFloat? = 640,
        gesturesEnabled: Bool = true,
        shape: ExpressiveCornerShape? = nil,
        containerColor: Color? = nil,
        contentColor: Color? = nil,
        shadowElevation: ExpressiveElevation = .level0,
        scrimColor: Color? = nil,
        insetEdges: Edge.Set = .vertical,
        dismissesOnScrimTap: Bool = true,
        dismissesOnEscape: Bool = true,
        labels: ExpressiveSheetLabels = ExpressiveSheetLabels(),
        @ViewBuilder content: () -> Content,
        @ViewBuilder dragHandle: () -> DragHandle = { ExpressiveSheetDragHandle() }
    ) -> some View {
        let content = content()
        let dragHandle = dragHandle()
        return modifier(
            ExpressiveModalSheetModifier(
                isPresented: isPresented, givenState: state, scrimColor: scrimColor,
                dismissesOnScrimTap: dismissesOnScrimTap, dismissesOnEscape: dismissesOnEscape,
                scrimLabel: labels.scrim
            ) { state in
                ExpressiveBottomSheet(
                    state: state, maxWidth: maxWidth, gesturesEnabled: gesturesEnabled, shape: shape,
                    containerColor: containerColor, contentColor: contentColor,
                    shadowElevation: shadowElevation, insetEdges: insetEdges,
                    // The window the sheet is presented in hears of the key and the scrub itself.
                    dismissesOnEscape: false, labels: labels,
                    content: { content }, dragHandle: { dragHandle }
                )
            }
        )
    }
}

private struct ExpressiveModalSheetModifier<Sheet: View>: ViewModifier {
    @Binding var isPresented: Bool
    let givenState: ExpressiveSheetState?
    let scrimColor: Color?
    let dismissesOnScrimTap: Bool
    let dismissesOnEscape: Bool
    let scrimLabel: LocalizedStringKey
    let sheet: (ExpressiveSheetState) -> Sheet

    @StateObject private var ownState = ExpressiveSheetState()

    /// How long the spring takes to clear a screen of any height.
    private static var exitDuration: TimeInterval { 0.3 }

    func body(content: Content) -> some View {
        let state = givenState ?? ownState
        content.expressivePresentation(
            isPresented: $isPresented,
            // One that was dragged away has gone already, and a window with nothing in it would
            // only be in the way.
            exitDuration: state.isVisible ? Self.exitDuration : 0,
            onDismissRequest: { if dismissesOnEscape { state.back() } }
        ) {
            ExpressiveModalSheetLayer(
                state: state, isPresented: $isPresented, scrimColor: scrimColor,
                dismissesOnScrimTap: dismissesOnScrimTap, scrimLabel: scrimLabel, sheet: sheet(state)
            )
        }
    }
}

private struct ExpressiveModalSheetLayer<Sheet: View>: View {
    @Environment(\.expressivePresentationIsVisible) private var isOnScreen
    @ObservedObject var state: ExpressiveSheetState
    @Binding var isPresented: Bool
    let scrimColor: Color?
    let dismissesOnScrimTap: Bool
    let scrimLabel: LocalizedStringKey
    let sheet: Sheet

    var body: some View {
        ZStack {
            ExpressiveScrim(isVisible: state.targetValue != .hidden, color: scrimColor, label: scrimLabel) {
                if dismissesOnScrimTap, state.enabledValues.contains(.hidden) { Task { await state.hide() } }
            }
            sheet
                .accessibilitySortPriority(1)
        }
        .onAppear {
            // However it came to be off the screen: thrown there, told to, or caught on its way in
            // and sent back.
            state.drag.onArrive = { if $0 == .hidden { isPresented = false } }
            // A busy app can be late with the first frame, and there is no change to hear of then.
            if isOnScreen { state.arrive() }
        }
        .onChange(of: isOnScreen) { isOnScreen in
            isOnScreen ? state.arrive() : state.leave()
        }
        .onDisappear { state.reset() }
    }
}

/// The dimmed page behind something modal. Compose's `Scrim`.
struct ExpressiveScrim: View {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.expressiveMotion) private var motion
    let isVisible: Bool
    var color: Color?
    let label: LocalizedStringKey
    let onTap: () -> Void

    var body: some View {
        // `ScrimTokens.ContainerOpacity`.
        (color ?? colors.scrim.opacity(0.32))
            .opacity(isVisible ? 1 : 0)
            .animation(motion.defaultEffects, value: isVisible)
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
            .allowsHitTesting(isVisible)
            .accessibilityElement()
            .accessibilityLabel(Text(label))
            .accessibilityAddTraits(.isButton)
            .expressiveAccessibilityHidden(!isVisible)
    }
}
