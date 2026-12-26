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

    /// `SnackbarDuration.toMillis`, which asks the accessibility service for longer. Nil for one that
    /// has no end, which is also what an endless scale makes of the other two.
    func seconds(scaledBy scale: Double) -> Double? {
        guard let seconds, scale.isFinite else { return nil }
        return min(max(seconds * scale, 0), 86_400)
    }
}

/// What became of a snackbar.
public enum ExpressiveSnackbarResult: Sendable, Hashable {
    /// The action label was tapped.
    case actionPerformed
    /// It timed out, was dismissed, or the task showing it was cancelled.
    case dismissed
}

/// What a snackbar has to say. Compose's `SnackbarVisuals`.
///
/// Implement it to send something of your own through the queue, and draw it with a host's `snackbar`
/// closure:
///
/// ```swift
/// struct UploadFailed: ExpressiveSnackbarVisuals {
///     let message: LocalizedStringKey = "The upload failed"
///     let actionLabel: LocalizedStringKey? = "Retry"
///     let fileName: String
/// }
///
/// ExpressiveSnackbarHost(snackbars) { data in
///     if let failure = data.visuals as? UploadFailed {
///         UploadFailedSnackbar(failure, retry: data.performAction)
///     } else {
///         ExpressiveSnackbar(data)
///     }
/// }
/// ```
public protocol ExpressiveSnackbarVisuals {
    /// One line of text, two at the outside.
    var message: LocalizedStringKey { get }
    /// The one thing to do about it, or nil.
    var actionLabel: LocalizedStringKey? { get }
    /// Whether to draw the close button.
    var withDismissAction: Bool { get }
    var duration: ExpressiveSnackbarDuration { get }
}

public extension ExpressiveSnackbarVisuals {
    var actionLabel: LocalizedStringKey? { nil }
    var withDismissAction: Bool { false }
    /// Compose's default: ``ExpressiveSnackbarDuration/short`` with no action and
    /// ``ExpressiveSnackbarDuration/indefinite`` with one.
    var duration: ExpressiveSnackbarDuration { actionLabel == nil ? .short : .indefinite }
}

/// One snackbar, as the host is showing it.
///
/// A call site that draws its own snackbar reads the message off this and calls
/// ``performAction()`` or ``dismiss()`` to end it — which is what resumes the `showSnackbar` that
/// is waiting on the result.
@MainActor
public struct ExpressiveSnackbarData: Identifiable {
    public let id: UUID
    /// What `showSnackbar` was given, for a host that draws more than the message.
    public let visuals: any ExpressiveSnackbarVisuals

    public var message: LocalizedStringKey { visuals.message }
    public var actionLabel: LocalizedStringKey? { visuals.actionLabel }
    /// Whether to draw the close button.
    public var withDismissAction: Bool { visuals.withDismissAction }
    public var duration: ExpressiveSnackbarDuration { visuals.duration }

    private let finish: (ExpressiveSnackbarResult) -> Void

    init(id: UUID, visuals: any ExpressiveSnackbarVisuals, finish: @escaping (ExpressiveSnackbarResult) -> Void) {
        self.id = id
        self.visuals = visuals
        self.finish = finish
    }

    /// Ends the snackbar with ``ExpressiveSnackbarResult/actionPerformed``.
    public func performAction() { finish(.actionPerformed) }

    /// Ends the snackbar with ``ExpressiveSnackbarResult/dismissed``.
    public func dismiss() { finish(.dismissed) }
}

/// The colours of a snackbar. Whatever is left nil comes from the theme.
public struct ExpressiveSnackbarColors: Equatable, Sendable {
    /// `inverseSurface`.
    public var container: Color?
    /// `inverseOnSurface`.
    public var content: Color?
    /// `inversePrimary`.
    public var action: Color?
    /// `inverseOnSurface`.
    public var dismissAction: Color?

    public init(container: Color? = nil, content: Color? = nil, action: Color? = nil, dismissAction: Color? = nil) {
        self.container = container
        self.content = content
        self.action = action
        self.dismissAction = dismissAction
    }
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
    @Environment(\.expressiveColors) private var themeColors
    @Environment(\.expressiveCorners) private var corners

    private let content: AnyView
    private let action: AnyView?
    private let dismissAction: AnyView?
    private let isStacked: Bool
    private let colors: ExpressiveSnackbarColors
    private let shape: ExpressiveCornerShape?
    /// Of the close button drawn here. A close button of the caller's has its own.
    private let close: (label: LocalizedStringKey, action: () -> Void)?

