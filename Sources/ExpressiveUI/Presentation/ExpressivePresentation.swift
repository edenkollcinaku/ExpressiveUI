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
    /// Whether it was last told to come or to go in a transaction that `disablesAnimations`.
    var isImmediate = false
    /// The part of the window the content covers. Only a pass-through layer needs it: it is how the
    /// window knows which touches are its own.
    var contentFrame: CGRect = .zero
}

private struct ExpressivePresentationVisibleKey: EnvironmentKey {
    static let defaultValue = true
}

private struct ExpressivePresentationImmediateKey: EnvironmentKey {
    static let defaultValue = false
}

private struct ExpressivePresentationAnchorKey: EnvironmentKey {
    static let defaultValue = CGRect.zero
}

private struct ExpressivePresentationDismissKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

private struct ExpressiveLayerHasEnvironmentKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Whether the layer this view was presented in is on screen, as opposed to arriving or leaving.
    /// True where nothing presented it, so a dialog drawn inline is simply there.
    var expressivePresentationIsVisible: Bool {
        get { self[ExpressivePresentationVisibleKey.self] }
        set { self[ExpressivePresentationVisibleKey.self] = newValue }
    }

    /// Whether the page asked for this change of ``expressivePresentationIsVisible`` without an
    /// animation, for content that can be shown and hidden at once.
    var expressivePresentationIsImmediate: Bool {
        get { self[ExpressivePresentationImmediateKey.self] }
        set { self[ExpressivePresentationImmediateKey.self] = newValue }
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

    /// Whether the environment around the inner view of a layer has reached what is in it.
    fileprivate var expressiveLayerHasEnvironment: Bool {
        get { self[ExpressiveLayerHasEnvironmentKey.self] }
        set { self[ExpressiveLayerHasEnvironmentKey.self] = newValue }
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
    /// - Parameters:
    ///   - staysEnabled: Whether the layer is enabled even while the view that presents it is not, for
    ///     one that covers the way back. What is to be disabled in it is then for the layer to say.
    ///   - onDismissRequest: The Escape key, or VoiceOver's two-finger scrub — what the back gesture
    ///     is on Android. Defaults to setting the binding false.
    ///   - onOutsidePress: For a pass-through layer, a finger or a click landing anywhere it does not
    ///     cover. The page gets the touch all the same.
    func expressivePresentation<Layer: View>(
        isPresented: Binding<Bool>,
        style: ExpressivePresentationStyle = .modal,
        exitDuration: TimeInterval,
        staysEnabled: Bool = false,
        onDismissRequest: (() -> Void)? = nil,
        onOutsidePress: (() -> Void)? = nil,
        @ViewBuilder layer: () -> Layer
    ) -> some View {
        let layer = layer()
        return background(
            GeometryReader { proxy in
                // A platform view hears about its size and not about where it went, which is all that
                // changes when the page scrolls or the phone is turned. Reading the frame here is what
                // brings the presenter up to date then, and only while it matters.
                let frame = isPresented.wrappedValue ? proxy.frame(in: .global) : .zero
                ExpressiveOnScreen {
                    ExpressivePresenter(
                        isPresented: isPresented.wrappedValue,
                        frame: frame,
                        style: style,
                        exitDuration: exitDuration,
                        staysEnabled: staysEnabled,
                        onDismissRequest: onDismissRequest ?? { isPresented.wrappedValue = false },
                        onOutsidePress: onOutsidePress,
                        layer: layer
                    )
                }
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
    let change: ExpressiveAnimatedChange
    let dismiss: () -> Void
    let layer: Layer

    var body: some View {
        layer
            .animation(change.animation, value: change.count)
            .onPreferenceChange(ExpressivePopupFrameKey.self) { [state] frame in
                state.contentFrame = frame
            }
            .environment(\.expressivePresentationIsVisible, state.isVisible)
            .environment(\.expressivePresentationIsImmediate, state.isImmediate)
            .environment(\.expressivePresentationAnchor, state.anchor)
            .environment(\.expressivePresentationDismiss, dismiss)
            // A dialog that a button of a group opens is not in the group, nor in the button.
            .environment(\.expressiveButtonGroupCell, nil)
            .environment(\.expressiveIsReadAsOne, false)
            // Said again on its own: under an environment copied whole from another view tree, a
            // disabled button on the Mac still acts on a click.
            .environment(\.isEnabled, environment.isEnabled)
            .expressiveEnvironment(of: environment)
    }
}

/// The last change to a layer that the page made with an animation. The layer is in a view tree of
/// its own, and a hosting view that is given something new to show does not animate towards it,
/// whatever `withAnimation` it came out of. So the layer is told, and does it itself.
struct ExpressiveAnimatedChange {
    private(set) var animation: Animation?
    private(set) var count = 0

    mutating func note(_ transaction: Transaction) {
        guard let animation = transaction.animation, !transaction.disablesAnimations else { return }
        self.animation = animation
        count += 1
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
    /// From when the layer is asked for until it has left.
    private var isUp: Bool { wantsPresentation || window != nil }
    /// How many more times to look where the anchor is.
    private var readsLeft = 0
    private var latest: (() -> AnyView)?
    private var style = ExpressivePresentationStyle.modal
    private var change = ExpressiveAnimatedChange()
    private var onDismissRequest: () -> Void = {}
    private var onOutsidePress: (() -> Void)?

    func update<Layer: View>(
        isPresented: Bool,
        style: ExpressivePresentationStyle,
        exitDuration: TimeInterval,
        environment: EnvironmentValues,
        staysEnabled: Bool = false,
        transaction: Transaction,
        onDismissRequest: @escaping () -> Void,
        onOutsidePress: (() -> Void)?,
        layer: Layer,
        anchor: ExpressiveAnchorView
    ) {
        change.note(transaction)
        // In the layer's own copy. Set on the page, with `environment(_:_:)` around the presenting view,
        // it has buttons on iOS act in the layer that are disabled there.
        var environment = environment
        if staysEnabled { environment.isEnabled = true }
        // A tooltip that is tabbed into takes the keyboard from then on.
        if style != self.style { window?.setStyle(style) }
        self.style = style
        self.onDismissRequest = onDismissRequest
        self.onOutsidePress = onOutsidePress
        latest = { [state, change] in
            AnyView(
                ExpressivePresentedLayer(
                    state: state, environment: environment, style: style, change: change,
                    dismiss: onDismissRequest, layer: layer
                )
            )
        }

        if isPresented != wantsPresentation { state.isImmediate = transaction.disablesAnimations }
        if isPresented {
            removal?.cancel()
            removal = nil
            if let window {
                window.setContent(latest!())
                if !state.isVisible { show() }
            } else if !wantsPresentation {
                wantsPresentation = true
                presentAfterUpdate(from: anchor)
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

    /// Reads where the anchor is until it has been still for half a second. The view is moved after the
    /// update that says it will be, and when the phone is turned or the page animates it is moved a
    /// frame at a time, with nothing to say that it has arrived.
    ///
    /// Also while the layer leaves: what closes a page is often what moves the thing it goes back to.
    func follow(_ anchor: ExpressiveAnchorView) {
        guard isUp else { return }
        let isFollowing = readsLeft > 0
        readsLeft = 30
        if !isFollowing { DispatchQueue.main.async { [weak self, weak anchor] in self?.read(anchor) } }
    }

    private func read(_ anchor: ExpressiveAnchorView?) {
        guard let anchor, anchor.window != nil, isUp else { return readsLeft = 0 }
        let frame = anchor.frameInWindow
        readsLeft = state.anchor == frame ? readsLeft - 1 : 30
        anchorMoved(to: frame)
        guard readsLeft > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1 / 60) { [weak self, weak anchor] in self?.read(anchor) }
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

    /// The page the layer goes over is in a window now. It can have been asked for long before, by a
    /// page that is kept ready off the screen or an app that is slow to start.
    func anchorEnteredWindow(_ anchor: ExpressiveAnchorView) {
        presentAfterUpdate(from: anchor)
    }

    /// A turn later, because this is asked for in the middle of an update of the page, and a hosting
    /// view made there takes itself for a part of what is being updated. In a layer opened from a row
    /// of a `List`, the plain buttons left their taps to the row, as a row's own do, and were dead. The
    /// layer's keyboard shortcuts were registered with the page.
    private func presentAfterUpdate(from anchor: ExpressiveAnchorView) {
        DispatchQueue.main.async { [weak self, weak anchor] in
            guard let anchor else { return }
            self?.present(from: anchor, attemptsLeft: 60)
        }
    }

    /// The layer needs a window to go over, and a view that is presented from the start asks before
    /// it has one. So this tries again rather than losing the request.
    private func present(from anchor: ExpressiveAnchorView, attemptsLeft: Int) {
        guard wantsPresentation, window == nil, let latest else { return }
        state.anchor = anchor.frameInWindow
        if let window = ExpressiveLayerWindow(
            over: anchor, style: style, state: state, content: latest(),
            onDismissRequest: { [weak self] in self?.onDismissRequest() },
            onOutsidePress: { [weak self] in self?.outsidePress() }
        ) {
            self.window = window
            show()
        } else if attemptsLeft > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self, weak anchor] in
                guard let anchor else { return }
                self?.present(from: anchor, attemptsLeft: attemptsLeft - 1)
            }
        }
    }

    /// Told of in the middle of hit testing, which is no place to change a view.
    private func outsidePress() {
        guard onOutsidePress != nil, removal == nil else { return }
        DispatchQueue.main.async { [weak self] in self?.onOutsidePress?() }
    }

    /// One turn later than the content, so that there is a first frame to animate from.
    private func show() {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.wantsPresentation || self.window != nil, self.removal == nil else { return }
            // A turn is not always a frame: two of them can go by before anything is laid out.
            self.window?.layOut()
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
    let staysEnabled: Bool
    let onDismissRequest: () -> Void
    let onOutsidePress: (() -> Void)?
    let layer: Layer

    func makeCoordinator() -> ExpressivePresentationController { ExpressivePresentationController() }

    func makeUIView(context: Context) -> ExpressiveAnchorView {
        let view = ExpressiveAnchorView()
        view.onMove = { [weak controller = context.coordinator] in controller?.anchorMoved(to: $0) }
        view.onEnterWindow = { [weak controller = context.coordinator] in controller?.anchorEnteredWindow($0) }
        return view
    }

    func updateUIView(_ view: ExpressiveAnchorView, context: Context) {
        context.coordinator.update(
            isPresented: isPresented, style: style, exitDuration: exitDuration,
            environment: context.environment, staysEnabled: staysEnabled, transaction: context.transaction,
            onDismissRequest: onDismissRequest, onOutsidePress: onOutsidePress,
            layer: layer, anchor: view
        )
        context.coordinator.follow(view)
    }

    static func dismantleUIView(_ view: ExpressiveAnchorView, coordinator: ExpressivePresentationController) {
        coordinator.tearDown()
    }
}

extension View {
    /// Shows this in a hosting view of its own, inside the one of the layer's window.
    ///
    /// An environment that is copied whole has things in it that SwiftUI keeps there for itself, and where
    /// to look for the focus is one: nothing in a layer but a text field could have the keyboard. A hosting
    /// view inside another is handed the environment around it, and sees to the focus itself.
    fileprivate func expressiveEnvironment(of page: EnvironmentValues) -> some View {
        ExpressiveInnerLayer(content: AnyView(modifier(ExpressiveInnerEnvironment(page: page))))
            .ignoresSafeArea()
            .environment(\.expressiveLayerHasEnvironment, true)
            .environment(\.self, page)
    }
}

private struct ExpressiveInnerLayer: UIViewControllerRepresentable {
    let content: AnyView

    func makeUIViewController(context: Context) -> UIHostingController<AnyView> {
        let host = UIHostingController(rootView: content)
        host.view.backgroundColor = .clear
        return host
    }

    func updateUIViewController(_ host: UIHostingController<AnyView>, context: Context) { host.rootView = content }
}

/// Copies the page's environment after all, where a hosting view was not handed the one around it.
private struct ExpressiveInnerEnvironment: ViewModifier {
    @Environment(\.expressiveLayerHasEnvironment) private var isHere

    let page: EnvironmentValues

    func body(content: Content) -> some View {
        if isHere { content } else { content.environment(\.self, page) }
    }
}

/// Fills the presenting view, so its frame is the anchor's.
final class ExpressiveAnchorView: UIView {
    var onMove: ((CGRect) -> Void)?
    var onEnterWindow: ((ExpressiveAnchorView) -> Void)?

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    var frameInWindow: CGRect { convert(bounds, to: nil) }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { onEnterWindow?(self) }
    }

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
    private weak var state: ExpressivePresentationState?
    private var takesFocus = false

    init?(
        over anchor: ExpressiveAnchorView,
        style: ExpressivePresentationStyle,
        state: ExpressivePresentationState,
        content: AnyView,
        onDismissRequest: @escaping () -> Void,
        onOutsidePress: @escaping () -> Void
    ) {
        guard let presenter = anchor.window, let scene = presenter.windowScene else { return nil }
        self.presenter = presenter
        self.state = state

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
        window.onOutsidePress = onOutsidePress
        setStyle(style)
    }

    func setStyle(_ style: ExpressivePresentationStyle) {
        switch style {
        case .modal:
            takesFocus = true
            window.accepts = nil
            window.accessibilityViewIsModal = true
            window.makeKeyAndVisible()
            host.becomeFirstResponder()
            // Nothing tells VoiceOver that a window has come over the one it was reading. This is what
            // takes it to the first thing in the new one, as presenting a view controller would.
            UIAccessibility.post(notification: .screenChanged, argument: host.view)
        case let .passthrough(isInteractive):
            if takesFocus { giveKeyboardBack() }
            takesFocus = false
            // Over a modal layer VoiceOver would otherwise not see this one at all.
            window.accessibilityViewIsModal = isInteractive && presenter?.accessibilityViewIsModal ?? false
            window.accepts = { [weak state] in isInteractive && state?.contentFrame.contains($0) ?? false }
            window.isHidden = false
        }
    }

    func setContent(_ content: AnyView) {
        host.rootView = content
    }

    func layOut() {
        host.view.layoutIfNeeded()
        // A layer that takes the focus takes the keyboard down with it.
        guard !takesFocus else { return }
        host.makeRoomForKeyboard()
        host.view.layoutIfNeeded()
    }

    /// A layer that no longer stands between the page and the reader has nothing to type in either.
    private func giveKeyboardBack() {
        window.endEditing(true)
        if window.isKeyWindow { presenter?.makeKey() }
    }

    func close() {
        let hadKeyboard = window.isKeyWindow
        host.dismiss(animated: false)
        window.isHidden = true
        window.rootViewController = nil
        if hadKeyboard { presenter?.makeKey() }
        if takesFocus { UIAccessibility.post(notification: .screenChanged, argument: nil) }
    }

    private final class LayerWindow: UIWindow {
        /// Nil for a window that wants every touch.
        var accepts: ((CGPoint) -> Bool)?
        var onOutsidePress: () -> Void = {}

        override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
            if let accepts, !accepts(point) {
                // The windows are asked from the top down, so this one hears of every touch first.
                if event?.type == .touches { onOutsidePress() }
                return nil
            }
            return super.hitTest(point, with: event)
        }
    }
}

/// Something open in a layer that Escape closes before the layer.
@MainActor
protocol ExpressiveEscapable: AnyObject {
    func escape()
}

final class ExpressiveLayerHost: UIHostingController<AnyView> {
    var onDismissRequest: () -> Void = {}
    weak var escapable: ExpressiveEscapable?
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
        // The layer's own shortcuts come first, so that Escape can be the Cancel button's.
        return escapable == nil ? (super.keyCommands ?? []) + [escape] : [escape] + (super.keyCommands ?? [])
    }

    override var canBecomeFirstResponder: Bool { true }

    override func accessibilityPerformEscape() -> Bool {
        onDismissRequest()
        return true
    }

    @objc private func requestDismissal() { escapable.map { $0.escape() } ?? onDismissRequest() }

    // MARK: The keyboard

    private var hasSeenKeyboardMove = false

    override func viewDidLoad() {
        super.viewDidLoad()
        NotificationCenter.default.addObserver(
            self, selector: #selector(keyboardMoves), name: UIResponder.keyboardWillChangeFrameNotification, object: nil
        )
    }

    /// A hosting view hears of the keyboard when it moves, and until then takes the bottom of the window to be
    /// free. This is for a keyboard that was up before the layer was there.
    func makeRoomForKeyboard() {
        guard !hasSeenKeyboardMove else { return }
        let bottom = view.safeAreaInsets.bottom - additionalSafeAreaInsets.bottom
        additionalSafeAreaInsets.bottom = max(view.bounds.maxY - view.keyboardLayoutGuide.layoutFrame.minY - bottom, 0)
    }

    @objc private func keyboardMoves() {
        hasSeenKeyboardMove = true
        additionalSafeAreaInsets.bottom = 0
    }
}
#else
import AppKit

private struct ExpressivePresenter<Layer: View>: NSViewRepresentable {
    let isPresented: Bool
    let frame: CGRect
    let style: ExpressivePresentationStyle
    let exitDuration: TimeInterval
    let staysEnabled: Bool
    let onDismissRequest: () -> Void
    let onOutsidePress: (() -> Void)?
    let layer: Layer

    func makeCoordinator() -> ExpressivePresentationController { ExpressivePresentationController() }

    func makeNSView(context: Context) -> ExpressiveAnchorView {
        let view = ExpressiveAnchorView()
        view.onMove = { [weak controller = context.coordinator] in controller?.anchorMoved(to: $0) }
        view.onEnterWindow = { [weak controller = context.coordinator] in controller?.anchorEnteredWindow($0) }
        return view
    }

    func updateNSView(_ view: ExpressiveAnchorView, context: Context) {
        context.coordinator.update(
            isPresented: isPresented, style: style, exitDuration: exitDuration,
            environment: context.environment, staysEnabled: staysEnabled, transaction: context.transaction,
            onDismissRequest: onDismissRequest, onOutsidePress: onOutsidePress,
            layer: layer, anchor: view
        )
        context.coordinator.follow(view)
    }

    static func dismantleNSView(_ view: ExpressiveAnchorView, coordinator: ExpressivePresentationController) {
        coordinator.tearDown()
    }
}

extension View {
    fileprivate func expressiveEnvironment(of page: EnvironmentValues) -> some View { environment(\.self, page) }
}

/// Fills the presenting view, so its frame is the anchor's.
final class ExpressiveAnchorView: NSView {
    var onMove: ((CGRect) -> Void)?
    var onEnterWindow: ((ExpressiveAnchorView) -> Void)?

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

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil { onEnterWindow?(self) }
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
    private let host: Host
    private weak var parent: NSWindow?
    private weak var state: ExpressivePresentationState?
    private var observers: [NSObjectProtocol] = []
    private var pressMonitor: Any?

    init?(
        over anchor: ExpressiveAnchorView,
        style: ExpressivePresentationStyle,
        state: ExpressivePresentationState,
        content: AnyView,
        onDismissRequest: @escaping () -> Void,
        onOutsidePress: @escaping () -> Void
    ) {
        guard let parent = anchor.window, let contentView = parent.contentView else { return nil }
        self.parent = parent
        self.state = state
        host = Host(rootView: content)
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
        parent.addChildWindow(panel, ordered: .above)
        setStyle(style)
        pressMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            MainActor.assumeIsolated {
                guard let self, !self.panel.takesKeyboard, self.isOutside(event) else { return }
                onOutsidePress()
            }
            return event
        }
        observers.append(
            NotificationCenter.default.addObserver(
                forName: NSWindow.didResizeNotification, object: parent, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.follow() }
            }
        )
    }

    func setStyle(_ style: ExpressivePresentationStyle) {
        switch style {
        case .modal:
            panel.takesKeyboard = true
            panel.ignoresMouseEvents = false
            panel.makeKey()
        case let .passthrough(isInteractive):
            panel.takesKeyboard = false
            if panel.isKeyWindow { parent?.makeKey() }
            // Left alone, a panel lets clicks through wherever it is transparent. Told not to ignore
            // them, it takes them there as well.
            if !isInteractive { panel.ignoresMouseEvents = true }
        }
    }

    /// Whether the press missed what the panel shows, and anything opened from it. In the panel's own
    /// coordinates, from the top.
    private func isOutside(_ event: NSEvent) -> Bool {
        if let parent = event.window?.parent, sequence(first: parent, next: \.parent).contains(panel) { return false }
        let point = event.window.map { $0.convertPoint(toScreen: event.locationInWindow) } ?? event.locationInWindow
        let local = panel.convertPoint(fromScreen: point)
        return !(state?.contentFrame.contains(CGPoint(x: local.x, y: panel.frame.height - local.y)) ?? false)
    }

    private func follow() {
        guard let parent, let contentView = parent.contentView else { return }
        panel.setFrame(parent.convertToScreen(contentView.convert(contentView.bounds, to: nil)), display: true)
    }

    func setContent(_ content: AnyView) {
        host.rootView = content
    }

    func layOut() {
        host.layoutSubtreeIfNeeded()
    }

    func close() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        pressMonitor.map(NSEvent.removeMonitor)
        pressMonitor = nil
        let hadKeyboard = panel.isKeyWindow
        parent?.removeChildWindow(panel)
        panel.orderOut(nil)
        if hadKeyboard { parent?.makeKey() }
    }

    /// A pass-through panel never has the keyboard, and a view in a window without it is not given
    /// the click that would have brought the window forward unless it says it wants it.
    private final class Host: NSHostingView<AnyView> {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    private final class Panel: NSPanel {
        var takesKeyboard = false
        var onDismissRequest: () -> Void = {}

        override var canBecomeKey: Bool { takesKeyboard }
        override func cancelOperation(_ sender: Any?) { onDismissRequest() }
    }
}
#endif
