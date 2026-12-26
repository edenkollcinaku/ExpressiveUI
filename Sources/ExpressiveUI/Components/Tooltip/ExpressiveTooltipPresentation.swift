import SwiftUI

/// Shows a tooltip over the control it is applied to, and brings it up when the control is held,
/// hovered over or focused. `TooltipBox` over `BasicTooltipBox`: what brings one up and sends it away
/// is ported from `Tooltip.kt` and `internal/BasicTooltip.kt`.
struct ExpressiveTooltipModifier<Tooltip: View>: ViewModifier {
    @StateObject private var ownState: ExpressiveTooltipState

    private let givenState: ExpressiveTooltipState?
    private let position: ExpressiveTooltipPosition
    private let caret: ExpressiveTooltipCaret?
    private let spacing: CGFloat
    private let allowsUserInput: Bool
    private let hasAction: Bool
    private let actionLabel: LocalizedStringKey
    private let paneTitle: LocalizedStringKey
    private let announcement: [Text]
    private let tooltip: (_ dismiss: @escaping () -> Void) -> Tooltip

    /// - Parameter isPersistent: Of the state used when none is given.
    init(
        state: ExpressiveTooltipState?,
        isPersistent: Bool,
        position: ExpressiveTooltipPosition,
        caret: ExpressiveTooltipCaret?,
        spacing: CGFloat,
        allowsUserInput: Bool,
        hasAction: Bool,
        actionLabel: LocalizedStringKey,
        paneTitle: LocalizedStringKey,
        announcement: [Text],
        tooltip: @escaping (_ dismiss: @escaping () -> Void) -> Tooltip
    ) {
        _ownState = StateObject(wrappedValue: ExpressiveTooltipState(isPersistent: isPersistent))
        givenState = state
        self.position = position
        self.caret = caret
        self.spacing = spacing
        self.allowsUserInput = allowsUserInput
        self.hasAction = hasAction
        self.actionLabel = actionLabel
        self.paneTitle = paneTitle
        self.announcement = announcement
        self.tooltip = tooltip
    }

    func body(content: Content) -> some View {
        let state = givenState ?? ownState
        content
            .modifier(
                ExpressiveTooltipTriggers(
                    state: state, isEnabled: allowsUserInput, hasAction: hasAction, actionLabel: actionLabel
                )
            )
            .modifier(
                ExpressiveTooltipPopup(
                    state: state, position: position, caret: caret, spacing: spacing, hasAction: hasAction,
                    paneTitle: paneTitle, announcement: announcement, tooltip: tooltip
                )
            )
    }
}

// MARK: - The popup

private struct ExpressiveTooltipPopup<Tooltip: View>: ViewModifier {
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn
    @ObservedObject var state: ExpressiveTooltipState

    let position: ExpressiveTooltipPosition
    let caret: ExpressiveTooltipCaret?
    let spacing: CGFloat
    let hasAction: Bool
    let paneTitle: LocalizedStringKey
    let announcement: [Text]
    let tooltip: (_ dismiss: @escaping () -> Void) -> Tooltip

    func body(content: Content) -> some View {
        content
            // Only while there is something to show: a screen can have a tooltip on every button it has.
            .background { if state.isVisible { popup } }
            .onDisappear { state.dismiss() }
    }

    private var popup: some View {
        Color.clear.expressivePopup(
            isPresented: Binding(get: { state.isPresented }, set: { if !$0 { state.requestDismissal() } }),
            style: takesFocus ? .modal : .passthrough(isInteractive: true),
            exitDuration: ExpressiveTooltipState.exitDuration,
            onOutsidePress: { state.requestDismissal() },
            placement: { [position, spacing, caret] in
                position.placement(in: $0, spacing: spacing, caret: caret ?? .standard)
            },
            popup: {
                ExpressiveTooltipArrival(paneTitle: paneTitle, announcement: announcement) {
                    tooltip { [weak state] in state?.dismiss() }
                }
            }
        )
    }

    /// An action has to be reachable. With VoiceOver on, or once the keyboard has asked to go in, the
    /// tooltip takes the focus and keeps it until it is dismissed.
    private var takesFocus: Bool { hasAction && (isVoiceOverOn || state.takesKeyboard) }
}

/// The way in and out, and what is said on the way in.
private struct ExpressiveTooltipArrival<Tooltip: View>: View {
    @Environment(\.self) private var environment
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.expressivePresentationIsVisible) private var isVisible

    let paneTitle: LocalizedStringKey
    let announcement: [Text]
    @ViewBuilder let tooltip: Tooltip

    var body: some View {
        tooltip
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(paneTitle))
            .scaleEffect(isVisible || reduceMotion ? 1 : 0.8)
            .animation(motion.fastSpatial, value: isVisible)
            // Fades as one picture. A rich tooltip's shadow would show through it otherwise.
            .compositingGroup()
            .opacity(isVisible ? 1 : 0)
            .animation(motion.fastEffects, value: isVisible)
            .onChange(of: isVisible) { visible in
                if visible { ExpressiveAnnouncement.post(announcement, in: environment, interrupts: true) }
            }
    }
}

// MARK: - What brings it up

private struct ExpressiveTooltipTriggers: ViewModifier {
    @FocusState private var isFocused: Bool

    let state: ExpressiveTooltipState
    let isEnabled: Bool
    let hasAction: Bool
    let actionLabel: LocalizedStringKey