    /// Draws the snackbar a host is showing. Tapping its action or its close button ends it, which
    /// is what resumes the `showSnackbar` waiting on the result.
    ///
    /// - Parameters:
    ///   - data: The snackbar the host is showing.
    ///   - actionOnNewLine: Puts the action under the message instead of beside it, which is what a
    ///     long action label needs — Compose's parameter of the same name. A snackbar with no action
    ///     is one row either way.
    ///   - colors: Whatever is nil comes from the theme.
    ///   - shape: Nil for the theme's extra small corner.
    ///   - dismissLabel: What the close button's tooltip says, and VoiceOver.
    public init(
        _ data: ExpressiveSnackbarData,
        actionOnNewLine: Bool = false,
        colors: ExpressiveSnackbarColors = ExpressiveSnackbarColors(),
        shape: ExpressiveCornerShape? = nil,
        dismissLabel: LocalizedStringKey = "Dismiss"
    ) {
        self.init(
            message: data.message,
            actionLabel: data.actionLabel,
            withDismissAction: data.withDismissAction,
            actionOnNewLine: actionOnNewLine,
            colors: colors,
            shape: shape,
            dismissLabel: dismissLabel,
            action: { data.performAction() },
            onDismiss: { data.dismiss() }
        )
    }

    /// Draws a snackbar from its parts, with no host behind it.
    ///
    /// It is for the cases where the queue would be in the way: a snackbar that is simply part of a
    /// layout, a preview, or a still. A snackbar that *appears* in response to something wants the
    /// host, which is what times it out and keeps two of them apart.
    ///
    /// - Parameters:
    ///   - message: One line of text, two at the outside.
    ///   - actionLabel: The one thing to do about it, drawn as a text button.
    ///   - withDismissAction: Draws a close button, which calls `onDismiss`.
    ///   - actionOnNewLine: Puts the action under the message instead of beside it.
    ///   - colors: Whatever is nil comes from the theme.
    ///   - shape: Nil for the theme's extra small corner.
    ///   - dismissLabel: What the close button's tooltip says, and VoiceOver.
    ///   - action: Run when the action label is tapped.
    ///   - onDismiss: Run when the close button is tapped.
    public init(
        message: LocalizedStringKey,
        actionLabel: LocalizedStringKey? = nil,
        withDismissAction: Bool = false,
        actionOnNewLine: Bool = false,
        colors: ExpressiveSnackbarColors = ExpressiveSnackbarColors(),
        shape: ExpressiveCornerShape? = nil,
        dismissLabel: LocalizedStringKey = "Dismiss",
        action: @escaping () -> Void = {},
        onDismiss: @escaping () -> Void = {}
    ) {
        content = AnyView(Text(message).expressiveTextStyle(\.bodyMedium))
        self.action = actionLabel.map { label in AnyView(Button(action: action) { Text(label) }) }
        dismissAction = nil
        isStacked = actionOnNewLine
        self.colors = colors
        self.shape = shape
        close = withDismissAction ? (dismissLabel, onDismiss) : nil
    }

    /// Draws a snackbar around content of your own. Compose's `Snackbar` overload with slots.
    ///
    /// ```swift
    /// ExpressiveSnackbar {
    ///     Text(verbatim: "\(file.name) was uploaded")
    /// } action: {
    ///     Button("Show") { show(file) }
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - actionOnNewLine: Puts the action under the content instead of beside it.
    ///   - colors: Whatever is nil comes from the theme.
    ///   - shape: Nil for the theme's extra small corner.
    ///   - content: One line of text, two at the outside.
    ///   - action: One button, drawn as a text button in `inversePrimary` unless it has a style of
    ///     its own.
    ///   - dismissAction: A way out, at the trailing end.
    public init<Content: View, Action: View, DismissAction: View>(
        actionOnNewLine: Bool = false,
        colors: ExpressiveSnackbarColors = ExpressiveSnackbarColors(),
        shape: ExpressiveCornerShape? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder action: () -> Action = { EmptyView() },
        @ViewBuilder dismissAction: () -> DismissAction = { EmptyView() }
    ) {
        self.content = AnyView(
            VStack(alignment: .leading, spacing: 0, content: content).expressiveSlotTextStyle(\.bodyMedium)
        )
        self.action = Action.self == EmptyView.self ? nil : AnyView(action())
        self.dismissAction = DismissAction.self == EmptyView.self ? nil : AnyView(dismissAction())
        isStacked = actionOnNewLine
        self.colors = colors
        self.shape = shape
        close = nil
    }

