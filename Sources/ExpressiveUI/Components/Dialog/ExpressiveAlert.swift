import SwiftUI

public extension View {
    /// Shows Material's alert dialog: a title, a message, and the buttons that answer it. Compose's
    /// `AlertDialog`, called the way SwiftUI's own `alert` is.
    ///
    /// ```swift
    /// .expressiveAlert("Discard draft?", isPresented: $isDiscarding) {
    ///     Button("Discard") { store.discard(draft) }
    ///     Button("Cancel") {}
    /// } message: {
    ///     Text("What you have written so far will be gone.")
    /// }
    /// ```
    ///
    /// Write the confirming button first. It goes at the trailing end, with the one that dismisses
    /// before it; where the two do not fit side by side they are stacked and it goes on top.
    ///
    /// The buttons are text buttons, and pressing one closes the alert once its action has run, as in
    /// SwiftUI's own. A button given a `buttonStyle` of its own is left alone: it closes the alert
    /// only if its action sets `isPresented`.
    ///
    /// - Parameters:
    ///   - title: A question or a statement, in a few words.
    ///   - isPresented: Set false to take the alert away.
    ///   - icon: Drawn at 24pt over the title, which is then centred under it.
    ///   - dismissal: What sends the alert away besides its buttons. Pass `[]` for one that has to be
    ///     answered.
    ///   - colors: Whatever is nil comes from the theme.
    ///   - shape: Nil for the theme's extra large corner.
    ///   - paneTitle: What VoiceOver says as it enters the alert, before the title.
    ///   - onDismissRequest: Called on a tap outside or the Escape key instead of setting
    ///     `isPresented` false.
    ///   - actions: One button or two, the confirming one first. Write them one after the other and not
    ///     in a stack: the dialog places them, and has to tell them apart.
    ///   - message: The supporting text. It scrolls when there is more of it than fits, with the
    ///     title and the buttons staying where they are.
    func expressiveAlert<Actions: View, Message: View>(
        _ title: LocalizedStringKey,
        isPresented: Binding<Bool>,
        icon: Image? = nil,
        dismissal: ExpressiveDialogDismissal = .all,
        colors: ExpressiveDialogColors = ExpressiveDialogColors(),
        shape: ExpressiveCornerShape? = nil,
        paneTitle: LocalizedStringKey = "Dialog",
        onDismissRequest: (() -> Void)? = nil,
        @ViewBuilder actions: () -> Actions,
        @ViewBuilder message: () -> Message = { EmptyView() }
    ) -> some View {
        expressiveAlert(
            Text(title), isPresented: isPresented, icon: icon, dismissal: dismissal, colors: colors, shape: shape,
            paneTitle: paneTitle, onDismissRequest: onDismissRequest, actions: actions, message: message
        )
    }

    /// Shows Material's alert dialog with a title you have already made a `Text` of: a name out of a
    /// document, or a string that is not in the catalogue. Nil for no title.
    func expressiveAlert<Actions: View, Message: View>(
        _ title: Text?,
        isPresented: Binding<Bool>,
        icon: Image? = nil,
        dismissal: ExpressiveDialogDismissal = .all,
        colors: ExpressiveDialogColors = ExpressiveDialogColors(),
        shape: ExpressiveCornerShape? = nil,
        paneTitle: LocalizedStringKey = "Dialog",
        onDismissRequest: (() -> Void)? = nil,
        @ViewBuilder actions: () -> Actions,
        @ViewBuilder message: () -> Message = { EmptyView() }
    ) -> some View {
        let alert = ExpressiveAlertContent(
            title: title, icon: icon, colors: colors, shape: shape, message: message(), actions: actions(),
            close: { isPresented.wrappedValue = false }
        )
        return expressiveDialogWindow(
            isPresented: isPresented, dismissal: dismissal, paneTitle: paneTitle, onDismissRequest: onDismissRequest
        ) {
            alert
        }
    }
}

