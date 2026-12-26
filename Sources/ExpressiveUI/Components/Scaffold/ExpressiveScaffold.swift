import SwiftUI

// Ported from Scaffold.kt of `androidx.compose.material3`.

/// Where the floating action button of an ``ExpressiveScaffold`` goes. Compose's `FabPosition`.
public enum ExpressiveFABPosition: Sendable, Hashable, CaseIterable {
    /// At the bottom, at the start of the screen, above the bottom bar.
    case start
    /// In the middle, above the bottom bar.
    case center
    /// At the end, above the bottom bar. The default.
    case end
    /// At the end and over the bottom bar, for one with room in it.
    case endOverlay
}

/// Puts the parts of a screen in their places: a bar at the top, one at the bottom, a floating action
/// button and snackbars that keep clear of it, and the content behind them all.
///
/// ```swift
/// ExpressiveScaffold { padding in
///     ScrollView { Rows().padding(padding) }
/// } topBar: {
///     ExpressiveTopAppBar("Inbox")
/// } bottomBar: {
///     ExpressiveNavigationBar(selection: $tab, items: items)
/// } snackbarHost: {
///     ExpressiveSnackbarHost(snackbars)
/// } floatingActionButton: {
///     Button("Compose", systemImage: "pencil") { compose() }
/// }
/// ```
///
/// The content has the whole screen, behind the bars and out to every edge. `padding` is what the bars
/// and the safe area cover of it. Give it to what scrolls and not to the scroll view, so that the rows pass
/// under the bars. A `List` has no such place: `expressiveContentPadding(_:)` insets it, and any scroll
/// view, from outside.
///
/// Every part but the content can be left out.
public struct ExpressiveScaffold<
    Content: View, TopBar: View, BottomBar: View, SnackbarHost: View, FloatingActionButton: View
>: View {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.expressiveContentColor) private var surrounding
    @Environment(\.expressiveTonalElevation) private var tonalElevation

    private let floatingActionButtonPosition: ExpressiveFABPosition
    private let containerColor: Color?
    private let contentColor: Color?
    private let content: (EdgeInsets) -> Content
    private let topBar: TopBar
    private let bottomBar: BottomBar
    private let snackbarHost: SnackbarHost
    private let floatingActionButton: FloatingActionButton

    /// - Parameters:
    ///   - floatingActionButtonPosition: Where the floating action button goes.
    ///   - containerColor: What the screen is painted with. Nil is `background`.
    ///   - contentColor: Nil is what is legible on the container.
    ///   - content: The screen itself. It is given how much of it is covered at each edge.
    ///   - topBar: Usually an ``ExpressiveTopAppBar``.
    ///   - bottomBar: An ``ExpressiveNavigationBar``, an ``ExpressiveBottomAppBar`` or an
    ///     ``ExpressiveDockedToolbar``.
    ///   - snackbarHost: An ``ExpressiveSnackbarHost``. It is kept 12 from what is around it.
    ///   - floatingActionButton: A button. It is drawn as a floating action button unless it has a style of
    ///     its own.
    public init(
        floatingActionButtonPosition: ExpressiveFABPosition = .end,
        containerColor: Color? = nil,
        contentColor: Color? = nil,
        @ViewBuilder content: @escaping (_ padding: EdgeInsets) -> Content,
        @ViewBuilder topBar: () -> TopBar = { EmptyView() },
        @ViewBuilder bottomBar: () -> BottomBar = { EmptyView() },
        @ViewBuilder snackbarHost: () -> SnackbarHost = { EmptyView() },
        @ViewBuilder floatingActionButton: () -> FloatingActionButton = { EmptyView() }
    ) {
        self.floatingActionButtonPosition = floatingActionButtonPosition
        self.containerColor = containerColor
        self.contentColor = contentColor
        self.content = content
        self.topBar = topBar()
        self.bottomBar = bottomBar()
        self.snackbarHost = snackbarHost()
        self.floatingActionButton = floatingActionButton()
    }

    public var body: some View {
        let container = containerColor ?? colors.background
        ExpressiveScaffoldLayout(position: floatingActionButtonPosition) {
            slot(.topBar) { topBar }
            slot(.snackbar) {
                // The padding that Compose's `Snackbar` brings with it.
                snackbarHost.padding(12)
            }
            .zIndex(1)
            slot(.bottomBar) { bottomBar }.zIndex(2)
            slot(.floatingActionButton) { floatingActionButton.buttonStyle(.expressiveFAB) }.zIndex(3)
        }
        .background {
            GeometryReader { proxy in
                Color.clear.preference(
                    key: ExpressiveScaffoldBars.self, value: ExpressiveScaffoldBars(insets: proxy.safeAreaInsets)
                )
            }
            .accessibilityHidden(true)
        }
        // The keyboard comes up over the bars. Only the content makes way for it.
        .ignoresSafeArea(.keyboard)
        // The bars are laid out by the time this is asked for, in the same pass, so the content never
        // appears where it does not belong.
        .backgroundPreferenceValue(ExpressiveScaffoldBars.self) { bars in
            GeometryReader { proxy in
                content(bars.padding(in: proxy))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    // It is all in the padding.
                    .ignoresSafeArea(.container)
                    .accessibilityElement(children: .contain)
                    .accessibilitySortPriority(ExpressiveScaffoldSlot.contentPriority)
            }
        }
        .accessibilityElement(children: .contain)
        .expressiveContentColor(contentColor ?? colors.contentColor(for: container) ?? surrounding)
        .background { colors.tinted(container, at: tonalElevation).ignoresSafeArea() }
    }

    /// One view for each part, whatever is in it, and also if there is nothing in it.
    private func slot(_ slot: ExpressiveScaffoldSlot, @ViewBuilder _ content: () -> some View) -> some View {
        ZStack(alignment: .topLeading) { content() }
            .anchorPreference(key: ExpressiveScaffoldBars.self, value: .bounds) {
                ExpressiveScaffoldBars(bounds: [slot: $0])
            }
            .accessibilityElement(children: .contain)
            .accessibilitySortPriority(slot.priority)
            .layoutValue(key: ExpressiveScaffoldSlot.Key.self, value: slot)
    }
}

