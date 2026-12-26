import SwiftUI

/// The colours of a tooltip. Whatever is left nil comes from the theme.
public struct ExpressiveTooltipColors: Equatable, Sendable {
    /// `inverseSurface`, or `surfaceContainer` for a rich tooltip.
    public var container: Color?
    /// `inverseOnSurface`, or `onSurfaceVariant` for a rich tooltip.
    public var content: Color?
    /// `onSurfaceVariant`. Only a rich tooltip has one.
    public var title: Color?
    /// `primary`. Only a rich tooltip has one.
    public var action: Color?

    public init(container: Color? = nil, content: Color? = nil, title: Color? = nil, action: Color? = nil) {
        self.container = container
        self.content = content
        self.title = title
        self.action = action
    }
}

public extension View {
    /// Gives a control a name that comes up beside it when it is held, hovered over or focused.
    /// Compose's `PlainTooltip` in a `TooltipBox`.
    ///
    /// ```swift
    /// Button(action: favourite) { Image(systemName: "heart") }
    ///     .accessibilityLabel("Add to favourites")
    ///     .expressiveTooltip("Add to favourites")
    /// ```
    ///
    /// For a button that is only an icon: a word or two, and the same ones VoiceOver reads. Anything
    /// that has to be read belongs on the page, or in
    /// `expressiveRichTooltip`.
    ///
    /// Holding a button brings the tooltip up after four tenths of a second, and letting go again does
    /// not press the button. A tap is still a tap.
    ///
    /// - Parameters:
    ///   - text: What the tooltip says.
    ///   - position: Where it goes, given the room.
    ///   - caret: ``ExpressiveTooltipCaret/standard`` for a tooltip that points at its control.
    ///   - state: For showing the tooltip from code, or keeping it up. See
    ///     ``ExpressiveTooltipState``.
    ///   - colors: Whatever is nil comes from the theme.
    ///   - shape: Nil for the theme's extra small corner.
    ///   - maxWidth: Where the text wraps. `TooltipDefaults.plainTooltipMaxWidth`.
    ///   - spacing: Between the tooltip and the control.
    ///   - allowsUserInput: False for a tooltip that only comes up when `state` is told to.
    ///   - accessibilityActionLabel: What VoiceOver calls the action that brings the tooltip up.
    ///   - paneTitle: What VoiceOver says as it enters the tooltip.
    func expressiveTooltip(
        _ text: LocalizedStringKey,
        position: ExpressiveTooltipPosition = .above,
        caret: ExpressiveTooltipCaret? = nil,
        state: ExpressiveTooltipState? = nil,
        colors: ExpressiveTooltipColors = ExpressiveTooltipColors(),
        shape: ExpressiveCornerShape? = nil,
        maxWidth: CGFloat = 200,
        spacing: CGFloat = 4,
        allowsUserInput: Bool = true,
        accessibilityActionLabel: LocalizedStringKey = "Show tooltip",
        paneTitle: LocalizedStringKey = "Tooltip"
    ) -> some View {
        expressiveTooltip(
            Text(text), position: position, caret: caret, state: state, colors: colors, shape: shape,
            maxWidth: maxWidth, spacing: spacing, allowsUserInput: allowsUserInput,
            accessibilityActionLabel: accessibilityActionLabel, paneTitle: paneTitle
        )
    }

    /// Gives a control a tooltip with a text you have already made: a name out of a document, or a
    /// string that is not in the catalogue.
    func expressiveTooltip(
        _ text: Text,
        position: ExpressiveTooltipPosition = .above,
        caret: ExpressiveTooltipCaret? = nil,
        state: ExpressiveTooltipState? = nil,
        colors: ExpressiveTooltipColors = ExpressiveTooltipColors(),
        shape: ExpressiveCornerShape? = nil,
        maxWidth: CGFloat = 200,
        spacing: CGFloat = 4,
        allowsUserInput: Bool = true,
        accessibilityActionLabel: LocalizedStringKey = "Show tooltip",
        paneTitle: LocalizedStringKey = "Tooltip"
    ) -> some View {
        modifier(
            ExpressiveTooltipModifier(
                state: state, isPersistent: false, position: position, caret: caret, spacing: spacing,
                allowsUserInput: allowsUserInput, hasAction: false,
                actionLabel: accessibilityActionLabel, paneTitle: paneTitle, announcement: [text],
                tooltip: { _ in
                    ExpressivePlainTooltip(text: text, colors: colors, shape: shape, caret: caret, maxWidth: maxWidth)
                }
            )
        )
    }