/// The alert itself, without the window. `AlertDialogContent`.
struct ExpressiveAlertContent<Message: View, Actions: View>: View {
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.expressiveColors) private var themeColors

    let title: Text?
    var icon: Image?
    var colors = ExpressiveDialogColors()
    var shape: ExpressiveCornerShape?
    /// False only for a still: `ImageRenderer` cannot draw a scroll view.
    var scrolls = true
    let message: Message
    let actions: Actions
    var close: () -> Void = {}

    var body: some View {
        ExpressiveDialogContainer(color: colors.container, contentColor: colors.content, shape: shape) {
            if scrollsAsOne {
                ScrollView { parts }.expressiveBouncesOnlyWhenScrollable()
            } else {
                parts
            }
        }
    }

    /// With the largest text the title and the buttons may be more than fits by themselves, and a button
    /// that is out of reach leaves no way to answer.
    private var scrollsAsOne: Bool { scrolls && textSize.isAccessibilitySize }

    private var parts: some View {
        ExpressiveAlertLayout(centresTitle: icon != nil, fillsWidth: scrollsAsOne) {
            if let icon {
                icon
                    .expressiveIconSize(24)
                    .expressiveContentColor(colors.icon ?? themeColors.secondary)
                    // It only illustrates the title, and a symbol would read its own name out.
                    .accessibilityHidden(true)
                    .layoutValue(key: ExpressiveAlertPartKey.self, value: .icon)
            }
            if let title {
                title
                    .expressiveTextStyle(\.headlineSmall)
                    .foregroundStyle(colors.title ?? themeColors.onSurface)
                    .multilineTextAlignment(icon == nil ? .leading : .center)
                    .accessibilityAddTraits(.isHeader)
                    .layoutValue(key: ExpressiveAlertPartKey.self, value: .title)
            }
            _VariadicView.Tree(ExpressiveAlertMessage(scrolls: scrolls && !scrollsAsOne)) { message }
                .expressiveContentColor(colors.content ?? themeColors.onSurfaceVariant)
                .layoutValue(key: ExpressiveAlertPartKey.self, value: .message)
            ExpressiveDialogButtons { ExpressiveDismissingButtons(dismiss: close) { actions } }
                // `DialogTokens.ActionLabelTextColor`.
                .expressiveContentColor(themeColors.primary)
                .layoutValue(key: ExpressiveAlertPartKey.self, value: .buttons)
        }
    }
}

/// The message in its style, or no view at all where there turns out to be none: `if let detail` in the
/// slot must not leave a gap when there is no detail.
private struct ExpressiveAlertMessage: _VariadicView_MultiViewRoot {
    let scrolls: Bool

    @ViewBuilder func body(children: _VariadicView.Children) -> some View {
        if !children.isEmpty {
            let text = VStack(alignment: .leading, spacing: 0) { children }
                .expressiveSlotTextStyle(\.bodyMedium)
                .multilineTextAlignment(.leading)
            if scrolls {
                ScrollView { text.frame(maxWidth: .infinity, alignment: .leading) }
                    .expressiveBouncesOnlyWhenScrollable()
            } else {
                text
            }
        }
    }
}

// MARK: - Layout

enum ExpressiveAlertPart {
    case icon, title, message, buttons

    /// `IconPadding`, `TitlePadding` and `AlertDialogDefaults.textPadding`, all of it below the part.
    var spaceBelow: CGFloat {
        switch self {
        case .icon, .title: return 16
        case .message: return 24
        case .buttons: return 0
        }
    }
}

struct ExpressiveAlertPartKey: LayoutValueKey {
    static let defaultValue = ExpressiveAlertPart.message
}

/// A column inside `AlertDialogDefaults.dialogPadding`, in which only the message gives way: it is the
/// one with `weight(1f, fill = false)`, so the title and the buttons are measured first and it gets
/// what they leave.
struct ExpressiveAlertLayout: Layout {
    static let padding: CGFloat = 24

    /// Under an icon the title is centred too.
    let centresTitle: Bool
    /// Takes the width it is offered, for one that is in a scroll view and is only ever offered that.
    var fillsWidth = false

