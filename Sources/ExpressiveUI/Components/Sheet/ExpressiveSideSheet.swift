import SwiftUI

/// The two ways a side sheet shares the screen with the page.
public enum ExpressiveSideSheetKind: Sendable {
    /// Beside the page, which makes room for it and stays in use.
    case standard
    /// Over the page, which is dimmed until the sheet is dealt with.
    case modal
}

/// What a side sheet says to VoiceOver.
public struct ExpressiveSideSheetLabels {
    /// The button that closes the sheet.
    public var close: LocalizedStringKey
    /// The button that goes back a step.
    public var back: LocalizedStringKey
    /// The dimmed page behind a modal sheet, which closes it.
    public var scrim: LocalizedStringKey

    public init(close: LocalizedStringKey = "Close", back: LocalizedStringKey = "Back", scrim: LocalizedStringKey = "Close sheet") {
        self.close = close
        self.back = back
        self.scrim = scrim
    }
}

public extension View {
    /// Presents a side sheet: a panel along the trailing edge, for what goes with the page rather
    /// than in it. Filters, details, a list to pick from.
    ///
    /// ```swift
    /// Gallery()
    ///     .expressiveSideSheet("Filters", isPresented: $isFiltering) {
    ///         FilterList()
    ///     } actions: {
    ///         Button("Apply", action: apply).buttonStyle(.expressive(.filled))
    ///         Button("Reset", action: reset).buttonStyle(.expressive(.outlined))
    ///     }
    /// ```
    ///
    /// Compose has no side sheet, so this one is drawn from Material's own specification and moves as
    /// Compose's drawers do: a modal one can be dragged back to the edge it came from.
    ///
    /// - Parameters:
    ///   - headline: The sheet's title, which is also its name to VoiceOver.
    ///   - kind: Whether it goes over the page or beside it.
    ///   - width: 256pt unless there is a reason, and at most 400.
    ///   - isDetached: Whether it floats 16pt clear of the screen's edges, rounded all round.
    ///   - showsDivider: A line along the page's side of a standard sheet, or above the actions of a
    ///     modal one. Standard sheets have it unless told otherwise, because they are the page's own
    ///     colour.
    ///   - gesturesEnabled: Whether a modal sheet can be dragged, and closed by a tap outside.
    ///   - shape: Defaults to a rectangle for a standard sheet, the large corner on the page's side
    ///     for a modal one, and on every side for a detached one.
    ///   - containerColor: Defaults to `surface` for a standard sheet, and to `surfaceContainerLow`.
    ///   - scrimColor: What the page is covered with, opacity included. Defaults to `scrim` at 32%.
    ///   - onBack: Adds a back button before the headline, for a sheet with steps.
    ///   - content: Put a `ScrollView` around what may be longer than the screen.
    ///   - actions: Buttons, in a row along the bottom, or under each other where a row does not fit.
    func expressiveSideSheet<Content: View, Actions: View>(
        _ headline: LocalizedStringKey,
        isPresented: Binding<Bool>,
        kind: ExpressiveSideSheetKind = .modal,
        width: CGFloat = 256,
        isDetached: Bool = false,
        showsDivider: Bool? = nil,
        gesturesEnabled: Bool = true,
        shape: ExpressiveCornerShape? = nil,
        containerColor: Color? = nil,
        scrimColor: Color? = nil,
        labels: ExpressiveSideSheetLabels = ExpressiveSideSheetLabels(),
        onBack: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) -> some View {
        modifier(
            ExpressiveSideSheetModifier(
                isPresented: isPresented, kind: kind, gesturesEnabled: gesturesEnabled,
                scrimColor: scrimColor, headline: headline, labels: labels,
                sheet: ExpressiveSideSheet(
                    headline: headline, kind: kind, width: width > 0 ? min(width, ExpressiveSideSheetMetrics.maximumWidth) : 0,
                    isDetached: isDetached, showsDivider: showsDivider ?? (kind == .standard), shape: shape,
                    containerColor: containerColor, labels: labels, onBack: onBack,
                    onClose: { isPresented.wrappedValue = false }, content: content(), actions: actions()
                )
            )
        )
    }
}

