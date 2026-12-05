import SwiftUI

/// How long a snackbar stays up.
///
/// Material names three, and the numbers are Compose's own: four seconds is long enough to read a
/// short sentence, ten is for one that needs the time, and indefinite is for anything that must not
/// leave before it has been answered.
public enum ExpressiveSnackbarDuration: Sendable, Hashable, CaseIterable {
    /// Four seconds. The default for a snackbar with nothing to tap.
    case short
    /// Ten seconds.
    case long
    /// Stays until the action is taken, it is dismissed, or the task showing it is cancelled. The
    /// default once there is an action, because a message with a button that times out is a button
    /// the user is racing.
    case indefinite

    /// Seconds on screen, or nil for ``indefinite``.
    public var seconds: Double? {
        switch self {
        case .short: return 4
        case .long: return 10
        case .indefinite: return nil
        }
    }
}

/// What became of a snackbar.
public enum ExpressiveSnackbarResult: Sendable, Hashable {
    /// The action label was tapped.
    case actionPerformed
    /// It timed out, was dismissed, or the task showing it was cancelled.
    case dismissed
}

/// One snackbar, as the host is showing it.
///
/// A call site that draws its own snackbar reads the message off this and calls
/// ``performAction()`` or ``dismiss()`` to end it — which is what resumes the `showSnackbar` that
/// is waiting on the result.
@MainActor
public struct ExpressiveSnackbarData: Identifiable {
    public let id = UUID()
    public let message: LocalizedStringKey
    public let actionLabel: LocalizedStringKey?
    /// Whether to draw the close button.
    public let withDismissAction: Bool
    public let duration: ExpressiveSnackbarDuration

    private let finish: (ExpressiveSnackbarResult) -> Void

    init(
        message: LocalizedStringKey,
        actionLabel: LocalizedStringKey?,
        withDismissAction: Bool,
        duration: ExpressiveSnackbarDuration,
        finish: @escaping (ExpressiveSnackbarResult) -> Void
    ) {
        self.message = message
        self.actionLabel = actionLabel
        self.withDismissAction = withDismissAction
        self.duration = duration
        self.finish = finish
    }

    /// Ends the snackbar with ``ExpressiveSnackbarResult/actionPerformed``.
    public func performAction() { finish(.actionPerformed) }

    /// Ends the snackbar with ``ExpressiveSnackbarResult/dismissed``.
    public func dismiss() { finish(.dismissed) }
}

/// Material 3's snackbar: a brief message about something that just happened, at the bottom of the
/// screen, with at most one thing to do about it.
///
/// You rarely build one of these directly. Keep an ``ExpressiveSnackbarHostState``, hand it to
/// ``ExpressiveSnackbarHost`` — or to `expressiveSnackbarHost(_:)`, which places the host for you —
/// and call `showSnackbar`:
///
/// ```swift
/// @StateObject private var snackbars = ExpressiveSnackbarHostState()
///
/// var body: some View {
///     content
///         .expressiveSnackbarHost(snackbars)
/// }
///
/// func delete(_ message: Message) {
///     store.delete(message)
///     Task {
///         let result = await snackbars.showSnackbar("Message deleted", actionLabel: "Undo")
///         if result == .actionPerformed { store.undelete(message) }
///     }
/// }
/// ```
///
/// Material asks for one line of text, two at the outside, and one action — a snackbar is not a
/// dialog, and nothing in it is the only way to do anything.
public struct ExpressiveSnackbar: View {
    @Environment(\.expressiveColors) private var colors

    /// `SnackbarTokens.SingleLineContainerHeight`, and `TwoLinesContainerHeight` once the text
    /// wraps or the action moves to its own line.
    private let singleLineHeight: CGFloat = 48
    private let twoLineHeight: CGFloat = 68

    /// `SnackbarTokens.ContainerShape` is corner extra small.
    private let cornerRadius: CGFloat = 4

    /// Compose's `HorizontalSpacing`, `HorizontalSpacingButtonSide`, `TextEndExtraSpacing` and
    /// `SnackbarVerticalPadding`.
    private let horizontalPadding: CGFloat = 16
    private let buttonSidePadding: CGFloat = 8
    private let textEndSpacing: CGFloat = 8
    private let verticalPadding: CGFloat = 6

    /// Material caps the container rather than letting it run the width of a tablet, where a line
    /// of text that long is no longer glanceable: Compose's `ContainerMaxWidth`.
    private let maxWidth: CGFloat = 600

    private let message: LocalizedStringKey
    private let actionLabel: LocalizedStringKey?
    private let withDismissAction: Bool
    private let actionOnNewLine: Bool
    private let action: () -> Void
    private let onDismiss: () -> Void

