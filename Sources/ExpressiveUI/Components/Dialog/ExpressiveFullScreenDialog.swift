import SwiftUI

public extension View {
    /// Shows Material's full-screen dialog: a task of several steps that is saved or abandoned as a
    /// whole, such as a new event in a calendar.
    ///
    /// ```swift
    /// .expressiveFullScreenDialog("New event", isPresented: $isAdding) {
    ///     EventForm(event: $draft)
    /// } action: {
    ///     Button("Save") { store.add(draft); isAdding = false }
    /// }
    /// ```
    ///
    /// Compose has no component for this one. The sizes and colours are the ones on
    /// m3.material.io, which asks for it on phones only: in a window at least 600 wide and 480 tall
    /// the same content is shown as a dialog, 560 wide over a scrim.
    ///
    /// The action does not close the dialog by itself, since saving may fail. Set `isPresented` when
    /// it has worked. The close button does, or calls `onDismissRequest`, which is the place to ask
    /// whether to discard what was written: an `expressiveAlert` may be shown over this.
    ///
    /// - Parameters:
    ///   - title: A few words, kept to one line. A long one belongs in the content.
    ///   - isPresented: Set false to take the dialog away.
    ///   - dismissal: What sends the dialog away besides its close button. A tap outside means
    ///     something only where there is an outside, and is left out unless you ask for it, because
    ///     it would lose the work.
    ///   - scrollsContent: False for content that scrolls by itself or fills the space. It then gets
    ///     no padding either.
    ///   - colors: Whatever is nil comes from the theme.
    ///   - closeLabel: What VoiceOver calls the close button.
    ///   - paneTitle: What VoiceOver says as it enters the dialog.
    ///   - onDismissRequest: Called by the close button and the Escape key instead of setting
    ///     `isPresented` false.
    ///   - content: Laid out from the leading edge with 24pt around it.
    ///   - action: The button at the end of the bar at the top.
    ///   - bottomBar: Buttons for a bar at the bottom, where an action needs more room.
    func expressiveFullScreenDialog<Content: View, Action: View, BottomBar: View>(
        _ title: LocalizedStringKey,
        isPresented: Binding<Bool>,
        dismissal: ExpressiveDialogDismissal = .escape,
        scrollsContent: Bool = true,
        colors: ExpressiveDialogColors = ExpressiveDialogColors(),
        closeLabel: LocalizedStringKey = "Close",
        paneTitle: LocalizedStringKey = "Dialog",
        onDismissRequest: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder action: () -> Action = { EmptyView() },
        @ViewBuilder bottomBar: () -> BottomBar = { EmptyView() }
    ) -> some View {
        expressiveFullScreenDialog(
            Text(title), isPresented: isPresented, dismissal: dismissal, scrollsContent: scrollsContent,
            colors: colors, closeLabel: closeLabel, paneTitle: paneTitle, onDismissRequest: onDismissRequest,
            content: content, action: action, bottomBar: bottomBar
        )
    }

    /// Shows Material's full-screen dialog with a title you have already made a `Text` of, or none.
    func expressiveFullScreenDialog<Content: View, Action: View, BottomBar: View>(
        _ title: Text? = nil,
        isPresented: Binding<Bool>,
        dismissal: ExpressiveDialogDismissal = .escape,
        scrollsContent: Bool = true,
        colors: ExpressiveDialogColors = ExpressiveDialogColors(),
        closeLabel: LocalizedStringKey = "Close",
        paneTitle: LocalizedStringKey = "Dialog",
        onDismissRequest: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder action: () -> Action = { EmptyView() },
        @ViewBuilder bottomBar: () -> BottomBar = { EmptyView() }
    ) -> some View {
        let request = onDismissRequest ?? { isPresented.wrappedValue = false }
        let panel = ExpressiveFullScreenDialogContent(
            title: title, colors: colors, closeLabel: closeLabel, scrolls: scrollsContent, close: request,
            content: content(), action: action(), bottomBar: bottomBar()
        )
        return expressivePresentation(
            isPresented: isPresented,
            exitDuration: ExpressiveFullScreenDialogMotion.exitDuration,
            onDismissRequest: { if dismissal.contains(.escape) { request() } }
        ) {
            ExpressiveFullScreenDialogLayer(
                paneTitle: paneTitle,
                onOutsideTap: { if dismissal.contains(.outsideTap) { request() } },
                panel: panel
            )
        }
    }
}