    public var body: some View {
        ExpressiveSnackbarLayout(isStacked: isStacked) {
            content
                .expressiveContentColor(colors.content ?? themeColors.inverseOnSurface)
                .multilineTextAlignment(.leading)
                // Read first. The buttons are taller, and would come before it by where they begin.
                .accessibilitySortPriority(1)
                .modifier(ExpressiveSnackbarExitAction())
                .layoutValue(key: ExpressiveSnackbarPartKey.self, value: .content)
            if let action {
                action
                    .expressiveContentColor(colors.action ?? themeColors.inversePrimary)
                    .buttonStyle(ExpressiveSlotButtonStyle())
                    .layoutValue(key: ExpressiveSnackbarPartKey.self, value: .action)
            }
            if let close {
                ExpressiveCloseButton(label: close.label, color: dismissColor, action: close.action)
                    .expressiveTooltip(close.label)
                    .layoutValue(key: ExpressiveSnackbarPartKey.self, value: .dismissAction)
            } else if let dismissAction {
                dismissAction
                    .expressiveContentColor(dismissColor)
                    .layoutValue(key: ExpressiveSnackbarPartKey.self, value: .dismissAction)
            }
        }
        .background {
            // `SnackbarTokens.ContainerElevation` is level 3. The shadow goes on the container's shape
            // rather than on the snackbar as a whole: `shadow` applies to everything a view draws, so
            // casting it from the outside gives every glyph a shadow of its own.
            (shape ?? ExpressiveCornerShape(corners.extraSmall))
                .fill(colors.container ?? themeColors.inverseSurface)
                .expressiveElevation(.level3)
        }
        // The message is one element to a screen reader, and the action a button of its own.
        .accessibilityElement(children: .contain)
    }

    private var dismissColor: Color { colors.dismissAction ?? themeColors.inverseOnSurface }
}

private struct ExpressiveSnackbarExitAction: ViewModifier {
    @Environment(\.expressiveSnackbarExit) private var exit

    func body(content: Content) -> some View {
        if let exit {
            content.accessibilityAction(named: Text(exit.label), exit.action)
        } else {
            content
        }
    }
}

// MARK: - Layout

enum ExpressiveSnackbarPart {
    case content, action, dismissAction
}

struct ExpressiveSnackbarPartKey: LayoutValueKey {
    static let defaultValue = ExpressiveSnackbarPart.content
}

/// Where a snackbar puts its parts. Ported from `LegacyOneRowSnackbar` and
/// `LegacyNewLineButtonSnackbar` in `Snackbar.kt`, which are what Compose runs: the newer pair beside
/// them waits behind `isSnackbarStylingFixEnabled`.
struct ExpressiveSnackbarLayout: Layout {
    /// The action on a line of its own, under the content. Without an action there is one row either way.
    let isStacked: Bool

    /// `ContainerMaxWidth`. Wider than this a line of text is no longer glanceable. In one row it is
    /// the content and buttons that it limits, inside the padding.
    static let maxWidth: CGFloat = 600
    /// `SnackbarTokens.SingleLineContainerHeight` and `TwoLinesContainerHeight`.
    static let singleLineHeight: CGFloat = 48
    static let twoLineHeight: CGFloat = 68
    /// `HeightToFirstLine`: from the top to the first line's baseline, once there are two.
    static let firstBaseline: CGFloat = 30
    /// `HorizontalSpacing`.
    static let leadingPadding: CGFloat = 16
    /// `HorizontalSpacingButtonSide` and `TextEndExtraSpacing`. A close button needs neither: it is a
    /// 48pt target around a 24pt icon, and brings its own.
    static let trailingPadding: CGFloat = 8
    /// `LegacySnackbarVerticalPadding`.
    static let contentPadding: CGFloat = 6
    /// `LongButtonVerticalOffset`: from the last baseline to the button under it.
    static let baselineToButton: CGFloat = 12
    /// `SeparateButtonExtraY`.
    static let bottomPadding: CGFloat = 2

