import SwiftUI

/// Material 3's split button: one button that runs the primary action, and a second, narrower one
/// beside it that opens whatever is contextually related to it.
///
/// ```swift
/// @State private var showsOptions = false
///
/// ExpressiveSplitButton("Edit", systemImage: "pencil", isExpanded: $showsOptions) {
///     edit()
/// }
/// .expressiveDropdownMenu(isPresented: $showsOptions, items: options)
/// ```
///
/// The trailing button is a toggle, not a menu, which is how Compose has it: `SplitButtonLayout`
/// takes two buttons and the sample attaches its own menu to them. Binding it here
/// rather than owning a menu keeps the presentation yours, a menu, a sheet or a panel of your own,
/// while the component keeps the parts Material specifies: the arrow turns over, and the trailing
/// button is a circle while it is open.
public struct ExpressiveSplitButton: View {
    /// How much weight the button carries. Compose has a split button in every one but `text`.
    public typealias Variant = ExpressiveButtonStyle.Variant
    /// The five sizes, from `SplitButtonXSmallTokens` to `SplitButtonXLargeTokens`, which are the
    /// button's.
    public typealias Size = ExpressiveButtonStyle.Size

    @Environment(\.expressiveMinimumInteractiveSize) private var minimumInteractiveSize

    private enum Trailing {
        case toggle(Binding<Bool>)
        case action(() -> Void)
    }

    private let label: LocalizedStringKey
    private let systemImage: String?
    private let showsLabel: Bool
    private let variant: Variant
    private let size: Size
    private let colors: ExpressiveButtonColors
    private let borderWidth: CGFloat?
    private let elevation: ExpressiveStateElevation?
    private let spacing: CGFloat
    private let leadingContentPadding: EdgeInsets?
    private let trailingContentPadding: EdgeInsets?
    private let isLeadingEnabled: Bool
    private let isTrailingEnabled: Bool
    private let trailingLabel: LocalizedStringKey
    private let expandedValue: LocalizedStringKey
    private let collapsedValue: LocalizedStringKey
    private let trailing: Trailing
    private let action: () -> Void
    private var slots = ExpressiveGroupLabel.Slots()
    private var trailingView: AnyView?

    /// - Parameters:
    ///   - showsLabel: Whether the label is drawn beside the icon. It is read out either way.
    ///   - variant: How much weight both halves carry.
    ///   - size: Their height, and everything that goes with it.
    ///   - colors: Replaces some or all of the variant's colours.
    ///   - borderWidth: The width of the border, for a button that has one: 1 unless you say.
    ///   - elevation: Replaces the variant's shadow, state by state.
    ///   - spacing: The gap between the halves. `SplitButtonDefaults.Spacing`, the same at every size.
    ///   - leadingContentPadding: The space around the label, in place of the size's own.
    ///   - trailingContentPadding: The space around the arrow.
    ///   - isLeadingEnabled: Whether the action can be run. `disabled(_:)` disables both halves.
    ///   - isTrailingEnabled: Whether the trailing button can be pressed.
    ///   - trailingLabel: What a screen reader calls the trailing button, which is only an arrow, and what
    ///     its tooltip says.
    ///   - expandedValue: What it says after that while the button is open.
    ///   - collapsedValue: And while it is closed.
    ///   - isExpanded: Whether the trailing button is open.
    ///   - action: What the leading button does.
    public init(
        _ label: LocalizedStringKey,
        systemImage: String? = nil,
        showsLabel: Bool = true,
        variant: Variant = .filled,
        size: Size = .small,
        colors: ExpressiveButtonColors = ExpressiveButtonColors(),
        borderWidth: CGFloat? = nil,
        elevation: ExpressiveStateElevation? = nil,
        spacing: CGFloat = 2,
        leadingContentPadding: EdgeInsets? = nil,
        trailingContentPadding: EdgeInsets? = nil,
        isLeadingEnabled: Bool = true,
        isTrailingEnabled: Bool = true,
        trailingLabel: LocalizedStringKey = "More options",
        expandedValue: LocalizedStringKey = "Expanded",
        collapsedValue: LocalizedStringKey = "Collapsed",
        isExpanded: Binding<Bool>,
        action: @escaping () -> Void
    ) {
        self.label = label
        self.systemImage = systemImage
        self.showsLabel = showsLabel
        self.variant = variant
        self.size = size
        self.colors = colors
        self.borderWidth = borderWidth
        self.elevation = elevation
        self.spacing = spacing
        self.leadingContentPadding = leadingContentPadding
        self.trailingContentPadding = trailingContentPadding
        self.isLeadingEnabled = isLeadingEnabled
        self.isTrailingEnabled = isTrailingEnabled
        self.trailingLabel = trailingLabel
        self.expandedValue = expandedValue
        self.collapsedValue = collapsedValue
        trailing = .toggle(isExpanded)
        self.action = action
    }

