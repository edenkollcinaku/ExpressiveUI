import SwiftUI

/// What separates a card from the page it is on.
public enum ExpressiveCardVariant: Sendable {
    /// A tone. The least emphasis.
    case filled
    /// A shadow, and a tone closer to the page's own.
    case elevated
    /// A 1pt line.
    case outlined
}

/// Colours to use in place of the theme's. Nil is the theme's.
public struct ExpressiveCardColors: Equatable, Sendable {
    public var container: Color?
    /// Left out, this is the role that is legible on `container`. When that is not a role of the
    /// theme, it is whatever colour is in effect around the card.
    public var content: Color?
    public var disabledContainer: Color?
    /// Left out, `content` at 38%.
    public var disabledContent: Color?
    /// Set on a filled or an elevated card, this gives it an outline too.
    public var outline: Color?
    public var disabledOutline: Color?

    public init(
        container: Color? = nil,
        content: Color? = nil,
        disabledContainer: Color? = nil,
        disabledContent: Color? = nil,
        outline: Color? = nil,
        disabledOutline: Color? = nil
    ) {
        self.container = container
        self.content = content
        self.disabledContainer = disabledContainer
        self.disabledContent = disabledContent
        self.outline = outline
        self.disabledOutline = disabledOutline
    }
}

/// Material 3's card: a container for the content and actions about one subject.
///
/// ```swift
/// ExpressiveCard(.outlined) {
///     VStack(alignment: .leading) {
///         Text("Lisbon").expressiveTextStyle(\.titleMedium)
///         Text("Three days in May").expressiveTextStyle(\.bodyMedium)
///     }
///     .padding(16)
/// }
/// ```
///
/// With an `action` the whole card is a button, and its shadow follows what is being done to it:
///
/// ```swift
/// ExpressiveCard(.elevated, action: open) { … }
/// ```
///
/// The content is stacked from the top leading corner with nothing between it and no padding, which
/// is what lets a picture run to the card's edges. The card clips it to its corners, and is as big as
/// it is: to fill a column, stretch the content and not the card.
public struct ExpressiveCard<Content: View>: View {
    @Environment(\.expressiveColors) private var theme
    @Environment(\.expressiveCorners) private var corners
    @Environment(\.expressiveContentColor) private var surrounding
    @Environment(\.isEnabled) private var isEnabled

    private let variant: ExpressiveCardVariant
    private let shape: ExpressiveCornerShape?
    private let colors: ExpressiveCardColors
    private let elevation: ExpressiveStateElevation?
    private let outlineWidth: CGFloat
    private let isDragged: Bool
    private let action: (() -> Void)?
    private let content: Content

    /// - Parameters:
    ///   - shape: `medium` on the corner scale unless you say otherwise.
    ///   - elevation: How high it stands in each state. A card without an `action` has only the one.
    ///   - outlineWidth: `OutlinedCardTokens.OutlineWidth` is 1.
    ///   - isDragged: Set while your own gesture is moving the card, to lift it and tint it. Read
    ///     only when there is an `action`, as in Compose.
    ///   - action: What a tap does. Without one the card is not interactive, and `disabled(_:)`
    ///     changes what is in it but not the card.
    public init(
        _ variant: ExpressiveCardVariant = .filled,
        shape: ExpressiveCornerShape? = nil,
        colors: ExpressiveCardColors = ExpressiveCardColors(),
        elevation: ExpressiveStateElevation? = nil,
        outlineWidth: CGFloat = 1,
        isDragged: Bool = false,
        action: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.variant = variant
        self.shape = shape
        self.colors = colors
        self.elevation = elevation
        self.outlineWidth = outlineWidth
        self.isDragged = isDragged
        self.action = action
        self.content = content()
    }

    public var body: some View {
        card.expressiveMovesAsOne()
    }

    @ViewBuilder
    private var card: some View {
        if let action {
            Button(changingLabel: action) { column }
                .buttonStyle(
                    ExpressivePressStyle { label, isPressed in
                        surface(label, isPressed: isPressed)
                            .expressiveInteractiveSize()
                    }
                )
        } else {
            surface(column, isPressed: nil)
                .accessibilityElement(children: .contain)
        }
    }

    private var column: some View {
        VStack(alignment: .leading, spacing: 0) { content }
    }

    private func surface<V: View>(_ view: V, isPressed: Bool?) -> some View {
        view.expressiveSurface(
            shape ?? ExpressiveCornerShape(corners.medium),
            paint: variant.paint(
                colors, theme: theme, surrounding: surrounding,
                isEnabled: isEnabled || isPressed == nil, outlineWidth: outlineWidth
            ),
            elevation: elevation ?? variant.elevation,
            isPressed: isPressed,
            isDragged: isDragged
        )
    }
}

extension ExpressiveCardVariant {
    /// `FilledCardTokens`, `ElevatedCardTokens` and, for the outlined one, `outlinedCardElevation`,
    /// which leaves the hover token unread.
    var elevation: ExpressiveStateElevation {
        switch self {
        case .filled: return ExpressiveStateElevation(.level0, hovered: .level1, dragged: .level3)
        case .elevated: return ExpressiveStateElevation(.level1, hovered: .level2, dragged: .level4)
        case .outlined: return ExpressiveStateElevation(.level0, dragged: .level3)
        }
    }

    func paint(
        _ colors: ExpressiveCardColors, theme: ExpressiveColors, surrounding: Color,
        isEnabled: Bool, outlineWidth: CGFloat = 1
    ) -> ExpressiveSurfacePaint {
        let content = colors.content
            ?? theme.contentColor(for: colors.container ?? container(theme))
            ?? surrounding
        guard isEnabled else {
            return ExpressiveSurfacePaint(
                container: colors.disabledContainer.map { [$0] } ?? disabledContainer(theme),
                content: colors.disabledContent
                    ?? content.opacity(ExpressiveStateOpacity.disabledContent),
                outline: colors.disabledOutline.map { [$0] }
                    ?? (self == .outlined || colors.outline != nil ? disabledOutline(theme) : []),
                outlineWidth: outlineWidth
            )
        }
        return ExpressiveSurfacePaint(
            container: [colors.container ?? container(theme)],
            content: content,
            outline: (colors.outline ?? (self == .outlined ? theme.outlineVariant : nil)).map { [$0] } ?? [],
            outlineWidth: outlineWidth
        )
    }

    private func container(_ theme: ExpressiveColors) -> Color {
        switch self {
        case .filled: return theme.surfaceContainerHighest
        case .elevated: return theme.surfaceContainerLow
        case .outlined: return theme.surface
        }
    }

    /// `DisabledContainerOpacity`, composited over the container.
    private func disabledContainer(_ theme: ExpressiveColors) -> [Color] {
        switch self {
        case .filled: return [theme.surfaceContainerHighest, theme.surfaceVariant.opacity(0.38)]
        case .elevated, .outlined: return [theme.surface]
        }
    }

    /// `DisabledOutlineOpacity`, which Compose composites over the *elevated* card's container.
    private func disabledOutline(_ theme: ExpressiveColors) -> [Color] {
        [theme.surfaceContainerLow, theme.outline.opacity(0.12)]
    }
}
