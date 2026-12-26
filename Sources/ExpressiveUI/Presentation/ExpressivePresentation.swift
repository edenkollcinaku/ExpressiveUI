import SwiftUI

/// How a presented layer shares the screen with what is under it.
enum ExpressivePresentationStyle: Equatable {
    /// Takes every touch and the keyboard, as a Compose `Dialog` or a focusable `Popup` does.
    case modal
    /// Takes only the touches that land on it and lets the rest through to the page — a tooltip.
    /// `isInteractive` false lets all of them through.
    case passthrough(isInteractive: Bool)
}

/// What a presented layer knows about its own arrival. Shared by the window that shows it and the
/// content inside, which reads it from the environment.
@MainActor
final class ExpressivePresentationState: ObservableObject {
    /// False on the first frame, true from the next one, and false again while leaving. Content
    /// animates on this, which is what lets each component arrive and leave on its own terms.
    @Published var isVisible = false
    /// The presenting view, in the window's coordinates.
    @Published var anchor: CGRect = .zero
    /// The part of the window the content covers. Only a pass-through layer needs it: it is how the
    /// window knows which touches are its own.
    var contentFrame: CGRect = .zero
}

private struct ExpressivePresentationVisibleKey: EnvironmentKey {
    static let defaultValue = true
}

private struct ExpressivePresentationAnchorKey: EnvironmentKey {
    static let defaultValue = CGRect.zero
}

private struct ExpressivePresentationDismissKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

extension EnvironmentValues {
    /// Whether the layer this view was presented in is on screen, as opposed to arriving or leaving.
    /// True where nothing presented it, so a dialog drawn inline is simply there.
    var expressivePresentationIsVisible: Bool {
        get { self[ExpressivePresentationVisibleKey.self] }
        set { self[ExpressivePresentationVisibleKey.self] = newValue }
    }

    /// The frame of the view that presented this layer, in the layer's own global coordinates.
    var expressivePresentationAnchor: CGRect {
        get { self[ExpressivePresentationAnchorKey.self] }
        set { self[ExpressivePresentationAnchorKey.self] = newValue }
    }

    /// Asks for the layer to go, by way of the binding that presented it.
    var expressivePresentationDismiss: () -> Void {
        get { self[ExpressivePresentationDismissKey.self] }
        set { self[ExpressivePresentationDismissKey.self] = newValue }
    }
}

extension View {
    /// Presents `layer` over the whole window, above bars, sheets and anything else on screen, with
    /// no chrome and no animation of its own.
    ///
    /// This is the one way anything in the library leaves its place in the layout: a dialog, a modal
    /// sheet, a menu, a tooltip. The layer fills the window, safe areas included as insets, and is
    /// drawn with the presenting view's whole environment. Its content decides how to arrive and
    /// leave by animating on ``SwiftUI/EnvironmentValues/expressivePresentationIsVisible``; the layer
    /// is taken away `exitDuration` seconds after the binding goes false, so that is how long there
    /// is to leave in.
    ///
    /// - Parameter onDismissRequest: The Escape key, or VoiceOver's two-finger scrub — what the back
    ///   gesture is on Android. Defaults to setting the binding false.
    func expressivePresentation<Layer: View>(
        isPresented: Binding<Bool>,
        style: ExpressivePresentationStyle = .modal,
        exitDuration: TimeInterval,
        onDismissRequest: (() -> Void)? = nil,
        @ViewBuilder layer: () -> Layer
    ) -> some View {
        let layer = layer()
        return background(
            GeometryReader { proxy in
                ExpressivePresenter(
                    isPresented: isPresented.wrappedValue,
                    // A platform view hears about its size and not about where it went, which is all
                    // that changes when the page scrolls or the phone is turned. Reading the frame
                    // here is what brings the presenter up to date then, and only while it matters.
                    frame: isPresented.wrappedValue ? proxy.frame(in: .global) : .zero,
                    style: style,
                    exitDuration: exitDuration,
                    onDismissRequest: onDismissRequest ?? { isPresented.wrappedValue = false },
                    layer: layer
                )
            }
            .accessibilityHidden(true)
        )
    }
}

/// The presented content: the layer itself, told about its own arrival.
private struct ExpressivePresentedLayer<Layer: View>: View {
    @ObservedObject var state: ExpressivePresentationState
    let environment: EnvironmentValues
    let style: ExpressivePresentationStyle
    let dismiss: () -> Void
    let layer: Layer