    /// A trailing button that does something and has no open state: it never turns into a circle, and the
    /// arrow never turns over. Compose's `TrailingButton` with an `onClick`.
    public init(
        _ label: LocalizedStringKey,
        systemImage: String? = nil,
        showsLabel: Bool = true,
        variant: Variant = .filled,
        size: Size = .small,
        colors: ExpressiveButtonColors = ExpressiveButtonColors(),
        borderWidth: CGFloat? = nil,
        elevation: ExpressiveStateElevation? = nil,
        spacing: CGFloat = 2,
        leadingContentPadding: EdgeInsets? = nil,
        trailingContentPadding: EdgeInsets? = nil,
        isLeadingEnabled: Bool = true,
        isTrailingEnabled: Bool = true,
        trailingLabel: LocalizedStringKey = "More options",
        trailingAction: @escaping () -> Void,
        action: @escaping () -> Void
    ) {
        self.label = label
        self.systemImage = systemImage
        self.showsLabel = showsLabel
        self.variant = variant
        self.size = size
        self.colors = colors
        self.borderWidth = borderWidth
        self.elevation = elevation
        self.spacing = spacing
        self.leadingContentPadding = leadingContentPadding
        self.trailingContentPadding = trailingContentPadding
        self.isLeadingEnabled = isLeadingEnabled
        self.isTrailingEnabled = isTrailingEnabled
        self.trailingLabel = trailingLabel
        expandedValue = ""
        collapsedValue = ""
        trailing = .action(trailingAction)
        self.action = action
    }

    /// Draws `content` where the label goes. For text that is not a localised key.
    public func labelContent<Content: View>(@ViewBuilder _ content: () -> Content) -> ExpressiveSplitButton {
        var button = self
        button.slots.label = AnyView(content())
        return button
    }

    /// Draws `content` where the icon goes.
    public func iconContent<Content: View>(@ViewBuilder _ content: () -> Content) -> ExpressiveSplitButton {
        var button = self
        button.slots.icon = AnyView(content())
        return button
    }

    /// Draws `content` in the trailing button, in place of the arrow. It is up to you to turn it over.
    public func trailingContent<Content: View>(@ViewBuilder _ content: () -> Content) -> ExpressiveSplitButton {
        var button = self
        button.trailingView = AnyView(content())
        return button
    }

    public var body: some View {
        ExpressiveSplitButtonLayout(spacing: spacing, minimumHeight: minimumInteractiveSize) {
            Button(changingLabel: action) {
                ExpressiveGroupLabel(
                    label: label, systemImage: systemImage, slots: slots, showsLabel: showsLabel, iconSize: size.iconSize
                )
            }
            .buttonStyle(half(isExpanded: false, isTrailing: false))
            .disabled(!isLeadingEnabled)

            trailingButton
                .buttonStyle(half(isExpanded: isExpanded, isTrailing: true))
                .disabled(!isTrailingEnabled)
                .accessibilityLabel(Text(trailingLabel))
                // All of Google's samples have it: the button is only an arrow.
                .expressiveTooltip(trailingLabel)
        }
        // The whole button is owed 48pt once, and not each half of it.
        .environment(\.expressiveMinimumInteractiveSize, 0)
    }

    @ViewBuilder
    private var trailingButton: some View {
        switch trailing {
        case let .toggle(isExpanded):
            Button(changingLabel: { isExpanded.wrappedValue.toggle() }) { arrow }
                .accessibilityValue(Text(isExpanded.wrappedValue ? expandedValue : collapsedValue))
        case let .action(action):
            Button(changingLabel: action) { arrow }
        }
    }

