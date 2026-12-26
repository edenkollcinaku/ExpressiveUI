import SwiftUI

/// Whether a tooltip is showing, and the way to show or hide one from code. Compose's `TooltipState`,
/// with the turn-taking of its `MutatorMutex` ported from `internal/BasicTooltip.kt`.
///
/// A tooltip looks after itself, so most need none of this. Keep one of these where something else
/// decides, such as a hint shown the first time a screen is opened:
///
/// ```swift
/// @StateObject private var hint = ExpressiveTooltipState(isPersistent: true)
///
/// FilterButton()
///     .expressiveRichTooltip("Filters", text: "They stay on until you clear them.", state: hint)
///     .onAppear { hint.show() }
/// ```
///
/// Only one tooltip shows at a time. Showing one takes down the one before it, except that nothing
/// takes down the tooltip somebody is asking for with a finger or the keyboard.
@MainActor
public final class ExpressiveTooltipState: ObservableObject {
    /// Whether the tooltip is on screen, arriving and leaving included.
    ///
    /// A touch outside a tooltip sends it away, and a touch on the button it belongs to is outside. By
    /// counting the way out, a button that toggles its tooltip still finds it there when the finger
    /// lifts, and does not bring it straight back.
    @Published public private(set) var isVisible: Bool
    /// Where it is heading: `transition.targetState`.
    @Published private(set) var isPresented: Bool

    /// Whether the tooltip stays until it is dismissed. One that does not is gone after a second and a
    /// half, or once the finger, the pointer or the focus that brought it has left.
    public let isPersistent: Bool

    /// `BasicTooltipDefaults.TooltipDuration`.
    static let duration: TimeInterval = 1.5
    /// How long the springs take to be done with the way out.
    static let exitDuration: TimeInterval = 0.25

    /// What asked for the tooltip, which decides how long it stays and what may replace it: the
    /// `MutatePriority` that Compose passes along.
    enum Trigger: Int {
        /// `Default`: a call from code, or VoiceOver's action.
        case code
        /// `UserInput`.
        case hover
        /// `PreventUserInput`.
        case focus, longPress

        var priority: Int { self == .longPress ? Trigger.focus.rawValue : rawValue }
    }

    private(set) var trigger = Trigger.code
    /// Tab has been pressed on the control, to get to the action in the tooltip.
    @Published var takesKeyboard = false
    /// The finger that brought it is still down.
    private var isHeld = false
    private var timeout: DispatchWorkItem?
    private var departure: DispatchWorkItem?
    private var hasTimedOut = false

    /// The one tooltip on screen: `BasicTooltipDefaults.GlobalMutatorMutex`.
    private static weak var current: ExpressiveTooltipState?

    /// What a touch outside the tooltip does instead of dismissing it.
    private let onDismissRequest: (() -> Void)?

    /// - Parameters:
    ///   - initialIsVisible: Whether the tooltip is there from the start.
    ///   - isPersistent: Whether it stays until it is dismissed.
    ///   - onDismissRequest: Called on a touch outside the tooltip, or the Escape key inside it,
    ///     instead of dismissing it.
    public init(initialIsVisible: Bool = false, isPersistent: Bool = false, onDismissRequest: (() -> Void)? = nil) {
        self.isPersistent = isPersistent
        self.onDismissRequest = onDismissRequest
        isVisible = initialIsVisible
        isPresented = initialIsVisible
    }

    /// Shows the tooltip, for a second and a half unless it is persistent.
    ///
    /// Does nothing while another tooltip is being asked for by hand.
    public func show() {
        show(.code)
    }

    /// Takes the tooltip away, if it is showing.
    public func dismiss() {
        timeout?.cancel()
        timeout = nil
        isHeld = false
        guard isPresented else { return }
        isPresented = false
        if takesKeyboard { takesKeyboard = false }
        let departure = DispatchWorkItem { [weak self] in self?.isVisible = false }
        self.departure = departure
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.exitDuration, execute: departure)
    }

    func requestDismissal() {
        if let onDismissRequest { onDismissRequest() } else { dismiss() }
    }

    func show(_ trigger: Trigger) {
        if let current = Self.current, current.isPresented, !current.hasTimedOut {
            guard trigger.priority >= current.trigger.priority else { return }
        }
        if let current = Self.current, current !== self { current.dismiss() }
        Self.current = self

        self.trigger = trigger
        isHeld = trigger == .longPress
        hasTimedOut = false
        departure?.cancel()
        departure = nil
        isPresented = true
        isVisible = true

        timeout?.cancel()
        timeout = nil
        // A pointer is timed by its own leaving.
        guard !isPersistent, trigger != .hover else { return }
        let timeout = DispatchWorkItem { [weak self] in self?.timedOut() }
        self.timeout = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.duration, execute: timeout)
    }

    /// The finger has lifted. What it brought stays for its second and a half, and no longer.
    func release() {
        isHeld = false
        if hasTimedOut { dismiss() }
    }

    /// The keyboard has moved on. Into the tooltip is not away from it.
    func leaveFocus() {
        if !takesKeyboard { dismiss() }
    }

    private func timedOut() {
        hasTimedOut = true
        switch trigger {
        case .code: dismiss()
        case .longPress: if !isHeld { dismiss() }
        // It goes when the focus does. Another may take its place from here on.
        case .focus, .hover: break
        }
    }
}