/// Material asks for an enter and exit transition and names no numbers. These are the pair its motion
/// guide gives for something that comes onto the screen and leaves it for good.
enum ExpressiveFullScreenDialogMotion {
    static let enter = ExpressiveEasing.emphasizedDecelerate.animation(duration: ExpressiveDuration.medium4)
    static let exit = ExpressiveEasing.emphasizedAccelerate.animation(duration: ExpressiveDuration.short4)
    static let exitDuration: TimeInterval = ExpressiveDuration.short4 + 0.05
}

struct ExpressiveFullScreenDialogLayer<Panel: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.expressivePresentationIsVisible) private var isVisible

    let paneTitle: LocalizedStringKey
    let onOutsideTap: () -> Void
    let panel: Panel

    @State private var hasArrived = false

    var body: some View {
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
            let window = CGSize(
                width: proxy.size.width + insets.leading + insets.trailing,
                height: proxy.size.height + insets.top + insets.bottom
            )
            let fills = Self.fillsWindow(window)
            ZStack {
                if !fills { ExpressiveDialogScrim(onTap: onOutsideTap) }

                ExpressiveFullScreenDialogPlacement(fills: fills) {
                    panel
                        .environment(\.expressiveDialogFillsWindow, fills)
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel(Text(paneTitle))
                        .accessibilityAddTraits(.isModal)
                        .allowsHitTesting(isVisible)
                        // Not nothing, as in ``ExpressiveDialogLayer``.
                        .opacity(isVisible || (fills && !reduceMotion) ? 1 : 0.01)
                        .offset(y: offset(fills: fills, height: window.height))
                        .animation(animation(fills: fills), value: isVisible)
                }
            }
        }
        .onChange(of: isVisible) { if $0 { hasArrived = true } }
    }

    /// Material keeps the full screen for compact windows, which are those under 600 wide or 480 tall.
    static func fillsWindow(_ window: CGSize) -> Bool {
        window.width < 600 || window.height < 480
    }

    private func offset(fills: Bool, height: CGFloat) -> CGFloat {
        if isVisible || reduceMotion { return 0 }
        if fills { return height }
        return hasArrived ? ExpressiveDialogMotion.exitOffset : ExpressiveDialogMotion.enterOffset
    }

    private func animation(fills: Bool) -> Animation {
        if fills { return isVisible ? ExpressiveFullScreenDialogMotion.enter : ExpressiveFullScreenDialogMotion.exit }
        return isVisible ? ExpressiveDialogMotion.enter : ExpressiveDialogMotion.exit
    }
}

/// All of the space on a phone, and a dialog's share of it elsewhere. One layout for both, so that a
/// window being resized does not make the form in it start again.
private struct ExpressiveFullScreenDialogPlacement: Layout {
    let fills: Bool
    /// `Container width; Max 560dp`, whatever the platform gives other dialogs.
    private let width = ExpressiveDialogWidth(min: 560, max: 560, followsPlatform: false)

    init(fills: Bool) { self.fills = fills }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews {
            let size = fills
                ? bounds.size
                : ExpressiveDialogPlacement.size(of: subview, in: bounds.size, width: width, maxHeight: .infinity)
            subview.place(
                at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: ProposedViewSize(size)
            )
        }
    }
}

private struct ExpressiveDialogFillsWindowKey: EnvironmentKey {
    static let defaultValue = true
}

