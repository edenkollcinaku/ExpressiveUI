import SwiftUI

/// What the drawer and the page behind it say to VoiceOver. The defaults are Compose's own strings.
public struct ExpressiveDrawerLabels {
    /// The drawer itself.
    public var drawer: LocalizedStringKey
    /// The dimmed page behind a modal drawer, which closes it.
    public var scrim: LocalizedStringKey

    public init(drawer: LocalizedStringKey = "Navigation menu", scrim: LocalizedStringKey = "Close navigation menu") {
        self.drawer = drawer
        self.scrim = scrim
    }
}

/// A drawer that slides over the page and dims it. Compose's `ModalNavigationDrawer`.
///
/// ```swift
/// @StateObject private var drawer = ExpressiveDrawerState()
///
/// ExpressiveModalNavigationDrawer(state: drawer) {
///     InboxScreen(onMenu: { Task { await drawer.open() } })
/// } drawer: {
///     ExpressiveDrawerSheet {
///         ForEach(mailboxes) { mailbox in
///             ExpressiveNavigationDrawerItem(mailbox.title, systemImage: mailbox.symbol, isSelected: mailbox == current) {
///                 current = mailbox
///                 Task { await drawer.close() }
///             }
///             .padding(.horizontal, 12)
///         }
///     }
/// }
/// ```
///
/// A drag to the trailing side anywhere on the page opens it, and one back closes it. Put it around
/// the whole screen, bars included, because it covers what is inside it and nothing else.
public struct ExpressiveModalNavigationDrawer<Content: View, Drawer: View>: View {
    @ObservedObject private var state: ExpressiveDrawerState
    private let gesturesEnabled: Bool
    private let scrimColor: Color?
    private let labels: ExpressiveDrawerLabels
    private let content: Content
    private let drawer: Drawer

    /// - Parameters:
    ///   - gesturesEnabled: Whether the drawer can be dragged and closed by a tap on the page.
    ///   - scrimColor: What the page is covered with, opacity included. Defaults to `scrim` at 32%.
    ///   - content: The page.
    ///   - drawer: Usually an ``ExpressiveDrawerSheet``.
    public init(
        state: ExpressiveDrawerState,
        gesturesEnabled: Bool = true,
        scrimColor: Color? = nil,
        labels: ExpressiveDrawerLabels = ExpressiveDrawerLabels(),
        @ViewBuilder content: () -> Content,
        @ViewBuilder drawer: () -> Drawer
    ) {
        self.state = state
        self.gesturesEnabled = gesturesEnabled
        self.scrimColor = scrimColor
        self.labels = labels
        self.content = content()
        self.drawer = drawer()
    }

    public var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay {
                ExpressiveModalPanel(
                    state: state, edge: .leading, scrimColor: scrimColor, labels: labels,
                    closesOnScrimTap: gesturesEnabled, panel: drawer.environment(\.expressiveDrawerKind, .modal)
                )
            }
            .modifier(ExpressiveDrawerDrag(state: state, edge: .leading, isEnabled: gesturesEnabled))
    }
}

/// A drawer that pushes the page aside when it opens. Compose's `DismissibleNavigationDrawer`.
///
/// For a tablet, where there is room for the two and the drawer is not always wanted. The page keeps
/// its width and slides partly off the screen.
public struct ExpressiveDismissibleNavigationDrawer<Content: View, Drawer: View>: View {
    @ObservedObject private var state: ExpressiveDrawerState
    @State private var width: CGFloat = 0
    private let gesturesEnabled: Bool
    private let labels: ExpressiveDrawerLabels
    private let content: Content
    private let drawer: Drawer

    /// - Parameters:
    ///   - gesturesEnabled: Whether the drawer can be dragged.
    ///   - content: The page.
    ///   - drawer: Usually an ``ExpressiveDrawerSheet``.
    public init(
        state: ExpressiveDrawerState,
        gesturesEnabled: Bool = true,
        labels: ExpressiveDrawerLabels = ExpressiveDrawerLabels(),
        @ViewBuilder content: () -> Content,
        @ViewBuilder drawer: () -> Drawer
    ) {
        self.state = state
        self.gesturesEnabled = gesturesEnabled
        self.labels = labels
        self.content = content()
        self.drawer = drawer()
    }

    public var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .modifier(ExpressivePanelOffset(position: state.position, edge: .leading, rest: width))
            .overlay {
                ExpressivePanel(
                    state: state, edge: .leading, label: labels.drawer, isModal: false, width: $width, panel: drawer
                )
            }
            .modifier(ExpressiveDrawerDrag(state: state, edge: .leading, isEnabled: gesturesEnabled))
    }
}

/// A drawer that is always there, with the page beside it. Compose's `PermanentNavigationDrawer`.
public struct ExpressivePermanentNavigationDrawer<Content: View, Drawer: View>: View {
    private let labels: ExpressiveDrawerLabels
    private let content: Content
    private let drawer: Drawer