    private struct Row {
        let part: ExpressiveAlertPart
        let subview: LayoutSubview
        var size: CGSize
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let room = proposal.width.map { max($0 - 2 * Self.padding, 0) } ?? .infinity
        let width = subviews.map { subview in
            // A scroll view takes whatever width it is offered. What is in it is what counts.
            subview[ExpressiveAlertPartKey.self] == .message
                ? min(subview.sizeThatFits(.unspecified).width, room)
                : subview.expressiveFittingWidth(min: 0, max: room)
        }.max() ?? 0
        let rows = rows(of: subviews, width: width, height: proposal.height)
        let size = CGSize(width: width + 2 * Self.padding, height: Self.height(of: rows) + 2 * Self.padding)
        // Given both sides, the dialog's size is settled, and the least width may be more than this asks.
        guard let width = proposal.width, fillsWidth || proposal.height != nil else { return size }
        return CGSize(width: max(size.width, width), height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let inside = bounds.insetBy(dx: Self.padding, dy: Self.padding)
        var y = inside.minY
        for row in rows(of: subviews, width: inside.width, height: bounds.height) {
            let isCentred = row.part == .icon || (row.part == .title && centresTitle)
            let x: CGFloat
            switch row.part {
            case .buttons: x = inside.maxX - row.size.width
            default: x = isCentred ? inside.midX - row.size.width / 2 : inside.minX
            }
            row.subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(row.size))
            y += row.size.height + row.part.spaceBelow
        }
    }

    private static func height(of rows: [Row]) -> CGFloat {
        rows.reduce(0) { $0 + $1.size.height + $1.part.spaceBelow }
    }

    private func rows(of subviews: Subviews, width: CGFloat, height: CGFloat?) -> [Row] {
        var rows = subviews.map { subview -> Row in
            let part = subview[ExpressiveAlertPartKey.self]
            var size = subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
            if part == .message { size.width = width }
            return Row(part: part, subview: subview, size: size)
        }
        guard let height, height.isFinite, let message = rows.firstIndex(where: { $0.part == .message }) else { return rows }
        let excess = Self.height(of: rows) + 2 * Self.padding - height
        if excess > 0 { rows[message].size.height = max(rows[message].size.height - excess, 0) }
        return rows
    }
}

/// A dialog's buttons, from the trailing end inwards, on as many rows as they need.
/// Ported from `AlertDialogFlowRow` in `AlertDialog.kt`, which every dialog's buttons are laid out by.
///
/// The first button is the confirming one. Compose lays the row out in the opposite direction to the
/// text, which is what puts the same first child last in a row and first in a stack.
struct ExpressiveDialogButtons<Content: View>: View {
    @Environment(\.expressiveMinimumInteractiveSize) private var minimumSize

    @ViewBuilder let content: Content

    var body: some View {
        ExpressiveDialogButtonFlow(rowSpacing: Self.rowSpacing(minimumSize: minimumSize)) { content }
    }

    /// `ButtonsCrossAxisSpacing` is 8, less what two 40pt buttons already keep apart by taking up 48
    /// each.
    static func rowSpacing(minimumSize: CGFloat) -> CGFloat {
        min(max(8 - (minimumSize - 40), 0), 8)
    }
}

struct ExpressiveDialogButtonFlow: Layout {
    /// `ButtonsMainAxisSpacing`.
    var spacing: CGFloat = 8
    var rowSpacing: CGFloat = 0

    private struct Line {
        var items: [(subview: LayoutSubview, size: CGSize)] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let lines = lines(of: subviews, width: proposal.width ?? .infinity)
        return CGSize(
            width: lines.map(\.width).max() ?? 0,
            height: lines.reduce(0) { $0 + $1.height } + rowSpacing * CGFloat(max(lines.count - 1, 0))
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for line in lines(of: subviews, width: bounds.width) {
            var x = bounds.maxX
            for item in line.items {
                item.subview.place(
                    at: CGPoint(x: x, y: y), anchor: .topTrailing, proposal: ProposedViewSize(item.size)
                )
                x -= item.size.width + spacing
            }
            y += line.height + rowSpacing
        }
    }

    private func lines(of subviews: Subviews, width: CGFloat) -> [Line] {
        var lines: [Line] = []
        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: width.isFinite ? width : nil, height: nil))
            // Half a point of grace: a row is asked for at the width it reported, and rounding must not
            // be what breaks it in two.
            if var line = lines.last, line.width + spacing + size.width <= width + 0.5 {
                line.items.append((subview, size))
                line.width += spacing + size.width
                line.height = max(line.height, size.height)
                lines[lines.count - 1] = line
            } else {
                lines.append(Line(items: [(subview, size)], width: size.width, height: size.height))
            }
        }
        return lines
    }
}