/// From the specification at m3.material.io/components/side-sheets/specs.
enum ExpressiveSideSheetMetrics {
    static let maximumWidth: CGFloat = 400
    static let detachedMargin: CGFloat = 16
    /// From the edges of the sheet to what is in it.
    static let padding: CGFloat = 24
    /// The same, before a leading icon.
    static let iconPadding: CGFloat = 16
    static let headerSpacing: CGFloat = 12
    static let actionsTop: CGFloat = 16
    /// A button is 48pt to touch around a 24pt icon, and the paddings above are to the icon.
    static let iconMargin: CGFloat = 12
}

private struct ExpressiveSideSheetModifier<Sheet: View>: ViewModifier {
    @Binding var isPresented: Bool
    let kind: ExpressiveSideSheetKind
    let gesturesEnabled: Bool
    let scrimColor: Color?
    let headline: LocalizedStringKey
    let labels: ExpressiveSideSheetLabels
    let sheet: Sheet

    func body(content: Content) -> some View {
        switch kind {
        case .standard:
            ExpressiveStandardSideSheet(isPresented: isPresented, headline: headline, page: content, sheet: sheet)
        case .modal:
            content.modifier(
                ExpressiveModalSideSheet(
                    isPresented: $isPresented, gesturesEnabled: gesturesEnabled, scrimColor: scrimColor,
                    labels: ExpressiveDrawerLabels(drawer: headline, scrim: labels.scrim), sheet: sheet
                )
            )
        }
    }
}

/// The page and the sheet side by side. The page gives up as much width as the sheet has.
private struct ExpressiveStandardSideSheet<Page: View, Sheet: View>: View {
    @Environment(\.expressiveMotion) private var motion
    let isPresented: Bool
    let headline: LocalizedStringKey
    let page: Page
    let sheet: Sheet

    @State private var width: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
            HStack(spacing: 0) {
                page.frame(maxWidth: .infinity, maxHeight: .infinity)
                sheet
                    .environment(\.expressivePanelInsets, EdgeInsets(top: insets.top, leading: 0, bottom: insets.bottom, trailing: insets.trailing))
                    .fixedSize(horizontal: true, vertical: false)
                    .frame(height: proxy.size.height + insets.top + insets.bottom)
                    .background(GeometryReader { Color.clear.preference(key: ExpressiveSideSheetWidthKey.self, value: $0.size.width) })
                    .onPreferenceChange(ExpressiveSideSheetWidthKey.self) { width = $0 }
                    .padding(EdgeInsets(top: -insets.top, leading: 0, bottom: -insets.bottom, trailing: -insets.trailing))
                    // Whatever is not on the screen yet is past its edge, and takes no room.
                    .frame(width: isPresented ? max(width - insets.trailing, 0) : 0, alignment: .leading)
                    .disabled(!isPresented)
                    .expressiveNamedContainer(headline)
                    .expressiveAccessibilityHidden(!isPresented)
            }
            .animation(isPresented ? motion.defaultSpatial : motion.fastEffects, value: isPresented)
        }
    }
}

private struct ExpressiveSideSheetWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

private struct ExpressiveModalSideSheet<Sheet: View>: ViewModifier {
    @Binding var isPresented: Bool
    let gesturesEnabled: Bool
    let scrimColor: Color?
    let labels: ExpressiveDrawerLabels
    let sheet: Sheet

    @StateObject private var state = ExpressiveDrawerState()

    func body(content: Content) -> some View {
        content.expressivePresentation(
            isPresented: $isPresented, exitDuration: state.offset.map { $0 > -1 } ?? false ? 0.3 : 0,
            onDismissRequest: { state.requestClose() }
        ) {
            ExpressiveModalSideSheetLayer(
                state: state, isPresented: $isPresented, gesturesEnabled: gesturesEnabled,
                scrimColor: scrimColor, labels: labels, sheet: sheet
            )
        }
    }
}

private struct ExpressiveModalSideSheetLayer<Sheet: View>: View {
    @Environment(\.expressivePresentationIsVisible) private var isOnScreen
    @ObservedObject var state: ExpressiveDrawerState
    @Binding var isPresented: Bool
    let gesturesEnabled: Bool
    let scrimColor: Color?
    let labels: ExpressiveDrawerLabels
    let sheet: Sheet