    private var isExpanded: Bool {
        if case let .toggle(isExpanded) = trailing { return isExpanded.wrappedValue }
        return false
    }

    @ViewBuilder
    private var arrow: some View {
        if let trailingView {
            trailingView
        } else {
            let box = size.splitTrailingIconSize
            Image(systemName: "chevron.down")
                // `KeyboardArrowDown` is half as wide as its box. This one is wider, and its line thinner.
                .expressiveIconSize(box * 0.7, weight: .semibold)
                .frame(width: box, height: box)
                .rotationEffect(.degrees(isExpanded ? 180 : 0))
                // `animateFloatAsState` with nothing said about how.
                .animation(ExpressiveSpring(dampingRatio: 1, stiffness: 1500).animation, value: isExpanded)
        }
    }

    private func half(isExpanded: Bool, isTrailing: Bool) -> ExpressiveSplitButtonHalfStyle {
        ExpressiveSplitButtonHalfStyle(
            variant: variant, size: size, colors: colors, borderWidth: borderWidth, elevation: elevation,
            contentPadding: isTrailing
                ? trailingContentPadding ?? size.splitTrailingPadding
                : leadingContentPadding ?? size.splitLeadingPadding,
            isTrailing: isTrailing, isExpanded: isExpanded, touchHeight: minimumInteractiveSize
        )
    }
}

// MARK: - Tokens

/// `SplitButtonXSmallTokens` to `SplitButtonXLargeTokens`. The heights, the leading icon and the text are
/// the button's.
extension ExpressiveButtonStyle.Size {
    /// `SplitButtonDefaults.LeadingButtonMinWidth`, for either half.
    static let splitMinimumWidth: CGFloat = 48

    /// `LeadingButtonLeadingSpace` and `LeadingButtonTrailingSpace`.
    var splitLeadingPadding: EdgeInsets {
        let (leading, trailing): (CGFloat, CGFloat)
        switch self {
        case .extraSmall: (leading, trailing) = (12, 10)
        case .small: (leading, trailing) = (16, 12)
        case .medium: (leading, trailing) = (24, 24)
        case .large: (leading, trailing) = (48, 48)
        case .extraLarge: (leading, trailing) = (64, 64)
        }
        return EdgeInsets(top: 0, leading: leading, bottom: 0, trailing: trailing)
    }

    /// `TrailingButtonLeadingSpace` and `TrailingButtonTrailingSpace`, which are equal.
    var splitTrailingPadding: EdgeInsets {
        let space: CGFloat
        switch self {
        case .extraSmall, .small: space = 13
        case .medium: space = 15
        case .large: space = 29
        case .extraLarge: space = 43
        }
        return EdgeInsets(top: 0, leading: space, bottom: 0, trailing: space)
    }

    /// `TrailingIconSize`.
    var splitTrailingIconSize: CGFloat {
        switch self {
        case .extraSmall, .small: return 22
        case .medium: return 26
        case .large: return 38
        case .extraLarge: return 50
        }
    }

    /// `InnerCornerCornerSize`: the corners where the two halves face each other.
    var splitInnerCorner: ExpressiveCorner {
        switch self {
        case .extraSmall, .small, .medium: return 4
        case .large: return 8
        case .extraLarge: return 12
        }
    }

    /// `InnerPressedCornerCornerSize`. A press *opens* the inner corners rather than tightening them,
    /// which is the opposite of what a button by itself does: the halves pull apart.
    var splitPressedInnerCorner: ExpressiveCorner {
        switch self {
        case .extraSmall: return 8
        case .small, .medium: return 12
        case .large, .extraLarge: return 20
        }
    }

    /// The corners of one half. A press wins over being open, as `shapeByInteraction` has it, and an open
    /// trailing half is round all over.
    func splitShape(isTrailing: Bool, isPressed: Bool, isExpanded: Bool) -> ExpressiveCornerShape {
        let inner = isPressed ? splitPressedInnerCorner : isExpanded ? .full : splitInnerCorner
        return isTrailing
            ? ExpressiveCornerShape(leading: inner, trailing: .full)
            : ExpressiveCornerShape(leading: .full, trailing: inner)
    }
}

