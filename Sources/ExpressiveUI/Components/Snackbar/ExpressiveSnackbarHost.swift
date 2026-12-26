import SwiftUI

/// Holds the snackbar a screen is showing, and shows the next one once that is gone.
///
/// Keep one per screen, as a `@StateObject`, and pass it to ``ExpressiveSnackbarHost`` or to
/// ``SwiftUI/View/expressiveSnackbarHost(_:alignment:)``:
///
/// ```swift
/// @StateObject private var snackbars = ExpressiveSnackbarHostState()
///
/// var body: some View {
///     List(items) { ... }
///         .expressiveSnackbarHost(snackbars)
/// }
/// ```
///
/// `showSnackbar` suspends for as long as the snackbar is up and then reports what became of it, so
/// the call reads top to bottom — show it, wait, act on the answer — rather than as a callback.
/// Calls queue: a second one waits for the first snackbar to go rather than replacing it, which is
/// what Compose's mutex around `SnackbarHostState` does and is the behaviour that keeps a burst of
/// messages from eating each other.
///
/// It is a `@MainActor` type, so `showSnackbar` is callable straight from a `Task` in a view's
/// action without hopping actors by hand.
@MainActor
public final class ExpressiveSnackbarHostState: ObservableObject {
    /// The snackbar on screen, or nil. A custom host reads this; ``ExpressiveSnackbarHost`` already
    /// does, and counts down its duration. A host of your own that does not go through it has to call
    /// ``ExpressiveSnackbarData/dismiss()`` when the time is up.
    @Published public private(set) var current: ExpressiveSnackbarData?

    /// Resumes the `showSnackbar` that is waiting on ``current``, which has the same id. A call that is
    /// cancelled, or a host that is a moment behind, can only ever end its own snackbar.
    private var pending: (id: UUID, continuation: CheckedContinuation<ExpressiveSnackbarResult, Never>)?

    /// Whether some call owns the turn — not whether a snackbar is on screen, which is the same
    /// thing except for the instant between one being taken away and the next arriving.
    private var isBusy = false
    /// Calls waiting for the turn, oldest first. Each is resumed with `true` when it is granted and
    /// `false` when its own task was cancelled first.
    private var waiting: [(id: UUID, continuation: CheckedContinuation<Bool, Never>)] = []

    public init() {}

    /// Shows `message` and waits for it to go.
    ///
    /// - Parameters:
    ///   - message: One line of text, two at the outside.
    ///   - actionLabel: The one thing to do about it, drawn as a text button. A tap returns
    ///     ``ExpressiveSnackbarResult/actionPerformed``.
    ///   - withDismissAction: Draws a close button. Material asks for one on anything indefinite,
    ///     since there is otherwise no way out of it.
    ///   - duration: Leave it nil for Material's own default, which is
    ///     ``ExpressiveSnackbarDuration/short`` with no action and
    ///     ``ExpressiveSnackbarDuration/indefinite`` with one. Compose spells that as a default
    ///     argument reading another parameter, which Swift cannot, hence the nil.
    /// - Returns: ``ExpressiveSnackbarResult/actionPerformed`` if the action was tapped, and
    ///   ``ExpressiveSnackbarResult/dismissed`` if it timed out, was closed, or the calling task
    ///   was cancelled — including while it was still queued behind another snackbar, which is why
    ///   this never throws: a cancelled snackbar is a dismissed one.
    @discardableResult
    public func showSnackbar(
        _ message: LocalizedStringKey,
        actionLabel: LocalizedStringKey? = nil,
        withDismissAction: Bool = false,
        duration: ExpressiveSnackbarDuration? = nil
    ) async -> ExpressiveSnackbarResult {
        await showSnackbar(
            Message(
                message: message, actionLabel: actionLabel, withDismissAction: withDismissAction,
                duration: duration ?? (actionLabel == nil ? .short : .indefinite)
            )
        )
    }