    /// - Parameters:
    ///   - content: The page.
    ///   - drawer: Usually an ``ExpressiveDrawerSheet``. Give it a `frame(width:)` for one narrower
    ///     than 360pt.
    public init(
        labels: ExpressiveDrawerLabels = ExpressiveDrawerLabels(),
        @ViewBuilder content: () -> Content,
        @ViewBuilder drawer: () -> Drawer
    ) {
        self.labels = labels
        self.content = content()
        self.drawer = drawer()
    }

    public var body: some View {
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
            HStack(spacing: 0) {
                drawer
                    .environment(\.expressivePanelInsets, EdgeInsets(top: insets.top, leading: insets.leading, bottom: insets.bottom, trailing: 0))
                    .frame(height: proxy.size.height + insets.top + insets.bottom)
                    .padding(EdgeInsets(top: -insets.top, leading: -insets.leading, bottom: -insets.bottom, trailing: 0))
                    .layoutPriority(1)
                    .expressiveNamedContainer(labels.drawer)
                content.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .ignoresSafeArea(.keyboard)
    }
}

// MARK: - Sheet

/// What the drawer a sheet is in does with the page.
enum ExpressiveDrawerKind {
    case modal, standard
}

private struct ExpressiveDrawerKindKey: EnvironmentKey {
    static let defaultValue = ExpressiveDrawerKind.standard
}

private struct ExpressivePanelInsetsKey: EnvironmentKey {
    static let defaultValue = EdgeInsets()
}

private struct ExpressivePanelPositionKey: EnvironmentKey {
    static let defaultValue: ExpressiveDraggedPosition? = nil
}

extension EnvironmentValues {
    var expressiveDrawerKind: ExpressiveDrawerKind {
        get { self[ExpressiveDrawerKindKey.self] }
        set { self[ExpressiveDrawerKindKey.self] = newValue }
    }

    /// The safe area a panel is drawn over and has to keep its content clear of.
    var expressivePanelInsets: EdgeInsets {
        get { self[ExpressivePanelInsetsKey.self] }
        set { self[ExpressivePanelInsetsKey.self] = newValue }
    }

    /// Where the drawer or side sheet around this view is.
    var expressivePanelPosition: ExpressiveDraggedPosition? {
        get { self[ExpressivePanelPositionKey.self] }
        set { self[ExpressivePanelPositionKey.self] = newValue }
    }
}

/// The surface of a navigation drawer. Compose's `ModalDrawerSheet`, `DismissibleDrawerSheet` and
/// `PermanentDrawerSheet`, which are one thing with two sets of defaults: the drawer it is put in says
/// which.
///
/// It is 360pt wide, or as wide as the screen if that is less, and never under 240pt.
public struct ExpressiveDrawerSheet<Content: View>: View {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.expressiveContentColor) private var surrounding
    @Environment(\.expressiveCorners) private var corners
    @Environment(\.expressiveDrawerKind) private var kind
    @Environment(\.expressivePanelInsets) private var insets
    @Environment(\.expressivePanelPosition) private var position

    /// `MinimumDrawerWidth`.
    static var minimumWidth: CGFloat { 240 }
    /// `NavigationDrawerTokens.ContainerWidth`.
    static var maximumWidth: CGFloat { 360 }

    private let shape: ExpressiveCornerShape?
    private let containerColor: Color?
    private let contentColor: Color?
    private let content: Content

    /// - Parameters:
    ///   - shape: Defaults to the large corner on the trailing side in a modal drawer, and to a
    ///     rectangle in the others.
    ///   - containerColor: Defaults to `surfaceContainerLow` in a modal drawer, and to `surface` in
    ///     the others.
    ///   - contentColor: Defaults to the colour that goes with the container.
    ///   - content: Laid out from the top, against the leading edge.
    public init(
        shape: ExpressiveCornerShape? = nil,
        containerColor: Color? = nil,
        contentColor: Color? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.shape = shape
        self.containerColor = containerColor
        self.contentColor = contentColor
        self.content = content()
    }

    public var body: some View {
        let container = containerColor ?? (kind == .modal ? colors.surfaceContainerLow : colors.surface)
        VStack(alignment: .leading, spacing: 0) { content }
            .expressiveContentColor(contentColor ?? colors.contentColor(for: container) ?? surrounding)
            .padding(insets)
            .frame(minWidth: Self.minimumWidth, maxWidth: Self.maximumWidth, maxHeight: .infinity, alignment: .topLeading)
            .modifier(
                ExpressivePanelContainer(
                    position: position ?? ExpressiveDraggedPosition.still, edge: .leading,
                    shape: shape ?? ExpressiveCornerShape(leading: .none, trailing: kind == .modal ? corners.large : .none),
                    color: container, elevation: .level0
                )
            )
    }
}