public extension View {
    /// Insets a `List`, or any scroll view, by what an ``ExpressiveScaffold`` covers of it. What scrolls
    /// still passes under the bars.
    func expressiveContentPadding(_ padding: EdgeInsets) -> some View {
        safeAreaInset(edge: .top, spacing: 0) { Color.clear.frame(height: padding.top) }
            .safeAreaInset(edge: .bottom, spacing: 0) { Color.clear.frame(height: padding.bottom) }
            .safeAreaInset(edge: .leading, spacing: 0) { Color.clear.frame(width: padding.leading) }
            .safeAreaInset(edge: .trailing, spacing: 0) { Color.clear.frame(width: padding.trailing) }
    }
}

enum ExpressiveScaffoldSlot: Hashable {
    case topBar, bottomBar, snackbar, floatingActionButton

    struct Key: LayoutValueKey {
        static let defaultValue: ExpressiveScaffoldSlot? = nil
    }

    /// Compose places the parts in this order so that they are read in it: the top bar, the content, the
    /// snackbar, the floating action button, the bottom bar.
    var priority: Double {
        switch self {
        case .topBar: return 5
        case .snackbar: return 3
        case .floatingActionButton: return 2
        case .bottomBar: return 1
        }
    }
    static let contentPriority: Double = 4
}

/// What the bars and the safe area take of the screen.
private struct ExpressiveScaffoldBars: PreferenceKey {
    static let defaultValue = ExpressiveScaffoldBars()

    var bounds: [ExpressiveScaffoldSlot: Anchor<CGRect>] = [:]
    /// The safe area without the keyboard.
    var insets: EdgeInsets?

    static func reduce(value: inout ExpressiveScaffoldBars, nextValue: () -> ExpressiveScaffoldBars) {
        let next = nextValue()
        value.bounds.merge(next.bounds) { $1 }
        value.insets = value.insets ?? next.insets
    }

    /// A bar takes up the safe area next to it as well.
    func padding(in proxy: GeometryProxy) -> EdgeInsets {
        var padding = insets ?? EdgeInsets()
        padding.top += bounds[.topBar].map { proxy[$0].height } ?? 0
        padding.bottom += bounds[.bottomBar].map { proxy[$0].height } ?? 0
        return padding
    }
}

/// Where the parts of a scaffold go, within the safe area. The arithmetic of `ScaffoldLayout`, where the
/// bars have the safe area in them. Here they paint over it instead, so it does not come into this.
struct ExpressiveScaffoldGeometry: Equatable {
    /// `FabSpacing`.
    static let spacing: CGFloat = 16

    var size: CGSize
    var position: ExpressiveFABPosition = .end
    var bottomBar = CGSize.zero
    var floatingActionButton = CGSize.zero
    var snackbar = CGSize.zero

    private var hasButton: Bool { floatingActionButton.width > 0 && floatingActionButton.height > 0 }

    /// How far the top of the button is from the bottom. Nil without one.
    private var buttonTop: CGFloat? {
        guard hasButton else { return nil }
        let bar = position == .endOverlay ? 0 : bottomBar.height
        return bar + floatingActionButton.height + Self.spacing
    }

    var bottomBarOrigin: CGPoint { CGPoint(x: 0, y: size.height - bottomBar.height) }

    var floatingActionButtonOrigin: CGPoint {
        let x: CGFloat
        switch position {
        case .start: x = Self.spacing
        case .center: x = (size.width - floatingActionButton.width) / 2
        case .end, .endOverlay: x = size.width - Self.spacing - floatingActionButton.width
        }
        return CGPoint(x: x, y: size.height - (buttonTop ?? 0))
    }

    /// Above the button, or the bar if there is none.
    var snackbarOrigin: CGPoint {
        CGPoint(
            x: (size.width - snackbar.width) / 2,
            y: size.height - snackbar.height - (buttonTop ?? bottomBar.height)
        )
    }
}

private struct ExpressiveScaffoldLayout: Layout {
    let position: ExpressiveFABPosition

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: CGSize(width: 320, height: 480))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let offer = ProposedViewSize(bounds.size)
        func size(_ slot: ExpressiveScaffoldSlot) -> CGSize {
            subviews.first { $0[ExpressiveScaffoldSlot.Key.self] == slot }?.sizeThatFits(offer) ?? .zero
        }
        let geometry = ExpressiveScaffoldGeometry(
            size: bounds.size, position: position, bottomBar: size(.bottomBar),
            floatingActionButton: size(.floatingActionButton), snackbar: size(.snackbar)
        )
        for subview in subviews {
            let origin: CGPoint
            switch subview[ExpressiveScaffoldSlot.Key.self] {
            case .bottomBar: origin = geometry.bottomBarOrigin
            case .floatingActionButton: origin = geometry.floatingActionButtonOrigin
            case .snackbar: origin = geometry.snackbarOrigin
            case .topBar, nil: origin = .zero
            }
            subview.place(at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y), proposal: offer)
        }
    }
}
