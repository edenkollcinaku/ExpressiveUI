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
    /// does.
    @Published public private(set) var current: ExpressiveSnackbarData?

    /// Resumes the `showSnackbar` that is waiting on ``current``.
    private var pending: CheckedContinuation<ExpressiveSnackbarResult, Never>?
    /// Takes ``current`` away once its duration is up.
    private var timeout: Task<Void, Never>?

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
        guard await takeTurn() else { return .dismissed }
        defer { releaseTurn() }

        let duration = duration ?? (actionLabel == nil ? .short : .indefinite)

        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                // Cancelled between being granted the turn and getting here, the snackbar is never
                // shown at all: the handler below has nothing to take away yet, so the check has to
                // happen on this side.
                guard !Task.isCancelled else {
                    continuation.resume(returning: .dismissed)
                    return
                }
                pending = continuation
                let data = ExpressiveSnackbarData(
                    message: message,
                    actionLabel: actionLabel,
                    withDismissAction: withDismissAction,
                    duration: duration
                ) { [weak self] result in
                    self?.finish(result)
                }
                withAnimation(ExpressiveMotion.defaultSpatial) {
                    current = data
                }
                if let seconds = duration.seconds {
                    timeout = Task { @MainActor [weak self] in
                        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                        guard !Task.isCancelled else { return }
                        self?.finish(.dismissed)
                    }
                }
            }
        } onCancel: {
            // The handler runs wherever the cancelling task is, so the work hops back here.
            Task { @MainActor [weak self] in
                self?.finish(.dismissed)
            }
        }
    }

    /// Takes the snackbar away, if there is one, as though it had timed out. The `showSnackbar` that
    /// is waiting on it returns ``ExpressiveSnackbarResult/dismissed``.
    public func dismissCurrent() {
        finish(.dismissed)
    }

    private func finish(_ result: ExpressiveSnackbarResult) {
        guard let continuation = pending else { return }
        pending = nil
        timeout?.cancel()
        timeout = nil
        withAnimation(ExpressiveMotion.defaultSpatial) {
            current = nil
        }
        continuation.resume(returning: result)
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

/// Draws whatever ``ExpressiveSnackbarHostState`` is currently showing, and animates it in and out.
///
/// ```swift
/// content
///     .overlay(alignment: .bottom) {
///         ExpressiveSnackbarHost(snackbars)
///             .padding(16)
///     }
/// ```
///
/// ``SwiftUI/View/expressiveSnackbarHost(_:alignment:)`` is that overlay, if the placement suits.
/// Pass a `snackbar` closure to draw your own — the closure gets the
/// ``ExpressiveSnackbarData``, which is what ends the snackbar when it is tapped.
public struct ExpressiveSnackbarHost<Content: View>: View {
    @ObservedObject private var state: ExpressiveSnackbarHostState
    private let snackbar: (ExpressiveSnackbarData) -> Content

    public init(
        _ state: ExpressiveSnackbarHostState,
        @ViewBuilder snackbar: @escaping (ExpressiveSnackbarData) -> Content
    ) {
        self.state = state
        self.snackbar = snackbar
    }

    public var body: some View {
        ZStack {
            if let data = state.current {
                snackbar(data)
                    .id(data.id)
                    // Compose fades a snackbar in over 150ms while scaling it from 0.8, and fades
                    // it out over 75ms. Split across this library's two springs, the scale is
                    // spatial and the opacity is effects — so the thing arrives with the overshoot
                    // every other Expressive component has, and its colour settles well before its
                    // size does.
                    .transition(
                        .scale(scale: 0.8)
                            .animation(ExpressiveMotion.defaultSpatial)
                            .combined(with: .opacity.animation(ExpressiveMotion.defaultEffects))
                    )
            }
        }
        // The host itself takes no space and catches no taps while it is empty, so it can be
        // overlaid on a scrolling page without stealing from it. The animation comes from the host
        // state, which changes `current` inside `withAnimation`, and the transition above spends it
        // on the two properties separately.
    }
}

public extension ExpressiveSnackbarHost where Content == ExpressiveSnackbar {
    /// Draws Material's own snackbar.
    init(_ state: ExpressiveSnackbarHostState) {
        self.init(state) { ExpressiveSnackbar($0) }
    }
}

public extension View {
    /// Places an ``ExpressiveSnackbarHost`` over this view, at the bottom, with Material's 16pt of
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
                .padding(16)
        }
    }
}