private extension EnvironmentValues {
    var expressiveDialogFillsWindow: Bool {
        get { self[ExpressiveDialogFillsWindowKey.self] }
        set { self[ExpressiveDialogFillsWindowKey.self] = newValue }
    }
}

/// The dialog itself, without the window.
struct ExpressiveFullScreenDialogContent<Content: View, Action: View, BottomBar: View>: View {
    @Environment(\.expressiveColors) private var themeColors
    @Environment(\.expressiveCorners) private var corners
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.expressiveDialogFillsWindow) private var fillsWindow

    /// `Header height` and `Bottom action bar height`.
    private let barHeight: CGFloat = 56
    /// `Top/left/right padding`.
    private let contentPadding: CGFloat = 24
    /// A text button has 12 of its own, which puts its label where the content ends.
    private let buttonPadding: CGFloat = 12

    let title: Text?
    var colors = ExpressiveDialogColors()
    var closeLabel: LocalizedStringKey = "Close"
    var scrolls = true
    var close: () -> Void = {}
    let content: Content
    let action: Action
    let bottomBar: BottomBar

    @State private var isScrolled = false

    var body: some View {
        VStack(spacing: 0) {
            header
            Group {
                if scrolls {
                    scrollView
                } else {
                    content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            }
            .expressiveContentColor(colors.content ?? themeColors.onSurface)
            if BottomBar.self != EmptyView.self { bar }
        }
        .background(container.ignoresSafeArea(edges: bleed))
        .mask(ExpressiveCornerShape(fillsWindow ? .none : corners.extraLarge).ignoresSafeArea(edges: bleed))
    }

    private var container: Color { colors.container ?? themeColors.surface }

    /// Only a dialog that fills the window has bars of the system's to go under.
    private var bleed: Edge.Set { fillsWindow ? .all : [] }

    private var header: some View {
        HStack(spacing: 0) {
            ExpressiveCloseButton(label: closeLabel, color: colors.icon ?? themeColors.onSurface, action: close)
            title?
                .expressiveTextStyle(\.titleLarge)
                .foregroundStyle(colors.title ?? themeColors.onSurface)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
                .padding(.leading, 4)
            Spacer(minLength: 8)
            action
                .expressiveContentColor(themeColors.primary)
                .buttonStyle(ExpressiveSlotButtonStyle())
        }
        // The 24pt icon starts 16 in, in the middle of a 48pt button.
        .padding(.leading, 4)
        .padding(.trailing, buttonPadding)
        .frame(minHeight: barHeight)
        // `Header container on scroll`.
        .background((isScrolled ? themeColors.surfaceContainer : container).ignoresSafeArea(edges: bleed))
        .animation(motion.defaultEffects, value: isScrolled)
    }

    private var scrollView: some View {
        ScrollView {
            content
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .padding(contentPadding)
                .background(
                    GeometryReader { proxy in
                        Color.clear.preference(
                            key: ExpressiveDialogScrollKey.self,
                            value: proxy.frame(in: .named(ExpressiveDialogScrollKey.space)).minY
                        )
                    }
                )
        }
        .coordinateSpace(name: ExpressiveDialogScrollKey.space)
        .onPreferenceChange(ExpressiveDialogScrollKey.self) { top in
            let scrolled = top < -0.5
            if scrolled != isScrolled { isScrolled = scrolled }
        }
    }

    private var bar: some View {
        HStack(spacing: 8) { bottomBar }
            .expressiveContentColor(themeColors.primary)
            .buttonStyle(ExpressiveSlotButtonStyle())
            .padding(.horizontal, buttonPadding)
            .frame(maxWidth: .infinity, minHeight: barHeight, alignment: .trailing)
            .background(container.ignoresSafeArea(edges: bleed))
    }
}

/// How far the content has gone under the header.
private struct ExpressiveDialogScrollKey: PreferenceKey {
    static let space = "expressive-full-screen-dialog"
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value += nextValue() }
}