    /// Draws the snackbar a host is showing. Tapping its action or its close button ends it, which
    /// is what resumes the `showSnackbar` waiting on the result.
    ///
    /// - Parameters:
    ///   - data: The snackbar the host is showing.
    ///   - actionOnNewLine: Puts the action under the message instead of beside it, which is what a
    ///     long action label needs — Compose's parameter of the same name. The container then
    ///     measures its two-line height.
    public init(_ data: ExpressiveSnackbarData, actionOnNewLine: Bool = false) {
        self.init(
            message: data.message,
            actionLabel: data.actionLabel,
            withDismissAction: data.withDismissAction,
            actionOnNewLine: actionOnNewLine,
            action: { data.performAction() },
            onDismiss: { data.dismiss() }
        )
    }

    /// Draws a snackbar from its parts, with no host behind it.
    ///
    /// This is Compose's second `Snackbar` overload — the one that takes the content rather than a
    /// `SnackbarData`. It is for the cases where the queue would be in the way: a snackbar that is
    /// simply part of a layout, a preview, or a still. A snackbar that *appears* in response to
    /// something wants the host, which is what times it out and keeps two of them apart.
    ///
    /// - Parameters:
    ///   - message: One line of text, two at the outside.
    ///   - actionLabel: The one thing to do about it, drawn as a text button.
    ///   - withDismissAction: Draws a close button, which calls `onDismiss`.
    ///   - actionOnNewLine: Puts the action under the message instead of beside it.
    ///   - action: Run when the action label is tapped.
    ///   - onDismiss: Run when the close button is tapped.
    public init(
        message: LocalizedStringKey,
        actionLabel: LocalizedStringKey? = nil,
        withDismissAction: Bool = false,
        actionOnNewLine: Bool = false,
        action: @escaping () -> Void = {},
        onDismiss: @escaping () -> Void = {}
    ) {
        self.message = message
        self.actionLabel = actionLabel
        self.withDismissAction = withDismissAction
        self.actionOnNewLine = actionOnNewLine
        self.action = action
        self.onDismiss = onDismiss
    }

    public var body: some View {
        content
            .frame(minHeight: actionOnNewLine ? twoLineHeight : singleLineHeight)
            .frame(maxWidth: maxWidth)
            .background {
                // `SnackbarTokens.ContainerElevation` is level 3. Unlike the navigation bar, this
                // one floats over content that keeps scrolling underneath it, so the shadow has
                // something to fall on and is worth casting.
                //
                // The shadow goes on the container shape rather than on the snackbar as a whole:
                // `shadow` applies to everything a view draws, so casting it from the outside
                // gives every glyph on the container a drop shadow of its own.
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(colors.inverseSurface)
                    .expressiveElevation(.level3)
            }
            // The whole thing is one element to a screen reader: the message, and then the action
            // as a button of its own.
            .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var content: some View {
        if actionOnNewLine {
            VStack(alignment: .leading, spacing: 0) {
                text
                    .padding(.horizontal, horizontalPadding)
                    // Compose measures the stacked layout from the text's first baseline rather
                    // than from its box — `HeightToFirstLine`, 30pt — which at bodyMedium leaves
                    // this much above the line.
                    .padding(.top, 16)
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    actionButton
                    dismissButton
                }
                .padding(.trailing, buttonSidePadding)
                .padding(.bottom, verticalPadding)
            }
        } else {
            HStack(spacing: 0) {
                text
                    .padding(.leading, horizontalPadding)
                    .padding(.trailing, hasTrailing ? textEndSpacing : horizontalPadding)
                    .padding(.vertical, verticalPadding + 8)
                // The text starts at the leading edge whether or not anything follows it, so a
                // message on its own does not end up centred in a container that is wider than it.
                Spacer(minLength: 0)
                if hasTrailing {
                    actionButton
                    dismissButton
                        .padding(.trailing, buttonSidePadding)
                }
            }
            // Without a trailing control the text carries the padding itself, so the row only has
            // to keep the button side's 8pt when there is a button on that side.
            .padding(.trailing, hasTrailing && !withDismissAction ? buttonSidePadding : 0)
        }
    }

    private var hasTrailing: Bool {
        actionLabel != nil || withDismissAction
    }

    private var text: some View {
        // `SupportingTextFont` is bodyMedium: 14pt, regular, tracked at 0.25.
        Text(message)
            .font(.system(size: 14))
            .tracking(0.25)
            .foregroundStyle(colors.inverseOnSurface)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var actionButton: some View {
        if let actionLabel {
            Button {
                action()
            } label: {
                // `ActionLabelTextFont` is labelLarge: 14pt, medium, tracked at 0.1. Material draws
                // the action as a text button on the snackbar, so it carries a text button's 12pt
                // of horizontal padding and nothing else — no container, since the snackbar is
                // already one.
                Text(actionLabel)
                    .font(.system(size: 14, weight: .medium))
                    .tracking(0.1)
                    .foregroundStyle(colors.inversePrimary)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var dismissButton: some View {
        if withDismissAction {
            Button {
                onDismiss()
            } label: {
                // `IconSize` is 24, inside the 48pt target an icon button always measures.
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(colors.inverseOnSurface)
                    .frame(width: 48, height: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Dismiss"))
        }
    }
}