    var body: some View {
        layer
            .onPreferenceChange(ExpressivePopupFrameKey.self) { [state] frame in
                state.contentFrame = frame
            }
            .environment(\.expressivePresentationIsVisible, state.isVisible)
            .environment(\.expressivePresentationAnchor, state.anchor)
            .environment(\.expressivePresentationDismiss, dismiss)
            .environment(\.self, environment)
    }
}

/// Where a popup ended up, reported by ``ExpressivePopupLayer``.
struct ExpressivePopupFrameKey: PreferenceKey {
    static let defaultValue = CGRect.zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let next = nextValue()
        if next != .zero { value = next }
    }
}

/// Shows a layer, keeps it up to date, and takes it away once it has had time to leave. The platform
/// half — which window, and how — is ``ExpressiveLayerWindow``.
@MainActor
final class ExpressivePresentationController {
    /// A new one each time, so that every layer starts from not being there yet.
    private var state = ExpressivePresentationState()
    private var window: ExpressiveLayerWindow?
    private var removal: DispatchWorkItem?
    private var wantsPresentation = false
    private var latest: (() -> AnyView)?
    private var style = ExpressivePresentationStyle.modal
    private var onDismissRequest: () -> Void = {}

    func update<Layer: View>(
        isPresented: Bool,
        style: ExpressivePresentationStyle,
        exitDuration: TimeInterval,
        environment: EnvironmentValues,
        onDismissRequest: @escaping () -> Void,
        layer: Layer,
        anchor: ExpressiveAnchorView
    ) {
        self.style = style
        self.onDismissRequest = onDismissRequest
        latest = { [state] in
            AnyView(
                ExpressivePresentedLayer(
                    state: state, environment: environment, style: style,
                    dismiss: onDismissRequest, layer: layer
                )
            )
        }

        if isPresented {
            removal?.cancel()
            removal = nil
            if let window {
                window.setContent(latest!())
                if !state.isVisible { show() }
            } else if !wantsPresentation {
                wantsPresentation = true
                present(from: anchor, attemptsLeft: 60)
            }
        } else {
            wantsPresentation = false
            guard let window else { return }
            window.setContent(latest!())
            guard removal == nil else { return }
            hide()
            let removal = DispatchWorkItem { [weak self] in self?.tearDown() }
            self.removal = removal
            DispatchQueue.main.asyncAfter(deadline: .now() + exitDuration, execute: removal)
        }
    }

    func anchorMoved(to frame: CGRect) {
        guard state.anchor != frame else { return }
        // Layout is what reports this, and publishing from inside a layout pass is not allowed.
        DispatchQueue.main.async { [state] in state.anchor = frame }
    }

    /// At once, with no exit: the view that presented the layer has gone.
    func tearDown() {
        removal?.cancel()
        removal = nil
        wantsPresentation = false
        window?.close()
        window = nil
        state = ExpressivePresentationState()
    }

    /// The layer needs a window to go over, and a view that is presented from the start asks before
    /// it has one. So this tries again rather than losing the request.
    private func present(from anchor: ExpressiveAnchorView, attemptsLeft: Int) {
        guard wantsPresentation, window == nil, let latest else { return }
        state.anchor = anchor.frameInWindow
        if let window = ExpressiveLayerWindow(
            over: anchor, style: style, state: state, content: latest(),
            onDismissRequest: { [weak self] in self?.onDismissRequest() }
        ) {
            self.window = window
            show()
        } else if attemptsLeft > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self, weak anchor] in
                guard let anchor else { return }
                self?.present(from: anchor, attemptsLeft: attemptsLeft - 1)
            }
        } else {
            wantsPresentation = false
        }
    }

    /// One turn later than the content, so that there is a first frame to animate from.
    private func show() {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.wantsPresentation || self.window != nil, self.removal == nil else { return }
            self.state.isVisible = true
        }
    }

    /// Also a turn later: this is asked for in the middle of a view update, where publishing is not
    /// allowed.
    private func hide() {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.removal != nil else { return }
            self.state.isVisible = false
        }
    }
}

#if canImport(UIKit)
import UIKit

private struct ExpressivePresenter<Layer: View>: UIViewRepresentable {
    let isPresented: Bool
    let frame: CGRect
    let style: ExpressivePresentationStyle
    let exitDuration: TimeInterval
    let onDismissRequest: () -> Void
    let layer: Layer

    func makeCoordinator() -> ExpressivePresentationController { ExpressivePresentationController() }