    /// Shows a snackbar that carries more than a message, and waits for it to go. See
    /// ``ExpressiveSnackbarVisuals``.
    @discardableResult
    public func showSnackbar(_ visuals: any ExpressiveSnackbarVisuals) async -> ExpressiveSnackbarResult {
        guard await takeTurn() else { return .dismissed }
        defer { releaseTurn() }

        let id = UUID()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                // Cancelled before it got here, the snackbar is never shown at all: the handler below
                // had nothing to take away yet, so the check has to happen on this side.
                guard !Task.isCancelled else {
                    continuation.resume(returning: .dismissed)
                    return
                }
                pending = (id, continuation)
                current = ExpressiveSnackbarData(id: id, visuals: visuals) { [weak self] result in
                    self?.finish(id, result)
                }
            }
        } onCancel: {
            // The handler runs wherever the cancelling task is, so the work hops back here.
            Task { @MainActor [weak self] in
                self?.finish(id, .dismissed)
            }
        }
    }

    /// Takes the snackbar away, if there is one, as though it had timed out. The `showSnackbar` that
    /// is waiting on it returns ``ExpressiveSnackbarResult/dismissed``.
    public func dismissCurrent() {
        if let pending { finish(pending.id, .dismissed) }
    }

    private func finish(_ id: UUID, _ result: ExpressiveSnackbarResult) {
        guard let pending, pending.id == id else { return }
        self.pending = nil
        current = nil
        pending.continuation.resume(returning: result)
    }

    private struct Message: ExpressiveSnackbarVisuals {
        let message: LocalizedStringKey
        let actionLabel: LocalizedStringKey?
        let withDismissAction: Bool
        let duration: ExpressiveSnackbarDuration
    }

    // MARK: - The queue

    /// Suspends until this call is the one showing a snackbar. `false` means its task was cancelled
    /// while it waited, in which case it never held the turn and must not release it.
    private func takeTurn() async -> Bool {
        guard isBusy else {
            isBusy = true
            return true
        }
        let id = UUID()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                waiting.append((id, continuation))
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                self?.abandonTurn(id)
            }
        }
    }

    private func releaseTurn() {
        guard let next = waiting.first else {
            isBusy = false
            return
        }
        waiting.removeFirst()
        // The turn passes straight from one call to the next, so `isBusy` stays true throughout and
        // a third call cannot slip in between them.
        next.continuation.resume(returning: true)
    }

    /// Drops a queued call whose task was cancelled. Nothing to do if the turn had already been
    /// granted to it — it is no longer in the queue, and it will release the turn itself.
    private func abandonTurn(_ id: UUID) {
        guard let index = waiting.firstIndex(where: { $0.id == id }) else { return }
        let waiter = waiting.remove(at: index)
        waiter.continuation.resume(returning: false)
    }
}

/// Draws whatever ``ExpressiveSnackbarHostState`` is currently showing, animates it in and out, and
/// sends it away when its time is up.
///
/// ```swift
/// content
///     .overlay(alignment: .bottom) {
///         ExpressiveSnackbarHost(snackbars)
///             .padding(12)
///     }
/// ```
///
/// ``SwiftUI/View/expressiveSnackbarHost(_:alignment:)`` is that overlay, if the placement suits.
/// Pass a `snackbar` closure to draw your own — the closure gets the
/// ``ExpressiveSnackbarData``, which is what ends the snackbar when it is tapped.
///
/// The countdown is the host's, so a snackbar asked for while the screen that shows them is out of
/// sight waits for it, and is then up for as long as it should be.
public struct ExpressiveSnackbarHost<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilitySwitchControlEnabled) private var isSwitchControlOn
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.expressiveSnackbarTimeoutScale) private var timeoutScale
    @ObservedObject private var state: ExpressiveSnackbarHostState

    private let paneTitle: LocalizedStringKey
    private let dismissLabel: LocalizedStringKey
    private let snackbar: (ExpressiveSnackbarData) -> Content

    /// - Parameters:
    ///   - state: Where the snackbars come from.
    ///   - paneTitle: What VoiceOver says as it enters the snackbar.
    ///   - dismissLabel: What VoiceOver calls the action that sends the snackbar away. An
    ///     ``ExpressiveSnackbar``'s message has it, whether there is a close button or not.
    ///   - snackbar: Draws one.
    public init(
        _ state: ExpressiveSnackbarHostState,
        paneTitle: LocalizedStringKey = "Alert",
        dismissLabel: LocalizedStringKey = "Dismiss",
        @ViewBuilder snackbar: @escaping (ExpressiveSnackbarData) -> Content
    ) {
        self.state = state
        self.paneTitle = paneTitle
        self.dismissLabel = dismissLabel
        self.snackbar = snackbar
    }

    public var body: some View {
        // The host itself takes no space and catches no taps while it is empty, so it can be overlaid
        // on a scrolling page without stealing from it.
        ZStack {
            if let data = state.current {
                snackbar(data)
                    .environment(
                        \.expressiveSnackbarExit, ExpressiveSnackbarExit(label: dismissLabel) { data.dismiss() }
                    )
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(Text(paneTitle))
                    .accessibilityAction(.escape) { data.dismiss() }
                    .modifier(ExpressiveSnackbarAnnouncement(message: data.message, actionLabel: data.actionLabel))
                    // Fades as one picture. The shadow would show through the half-faded container otherwise.
                    .compositingGroup()
                    .id(data.id)
                    .transition(transition)
            }
        }
        .animation(motion.fastSpatial, value: state.current?.id)
        .task(id: state.current?.id) { await countDown() }
    }

    /// `FadeInFadeOutWithScale`: from 0.8 and back to it, with one snackbar leaving as the next
    /// arrives. The size has a spring that overshoots and the opacity one that does not.
    private var transition: AnyTransition {
        let fade = AnyTransition.opacity.animation(motion.fastEffects)
        return reduceMotion ? fade : .scale(scale: 0.8).animation(motion.fastSpatial).combined(with: fade)
    }

    /// Cancelled when the snackbar goes or the host does. A host that comes back starts over.
    private func countDown() async {
        let scale = isVoiceOverOn || isSwitchControlOn ? timeoutScale : 1
        guard let data = state.current, let seconds = data.duration.seconds(scaledBy: scale) else { return }
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
        guard !Task.isCancelled else { return }
        data.dismiss()
    }
}