    /// The frames of the parts, in order, and the size of the whole.
    struct Arrangement: Equatable {
        var size: CGSize
        var frames: [CGRect]
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrangement(of: subviews, in: proposal.width).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames = arrangement(of: subviews, in: bounds.width).frames
        for (subview, frame) in zip(subviews, frames) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    /// - Parameter width: What is offered. The snackbar takes all of it up to its limit; nil is asked
    ///   for its ideal, which is that limit.
    private func arrangement(of subviews: Subviews, in width: CGFloat?) -> Arrangement {
        let index = { (part: ExpressiveSnackbarPart) in
            subviews.firstIndex { $0[ExpressiveSnackbarPartKey.self] == part }
        }
        guard let content = index(.content) else { return Arrangement(size: .zero, frames: []) }
        let action = index(.action)
        let dismiss = index(.dismissAction)
        let trailing = dismiss == nil ? Self.trailingPadding : 0
        let row = min((width ?? .infinity) - Self.leadingPadding - trailing, Self.maxWidth)
        // A label that is longer than the snackbar wraps, and does not run off the end of it.
        let offer = ProposedViewSize(width: max(row, 0), height: nil)
        let actionSize = action.map { subviews[$0].sizeThatFits(offer) } ?? .zero
        let dismissSize = dismiss.map { subviews[$0].sizeThatFits(offer) } ?? .zero
        var frames = [CGRect](repeating: .zero, count: subviews.count)

        func measureContent(width: CGFloat) -> ViewDimensions {
            subviews[content].dimensions(in: ProposedViewSize(width: max(width, 0), height: nil))
        }

        if isStacked, action != nil {
            let width = min(width ?? .infinity, Self.maxWidth)
            let text = measureContent(width: width - Self.leadingPadding - Self.trailingPadding)
            let top = max(Self.firstBaseline - text[.firstTextBaseline], 0)
            let under = max(Self.baselineToButton - (text.height - text[.lastTextBaseline]), 0)
            let buttonsY = top + text.height + under
            let buttonsHeight = max(actionSize.height, dismissSize.height)
            frames[content] = CGRect(x: Self.leadingPadding, y: top, width: text.width, height: text.height)
            let dismissX = width - trailing - dismissSize.width
            if let dismiss { frames[dismiss] = CGRect(origin: CGPoint(x: dismissX, y: buttonsY), size: dismissSize) }
            if let action {
                frames[action] = CGRect(origin: CGPoint(x: dismissX - actionSize.width, y: buttonsY), size: actionSize)
            }
            return Arrangement(
                size: CGSize(width: width, height: buttonsY + buttonsHeight + Self.bottomPadding), frames: frames
            )
        }

        let text = measureContent(
            width: row - actionSize.width - dismissSize.width - (dismiss == nil ? Self.trailingPadding : 0)
        )
        let buttonsHeight = max(actionSize.height, dismissSize.height)
        let isOneLine = text[.lastTextBaseline] - text[.firstTextBaseline] < 1
        let height: CGFloat
        let textY: CGFloat
        let actionY: CGFloat
        if isOneLine {
            // Compose's height has nothing to do with the text. Here text grows with the reader's
            // setting, further than the 48 allows for.
            height = max(Self.singleLineHeight, buttonsHeight, text.height + 2 * Self.contentPadding)
            textY = (height - text.height) / 2
            // The two are set in different roles, and it is their baselines that line up.
            let actionBaseline = action.map { subviews[$0].dimensions(in: offer)[.firstTextBaseline] } ?? 0
            actionY = min(max(textY + text[.firstTextBaseline] - actionBaseline, 0), height - actionSize.height)
        } else {
            textY = max(Self.firstBaseline - text[.firstTextBaseline], 0)
            height = max(Self.twoLineHeight, buttonsHeight, textY + text.height + Self.contentPadding)
            actionY = (height - actionSize.height) / 2
        }
        let dismissX = Self.leadingPadding + row - dismissSize.width
        frames[content] = CGRect(x: Self.leadingPadding, y: textY, width: text.width, height: text.height)
        if let dismiss {
            frames[dismiss] = CGRect(
                origin: CGPoint(x: dismissX, y: (height - dismissSize.height) / 2), size: dismissSize
            )
        }
        if let action {
            frames[action] = CGRect(origin: CGPoint(x: dismissX - actionSize.width, y: actionY), size: actionSize)
        }
        return Arrangement(size: CGSize(width: Self.leadingPadding + row + trailing, height: height), frames: frames)
    }
}