// MARK: - Parts

/// `SplitButtonDefaults.LeadingButton` and `TrailingButton`.
private struct ExpressiveSplitButtonHalfStyle: ButtonStyle {
    let variant: ExpressiveButtonStyle.Variant
    let size: ExpressiveButtonStyle.Size
    let colors: ExpressiveButtonColors
    let borderWidth: CGFloat?
    let elevation: ExpressiveStateElevation?
    let contentPadding: EdgeInsets
    let isTrailing: Bool
    let isExpanded: Bool
    let touchHeight: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        Half(style: self, label: configuration.label, isPressed: configuration.isPressed)
    }

    private struct Half: View {
        @Environment(\.expressiveColors) private var theme
        @Environment(\.expressiveMotion) private var motion
        @Environment(\.isEnabled) private var isEnabled

        let style: ExpressiveSplitButtonHalfStyle
        let label: Configuration.Label
        let isPressed: Bool

        var body: some View {
            let size = style.size
            let shape = size.splitShape(isTrailing: style.isTrailing, isPressed: isPressed, isExpanded: style.isExpanded)
            content(in: shape)
                .modifier(
                    ExpressiveButtonContainer(
                        shape: shape,
                        palette: style.variant.palette(in: theme, isEnabled: isEnabled, overriding: style.colors),
                        borderWidth: style.borderWidth ?? 1,
                        elevation: style.elevation ?? style.variant.elevation,
                        isPressed: isPressed,
                        isOn: style.isExpanded,
                        // `MotionSchemeKeyTokens.DefaultEffects`, as with the button: no bounce.
                        morph: \.defaultEffects,
                        // `TrailingButtonStateLayerAlpha`.
                        layerOpacity: style.isExpanded ? ExpressiveStateOpacity.pressed : 0
                    )
                )
                .expressiveTouchHeight(style.touchHeight)
        }

        @ViewBuilder
        private func content(in shape: ExpressiveCornerShape) -> some View {
            let content = ExpressiveButtonLabel(
                size: style.size, padding: style.contentPadding,
                minWidth: ExpressiveButtonStyle.Size.splitMinimumWidth
            ) { label }
                // The taller half decides, and the other one follows.
                .frame(maxHeight: .infinity)
            if style.isTrailing {
                content
                    .expressiveOpticallyCentred(in: shape, padding: style.contentPadding)
                    // The arrow moves over as the corners do.
                    .animation(motion.defaultEffects, value: [isPressed, style.isExpanded])
            } else {
                content
            }
        }
    }
}

/// The two halves. `SplitButtonLayout`: the trailing one has as much width as it wants and the leading one
/// the rest, and both have the height of the taller.
struct ExpressiveSplitButtonLayout: Layout {
    let spacing: CGFloat
    /// What the button takes up at the least. The halves are in the middle of it.
    let minimumHeight: CGFloat

    private struct Halves {
        let leading: CGFloat
        let trailing: CGFloat
        let height: CGFloat
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let halves = halves(in: proposal.width, subviews) else { return .zero }
        return CGSize(width: halves.leading + spacing + halves.trailing, height: max(halves.height, minimumHeight))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let halves = halves(in: proposal.width, subviews) else { return }
        let y = bounds.midY - halves.height / 2
        subviews[0].place(
            at: CGPoint(x: bounds.minX, y: y), proposal: ProposedViewSize(width: halves.leading, height: halves.height)
        )
        subviews[1].place(
            at: CGPoint(x: bounds.minX + halves.leading + spacing, y: y),
            proposal: ProposedViewSize(width: halves.trailing, height: halves.height)
        )
    }

    private func halves(in available: CGFloat?, _ subviews: Subviews) -> Halves? {
        guard subviews.count == 2 else { return nil }
        let trailing = subviews[1].sizeThatFits(.unspecified)
        let leading = subviews[0].sizeThatFits(
            ProposedViewSize(width: available.map { max($0 - trailing.width - spacing, 0) }, height: nil)
        )
        return Halves(
            leading: leading.width, trailing: trailing.width, height: max(leading.height, trailing.height)
        )
    }
}