    /// Gives a control an explanation of its own: a sentence or two, under a title if it needs one,
    /// with one thing to do about it. Compose's `RichTooltip` in a `TooltipBox`.
    ///
    /// ```swift
    /// PermissionsButton()
    ///     .expressiveRichTooltip("Permissions", text: "Location is off for this app.") {
    ///         Button("Open settings") { openSettings() }
    ///     }
    /// ```
    ///
    /// It comes up as `expressiveTooltip` does. With an action it stays until it is answered or
    /// dismissed, since a button that leaves after a second and a half cannot be reached; pass a
    /// `state` of your own to decide otherwise. Pressing the action closes the tooltip.
    ///
    /// - Parameters:
    ///   - title: A word or two over the text, or nil.
    ///   - text: What the tooltip says.
    ///   - position: Where it goes, given the room.
    ///   - caret: ``ExpressiveTooltipCaret/standard`` for a tooltip that points at its control.
    ///   - state: For showing the tooltip from code, or keeping it up. See
    ///     ``ExpressiveTooltipState``.
    ///   - colors: Whatever is nil comes from the theme.
    ///   - shape: Nil for the theme's medium corner.
    ///   - maxWidth: Where the text wraps. `TooltipDefaults.richTooltipMaxWidth`.
    ///   - spacing: Between the tooltip and the control.
    ///   - allowsUserInput: False for a tooltip that only comes up when `state` is told to.
    ///   - accessibilityActionLabel: What VoiceOver calls the action that brings the tooltip up.
    ///   - paneTitle: What VoiceOver says as it enters the tooltip.
    ///   - action: One button, drawn as a text button.
    func expressiveRichTooltip<Action: View>(
        _ title: LocalizedStringKey? = nil,
        text: LocalizedStringKey,
        position: ExpressiveTooltipPosition = .above,
        caret: ExpressiveTooltipCaret? = nil,
        state: ExpressiveTooltipState? = nil,
        colors: ExpressiveTooltipColors = ExpressiveTooltipColors(),
        shape: ExpressiveCornerShape? = nil,
        maxWidth: CGFloat = 320,
        spacing: CGFloat = 4,
        allowsUserInput: Bool = true,
        accessibilityActionLabel: LocalizedStringKey = "Show tooltip",
        paneTitle: LocalizedStringKey = "Tooltip",
        @ViewBuilder action: () -> Action = { EmptyView() }
    ) -> some View {
        expressiveRichTooltip(
            title: title.map { Text($0) }, text: Text(text), position: position, caret: caret, state: state,
            colors: colors, shape: shape, maxWidth: maxWidth, spacing: spacing, allowsUserInput: allowsUserInput,
            accessibilityActionLabel: accessibilityActionLabel, paneTitle: paneTitle, action: action
        )
    }

    /// Gives a control a rich tooltip with texts you have already made.
    func expressiveRichTooltip<Action: View>(
        title: Text?,
        text: Text,
        position: ExpressiveTooltipPosition = .above,
        caret: ExpressiveTooltipCaret? = nil,
        state: ExpressiveTooltipState? = nil,
        colors: ExpressiveTooltipColors = ExpressiveTooltipColors(),
        shape: ExpressiveCornerShape? = nil,
        maxWidth: CGFloat = 320,
        spacing: CGFloat = 4,
        allowsUserInput: Bool = true,
        accessibilityActionLabel: LocalizedStringKey = "Show tooltip",
        paneTitle: LocalizedStringKey = "Tooltip",
        @ViewBuilder action: () -> Action = { EmptyView() }
    ) -> some View {
        let action = action()
        let hasAction = Action.self != EmptyView.self
        return modifier(
            ExpressiveTooltipModifier(
                state: state, isPersistent: hasAction, position: position, caret: caret, spacing: spacing,
                allowsUserInput: allowsUserInput, hasAction: hasAction,
                actionLabel: accessibilityActionLabel, paneTitle: paneTitle,
                announcement: [title, text].compactMap { $0 },
                tooltip: { dismiss in
                    ExpressiveRichTooltip(
                        title: title, text: text, colors: colors, shape: shape, caret: caret,
                        maxWidth: maxWidth, dismiss: dismiss, action: action
                    )
                }
            )
        )
    }
}

// MARK: - The tooltips

/// `PlainTooltip`: a word or two on the inverse surface.
struct ExpressivePlainTooltip: View {
    @Environment(\.expressiveColors) private var themeColors
    @Environment(\.expressiveCorners) private var corners

    let text: Text
    var colors = ExpressiveTooltipColors()
    var shape: ExpressiveCornerShape?
    var caret: ExpressiveTooltipCaret?
    var maxWidth: CGFloat = 200