    func makeUIView(context: Context) -> ExpressiveAnchorView {
        let view = ExpressiveAnchorView()
        view.onMove = { [weak controller = context.coordinator] in controller?.anchorMoved(to: $0) }
        return view
    }

    func updateUIView(_ view: ExpressiveAnchorView, context: Context) {
        context.coordinator.update(
            isPresented: isPresented, style: style, exitDuration: exitDuration,
            environment: context.environment, onDismissRequest: onDismissRequest,
            layer: layer, anchor: view
        )
        // The view itself is moved after this, so its own frame is not the new one yet.
        guard isPresented else { return }
        DispatchQueue.main.async { [weak view, weak controller = context.coordinator] in
            guard let view, view.window != nil else { return }
            controller?.anchorMoved(to: view.frameInWindow)
        }
    }

    static func dismantleUIView(_ view: ExpressiveAnchorView, coordinator: ExpressivePresentationController) {
        coordinator.tearDown()
    }
}

/// Fills the presenting view, so its frame is the anchor's.
final class ExpressiveAnchorView: UIView {
    var onMove: ((CGRect) -> Void)?

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    var frameInWindow: CGRect { convert(bounds, to: nil) }

    override func layoutSubviews() {
        super.layoutSubviews()
        if window != nil { onMove?(frameInWindow) }
    }
}

/// A window of its own over the presenting one, which is what a `Dialog` and a `Popup` are on
/// Android.
///
/// Presenting a view controller instead would be the ordinary way, and it allows one presentation at
/// a time from any one place: a menu item that opens a dialog would have the dialog either wait for
/// the menu to finish leaving or be taken down with it. Windows do not know about each other.
@MainActor
final class ExpressiveLayerWindow {
    private let host: ExpressiveLayerHost
    private let window: LayerWindow
    private weak var presenter: UIWindow?

    init?(
        over anchor: ExpressiveAnchorView,
        style: ExpressivePresentationStyle,
        state: ExpressivePresentationState,
        content: AnyView,
        onDismissRequest: @escaping () -> Void
    ) {
        guard let presenter = anchor.window, let scene = presenter.windowScene else { return nil }
        self.presenter = presenter

        host = ExpressiveLayerHost(rootView: content)
        host.view.backgroundColor = .clear
        host.onDismissRequest = onDismissRequest
        host.presenter = presenter

        window = LayerWindow(windowScene: scene)
        window.windowLevel = presenter.windowLevel + 1
        window.backgroundColor = .clear
        window.rootViewController = host
        // A window takes its appearance from the scene, not from the window under it, so an app that
        // forces one with `preferredColorScheme` would get dialogs in the other.
        window.overrideUserInterfaceStyle = presenter.traitCollection.userInterfaceStyle
        window.tintColor = presenter.tintColor

        switch style {
        case .modal:
            window.accessibilityViewIsModal = true
            window.makeKeyAndVisible()
            host.becomeFirstResponder()
        case let .passthrough(isInteractive):
            window.isUserInteractionEnabled = isInteractive
            window.accepts = { [weak state] in state?.contentFrame.contains($0) ?? false }
            window.isHidden = false
        }
    }

    func setContent(_ content: AnyView) {
        host.rootView = content
    }

    func close() {
        let hadKeyboard = window.isKeyWindow
        host.dismiss(animated: false)
        window.isHidden = true
        window.rootViewController = nil
        if hadKeyboard { presenter?.makeKey() }
    }

    private final class LayerWindow: UIWindow {
        /// Nil for a window that wants every touch.
        var accepts: ((CGPoint) -> Bool)?

        override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
            if let accepts, !accepts(point) { return nil }
            return super.hitTest(point, with: event)
        }
    }
}

final class ExpressiveLayerHost: UIHostingController<AnyView> {
    var onDismissRequest: () -> Void = {}
    weak var presenter: UIWindow?

    /// The page's own choices, so that a dialog arriving does not restyle the status bar over it.
    private var page: UIViewController? {
        var top = presenter?.rootViewController
        while let next = top?.presentedViewController, !next.isBeingDismissed { top = next }
        return top
    }

    override var childForStatusBarStyle: UIViewController? { nil }
    override var childForStatusBarHidden: UIViewController? { nil }
    override var preferredStatusBarStyle: UIStatusBarStyle { page?.preferredStatusBarStyle ?? .default }
    override var prefersStatusBarHidden: Bool { page?.prefersStatusBarHidden ?? false }