    func body(content: Content) -> some View {
        if isEnabled {
            content
                .focused($isFocused)
                .expressiveTooltipKeys(state: state, hasAction: hasAction)
                .onChange(of: isFocused) { focused in
                    if focused { state.show(.focus) } else if state.trigger == .focus { state.leaveFocus() }
                }
                .onHover { hovered in
                    if hovered { state.show(.hover) } else if !state.isPersistent { state.dismiss() }
                }
                #if canImport(UIKit)
                .background(
                    ExpressiveOnScreen {
                        ExpressiveLongPressReader(
                            onPress: { state.show(.longPress) }, onRelease: { state.release() }
                        )
                    }
                    .accessibilityHidden(true)
                )
                #endif
                .accessibilityAction(named: Text(actionLabel)) { state.show() }
        } else {
            content
        }
    }
}

private extension View {
    /// Escape sends the tooltip away, and Tab goes into it if there is something in it to reach.
    @ViewBuilder func expressiveTooltipKeys(state: ExpressiveTooltipState, hasAction: Bool) -> some View {
        if #available(iOS 17, macOS 14, *) {
            onKeyPress(keys: [.escape, .tab], phases: .down) { press in
                guard state.isPresented else { return .ignored }
                if press.key == .escape {
                    state.dismiss()
                    return .handled
                }
                guard hasAction else { return .ignored }
                state.takesKeyboard = true
                return .handled
            }
        } else {
            self
        }
    }
}

#if canImport(UIKit)
/// Tells when a finger has been held on the control, without the control hearing of it as a press.
///
/// A SwiftUI gesture has to be either in the button's way or beside it: the first takes the quick taps
/// as well, and the second lets the button fire when a long press is over. A recogniser of UIKit's
/// does what `BasicTooltip` does by hand. It watches beside the others until the time is up, and from
/// then on the touch is its own: the button's press is cancelled, and a page can no longer be scrolled
/// with it.
private struct ExpressiveLongPressReader: UIViewRepresentable {
    let onPress: () -> Void
    let onRelease: () -> Void

    func makeUIView(context: Context) -> Reader { Reader() }

    func updateUIView(_ view: Reader, context: Context) {
        view.onPress = onPress
        view.onRelease = onRelease
    }

    static func dismantleUIView(_ view: Reader, coordinator: ()) { view.detach() }

    final class Reader: UIView, UIGestureRecognizerDelegate {
        var onPress: () -> Void = {}
        var onRelease: () -> Void = {}
        private weak var touch: UITouch?

        private lazy var recogniser: UILongPressGestureRecognizer = {
            let recogniser = UILongPressGestureRecognizer(target: self, action: #selector(pressed))
            // `ViewConfiguration.longPressTimeoutMillis`, as a phone has it. UIKit's own is 0.5.
            recogniser.minimumPressDuration = 0.4
            // `allowableMovement` stays at UIKit's 10. A finger that has gone further than that is dragging
            // something, a slider or a card, which on Android would have taken the touch for itself.
            // A pointer has hovered long before it presses.
            recogniser.allowedTouchTypes = [UITouch.TouchType.direct, .pencil].map { NSNumber(value: $0.rawValue) }
            recogniser.delegate = self
            return recogniser
        }()

        init() {
            super.init(frame: .zero)
            isUserInteractionEnabled = false
            backgroundColor = .clear
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        /// On the window, because nothing nearer is certain to be handed the control's touches: which
        /// view SwiftUI gives them to is its own business and has changed between versions.
        override func didMoveToWindow() {
            super.didMoveToWindow()
            detach()
            window?.addGestureRecognizer(recogniser)
        }

        func detach() { recogniser.view?.removeGestureRecognizer(recogniser) }

        @objc private func pressed() {
            switch recogniser.state {
            case .began:
                // Switching a recogniser off is how one is told that its touch has been taken.
                for other in touch?.gestureRecognizers ?? [] where other !== recogniser && other.isEnabled {
                    other.isEnabled = false
                    other.isEnabled = true
                }
                onPress()
            // A finger that has left the control has let go of it: `waitForUpOrCancellation`.
            case .changed: if !bounds.contains(recogniser.location(in: self)) { onRelease() }
            case .ended, .cancelled, .failed: onRelease()
            default: break
            }
        }

        func gestureRecognizer(_ recogniser: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            guard bounds.contains(touch.location(in: self)), let hit = touch.view else { return false }
            // Something may lie over the control: a bar the page has scrolled under. The touch is the
            // control's if it went to a view that holds this one, or to one that is part of it.
            guard isDescendant(of: hit) || bounds.insetBy(dx: -1, dy: -1).contains(hit.convert(hit.bounds, to: self)) else {
                return false
            }
            self.touch = touch
            return true
        }

        /// A button's press begins as the finger comes down, and would otherwise be the only one.
        func gestureRecognizer(
            _ recogniser: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
        ) -> Bool { true }

        /// The control may be going along with the finger, on a page that is being scrolled by it. That is
        /// no longer a press.
        override func gestureRecognizerShouldBegin(_ recogniser: UIGestureRecognizer) -> Bool {
            let isScrolling = touch?.gestureRecognizers?.contains {
                $0 is UIPanGestureRecognizer && ($0.state == .began || $0.state == .changed)
            }
            return isScrolling != true && bounds.contains(recogniser.location(in: self))
        }
    }
}
#endif