    var body: some View {
        Color.clear
            .overlay {
                ExpressiveModalPanel(
                    state: state, edge: .trailing, scrimColor: scrimColor, labels: labels,
                    closesOnScrimTap: gesturesEnabled, panel: sheet
                )
            }
            .modifier(ExpressiveDrawerDrag(state: state, edge: .trailing, isEnabled: gesturesEnabled))
            .onAppear {
                state.drag.onArrive = { if $0 == .closed { isPresented = false } }
                // A busy app can be late with the first frame, and there is no change to hear of then.
                if isOnScreen { arrive() }
            }
            .onChange(of: isOnScreen) { isOnScreen in
                if isOnScreen { arrive() } else { state.leave() }
            }
            .onDisappear { state.drag.snap(to: .closed, insisting: true) }
    }

    private func arrive() {
        state.drag.onceLaidOut { Task { await state.open() } }
    }
}

/// The sheet itself: a headline, whatever it is for, and the buttons that end it.
private struct ExpressiveSideSheet<Content: View, Actions: View>: View {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.expressiveContentColor) private var surrounding
    @Environment(\.expressiveCorners) private var corners
    @Environment(\.expressivePanelInsets) private var insets
    @Environment(\.expressivePanelPosition) private var position

    private typealias Metrics = ExpressiveSideSheetMetrics

    let headline: LocalizedStringKey
    let kind: ExpressiveSideSheetKind
    let width: CGFloat
    let isDetached: Bool
    let showsDivider: Bool
    let shape: ExpressiveCornerShape?
    let containerColor: Color?
    let labels: ExpressiveSideSheetLabels
    let onBack: (() -> Void)?
    let onClose: () -> Void
    let content: Content
    let actions: Actions

    var body: some View {
        let container = containerColor ?? (kind == .modal ? colors.surfaceContainerLow : colors.surface)
        let margin = isDetached ? Metrics.detachedMargin : 0
        VStack(alignment: .leading, spacing: 0) {
            header
            VStack(alignment: .leading, spacing: 0) { content }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            if Actions.self != EmptyView.self { footer }
        }
        .expressiveContentColor(colors.contentColor(for: container) ?? surrounding)
        // A detached sheet is inside the safe area already.
        .padding(isDetached ? EdgeInsets() : insets)
        .frame(width: width + (isDetached ? 0 : insets.trailing))
        .overlay(alignment: .leading) {
            if showsDivider, kind == .standard, !isDetached { ExpressiveDivider(.vertical) }
        }
        .modifier(
            ExpressivePanelContainer(
                position: isDetached ? .still : position ?? .still, edge: .trailing,
                shape: shape ?? defaultShape, color: container, elevation: kind == .modal ? .level1 : .level0
            )
        )
        .padding(margin)
        .padding(isDetached ? insets : EdgeInsets())
    }

    private var defaultShape: ExpressiveCornerShape {
        if isDetached { return ExpressiveCornerShape(corners.large) }
        return ExpressiveCornerShape(leading: kind == .modal ? corners.large : .none)
    }

    private var header: some View {
        HStack(spacing: 0) {
            if let onBack {
                Button(labels.back, systemImage: "arrow.backward", action: onBack)
                    .padding(.leading, Metrics.iconPadding - Metrics.iconMargin)
            }
            Text(headline)
                .expressiveTextStyle(\.titleLarge)
                .accessibilityAddTraits(.isHeader)
                .padding(.leading, onBack == nil ? Metrics.padding : Metrics.headerSpacing - Metrics.iconMargin)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(labels.close, systemImage: "xmark", action: onClose)
                .padding(.trailing, Metrics.padding - Metrics.iconMargin)
        }
        .buttonStyle(.expressiveIcon)
        .expressiveContentColor(colors.onSurfaceVariant)
        .padding(.top, Metrics.padding - Metrics.iconMargin)
        .padding(.bottom, Metrics.headerSpacing - Metrics.iconMargin)
    }

    private var footer: some View {
        VStack(spacing: 0) {
            if showsDivider, kind == .modal { ExpressiveDivider() }
            // Large text soon has two buttons wider than the sheet, and words broken in the middle.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { actions }
                VStack(alignment: .leading, spacing: 8) { actions }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(EdgeInsets(top: Metrics.actionsTop, leading: Metrics.padding, bottom: Metrics.padding, trailing: Metrics.padding))
        }
    }
}