    var body: some View {
        ExpressiveTooltipBounds(maxWidth: maxWidth) {
            text
                .expressiveTextStyle(\.bodySmall)
                .multilineTextAlignment(.leading)
                // `PlainTooltipContentPadding`.
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
        }
        .expressiveContentColor(colors.content ?? themeColors.inverseOnSurface)
        .modifier(
            ExpressiveTooltipSurface(
                color: colors.container ?? themeColors.inverseSurface,
                shape: shape ?? ExpressiveCornerShape(corners.extraSmall),
                caret: caret, elevation: .level0
            )
        )
    }
}

/// `RichTooltip`: a title, a text and an action on a surface of their own.
struct ExpressiveRichTooltip<Action: View>: View {
    @Environment(\.expressiveColors) private var themeColors
    @Environment(\.expressiveCorners) private var corners

    let title: Text?
    let text: Text
    var colors = ExpressiveTooltipColors()
    var shape: ExpressiveCornerShape?
    var caret: ExpressiveTooltipCaret?
    var maxWidth: CGFloat = 320
    var dismiss: () -> Void = {}
    let action: Action

    private var hasAction: Bool { Action.self != EmptyView.self }

    var body: some View {
        ExpressiveTooltipBounds(maxWidth: maxWidth) {
            VStack(alignment: .leading, spacing: 0) {
                if let title {
                    // `HeightToSubheadFirstLine`.
                    ExpressiveBaselinePadding(top: 28) {
                        title.expressiveTextStyle(\.titleSmall)
                    }
                    .foregroundStyle(colors.title ?? themeColors.onSurfaceVariant)
                    .accessibilityAddTraits(.isHeader)
                }
                supportingText
                    .foregroundStyle(colors.content ?? themeColors.onSurfaceVariant)
                if hasAction {
                    ExpressiveDismissingButtons(dismiss: dismiss) { action }
                        .expressiveContentColor(colors.action ?? themeColors.primary)
                        // `ActionLabelBottomPadding` inside `ActionLabelMinHeight`.
                        .padding(.bottom, 8)
                        .frame(minHeight: 36)
                }
            }
            .multilineTextAlignment(.leading)
            // `RichTooltipHorizontalPadding`.
            .padding(.horizontal, 16)
        }
        .modifier(
            ExpressiveTooltipSurface(
                color: colors.container ?? themeColors.surfaceContainer,
                shape: shape ?? ExpressiveCornerShape(corners.medium),
                caret: caret, elevation: .level2
            )
        )
    }

    /// `textVerticalPadding`: a text by itself is padded as a plain tooltip's is.
    @ViewBuilder private var supportingText: some View {
        let text = text.expressiveTextStyle(\.bodyMedium)
        if title == nil, !hasAction {
            text.padding(.vertical, 4)
        } else {
            // `HeightFromSubheadToTextFirstLine` and `TextBottomPadding`.
            ExpressiveBaselinePadding(top: 24) { text }
                .padding(.bottom, 16)
        }
    }
}

/// The container and its caret, which is outside the tooltip's own size as it is on Android: it takes
/// up the space between the tooltip and the control, and a little of the control.
private struct ExpressiveTooltipSurface: ViewModifier {
    @Environment(\.expressivePopupTransformOrigin) private var origin
    @Environment(\.layoutDirection) private var layoutDirection

    let color: Color
    let shape: ExpressiveCornerShape
    let caret: ExpressiveTooltipCaret?
    let elevation: ExpressiveElevation

    /// Counted from the left, where the origin is counted from the leading edge.
    private var tip: UnitPoint {
        layoutDirection == .rightToLeft ? UnitPoint(x: 1 - origin.x, y: origin.y) : origin
    }

    func body(content: Content) -> some View {
        content.background {
            ExpressiveTooltipShape(container: shape, caret: caret, tip: tip)
                .fill(color)
                .expressiveElevation(elevation)
        }
    }
}

/// `sizeIn(minWidth, maxWidth, minHeight)`: as wide as the text on one line, up to a width at which it
/// wraps and which it then takes all of. `TooltipMinWidth` and `TooltipMinHeight` are the least.
struct ExpressiveTooltipBounds: Layout {
    let maxWidth: CGFloat
    private let minimum = CGSize(width: 40, height: 24)

    init(maxWidth: CGFloat) { self.maxWidth = maxWidth }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let content = subviews.first else { return .zero }
        let room = min(maxWidth, proposal.width ?? .infinity)
        let width = content.expressiveFittingWidth(min: min(minimum.width, room), max: room)
        let height = content.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        return CGSize(width: width, height: max(height, minimum.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