    override var keyCommands: [UIKeyCommand]? {
        let escape = UIKeyCommand(input: UIKeyCommand.inputEscape, modifierFlags: [], action: #selector(requestDismissal))
        escape.wantsPriorityOverSystemBehavior = true
        return [escape]
    }

    override var canBecomeFirstResponder: Bool { true }

    override func accessibilityPerformEscape() -> Bool {
        onDismissRequest()
        return true
    }

    @objc private func requestDismissal() { onDismissRequest() }
}
#else
import AppKit

private struct ExpressivePresenter<Layer: View>: NSViewRepresentable {
    let isPresented: Bool
    let frame: CGRect
    let style: ExpressivePresentationStyle
    let exitDuration: TimeInterval
    let onDismissRequest: () -> Void
    let layer: Layer

    func makeCoordinator() -> ExpressivePresentationController { ExpressivePresentationController() }

    func makeNSView(context: Context) -> ExpressiveAnchorView {
        let view = ExpressiveAnchorView()
        view.onMove = { [weak controller = context.coordinator] in controller?.anchorMoved(to: $0) }
        return view
    }

    func updateNSView(_ view: ExpressiveAnchorView, context: Context) {
        context.coordinator.update(
            isPresented: isPresented, style: style, exitDuration: exitDuration,
            environment: context.environment, onDismissRequest: onDismissRequest,
            layer: layer, anchor: view
        )
        // The view itself is moved after this, so its own frame is not the new one yet.
        guard isPresented else { return }
        DispatchQueue.main.async { [weak view, weak controller = context.coordinator] in
            guard let view, view.window != nil else { return }
            controller?.anchorMoved(to: view.frameInWindow)
        }
    }

    static func dismantleNSView(_ view: ExpressiveAnchorView, coordinator: ExpressivePresentationController) {
        coordinator.tearDown()
    }
}

/// Fills the presenting view, so its frame is the anchor's.
final class ExpressiveAnchorView: NSView {
    var onMove: ((CGRect) -> Void)?

    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    /// From the top left of the window's content, which is where the layer's own origin is.
    var frameInWindow: CGRect {
        guard let content = window?.contentView else { return .zero }
        let frame = convert(bounds, to: content)
        return content.isFlipped
            ? frame
            : CGRect(x: frame.minX, y: content.bounds.height - frame.maxY, width: frame.width, height: frame.height)
    }

    override func layout() {
        super.layout()
        if window != nil { onMove?(frameInWindow) }
    }
}

/// A borderless panel laid exactly over the window's content and moving with it.
@MainActor
final class ExpressiveLayerWindow {
    private let panel: Panel
    private let host: NSHostingView<AnyView>
    private weak var parent: NSWindow?
    private var observers: [NSObjectProtocol] = []

    init?(
        over anchor: ExpressiveAnchorView,
        style: ExpressivePresentationStyle,
        state: ExpressivePresentationState,
        content: AnyView,
        onDismissRequest: @escaping () -> Void
    ) {
        guard let parent = anchor.window, let contentView = parent.contentView else { return nil }
        self.parent = parent
        host = NSHostingView(rootView: content)
        panel = Panel(
            contentRect: parent.convertToScreen(contentView.convert(contentView.bounds, to: nil)),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
        )
        panel.onDismissRequest = onDismissRequest
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isReleasedWhenClosed = false
        panel.appearance = parent.effectiveAppearance
        panel.contentView = host
        switch style {
        case .modal: panel.takesKeyboard = true
        case let .passthrough(isInteractive): panel.ignoresMouseEvents = !isInteractive
        }
        parent.addChildWindow(panel, ordered: .above)
        if panel.takesKeyboard { panel.makeKey() }
        observers.append(
            NotificationCenter.default.addObserver(
                forName: NSWindow.didResizeNotification, object: parent, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.follow() }
            }
        )
    }

    private func follow() {
        guard let parent, let contentView = parent.contentView else { return }
        panel.setFrame(parent.convertToScreen(contentView.convert(contentView.bounds, to: nil)), display: true)
    }

    func setContent(_ content: AnyView) {
        host.rootView = content
    }

    func close() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        let hadKeyboard = panel.isKeyWindow
        parent?.removeChildWindow(panel)
        panel.orderOut(nil)
        if hadKeyboard { parent?.makeKey() }
    }

    private final class Panel: NSPanel {
        var takesKeyboard = false
        var onDismissRequest: () -> Void = {}

        override var canBecomeKey: Bool { takesKeyboard }
        override func cancelOperation(_ sender: Any?) { onDismissRequest() }
    }
}
#endif