/// The `dismiss` that Compose's host gives the snackbar's semantics. The host is only a container here,
/// which VoiceOver does not stop on, so the message has the action and this is how it gets there.
struct ExpressiveSnackbarExit {
    let label: LocalizedStringKey
    let action: () -> Void
}

private struct ExpressiveSnackbarExitKey: EnvironmentKey {
    static let defaultValue: ExpressiveSnackbarExit? = nil
}

extension EnvironmentValues {
    /// Nil for a snackbar that is not in a host.
    var expressiveSnackbarExit: ExpressiveSnackbarExit? {
        get { self[ExpressiveSnackbarExitKey.self] }
        set { self[ExpressiveSnackbarExitKey.self] = newValue }
    }
}

/// `LiveRegionMode.Polite`: a snackbar says itself once, on the way in.
private struct ExpressiveSnackbarAnnouncement: ViewModifier {
    @Environment(\.self) private var environment
    let message: LocalizedStringKey
    let actionLabel: LocalizedStringKey?

    func body(content: Content) -> some View {
        content.onAppear {
            ExpressiveAnnouncement.post(
                [Text(message)] + (actionLabel.map { [Text($0)] } ?? []), in: environment, interrupts: false
            )
        }
    }
}

public extension ExpressiveSnackbarHost where Content == ExpressiveSnackbar {
    /// Draws Material's own snackbar.
    init(_ state: ExpressiveSnackbarHostState) {
        self.init(state) { ExpressiveSnackbar($0) }
    }
}

private struct ExpressiveSnackbarTimeoutScaleKey: EnvironmentKey {
    static let defaultValue = 3.0
}

public extension EnvironmentValues {
    /// How many times as long a snackbar stays up while VoiceOver or Switch Control is on.
    var expressiveSnackbarTimeoutScale: Double {
        get { self[ExpressiveSnackbarTimeoutScaleKey.self] }
        set { self[ExpressiveSnackbarTimeoutScaleKey.self] = newValue }
    }
}

public extension View {
    /// Changes how many times as long a snackbar stays up while VoiceOver or Switch Control is on,
    /// since hearing a message and reaching its button take longer than seeing them. 3 unless told
    /// otherwise; 1 for the same time as everybody, and `.infinity` to leave it until it is answered.
    ///
    /// On Android the reader sets this once for the whole phone, under "Time to take action". iOS has
    /// no such setting.
    func expressiveSnackbarTimeoutScale(_ scale: Double) -> some View {
        environment(\.expressiveSnackbarTimeoutScale, scale)
    }

    /// Places an ``ExpressiveSnackbarHost`` over this view, at the bottom, with Material's 12pt of
    /// margin.
    ///
    /// ```swift
    /// List(items) { ... }
    ///     .expressiveSnackbarHost(snackbars)
    /// ```
    ///
    /// The snackbar sits above the keyboard and inside the safe area, which is where Material puts
    /// it. Where a screen also has a navigation bar or a FAB, overlay the host yourself so it can be
    /// padded clear of them — Material asks for the snackbar above both.
    ///
    /// - Parameter alignment: `.bottom` is Material's placement on a phone. `.bottomLeading` is
    ///   what the spec asks for on a wide window, where a snackbar stretched across the window
    ///   would be a banner.
    func expressiveSnackbarHost(
        _ state: ExpressiveSnackbarHostState,
        alignment: Alignment = .bottom
    ) -> some View {
        overlay(alignment: alignment) {
            ExpressiveSnackbarHost(state)
                .padding(12)
        }
    }
}
