import SwiftUI

// The check, the box and the way one state becomes another are ported from androidx.compose.material3's
// Checkbox.kt (Apache 2.0).

/// What a checkbox can be. Compose's `ToggleableState`.
public enum ExpressiveToggleableState: Hashable, Sendable, CaseIterable {
    case off
    case on
    /// Neither: some of the things this checkbox stands for are on and some are off.
    case indeterminate

    public init(_ isOn: Bool) {
        self = isOn ? .on : .off
    }

    /// What a screen reader says after the label. Looked up in the app's `Localizable.strings` like
    /// any other key, and replaced by an `accessibilityValue` on the checkbox itself.
    var spokenValue: LocalizedStringKey {
        switch self {
        case .off: return "Not checked"
        case .on: return "Checked"
        case .indeterminate: return "Partially checked"
        }
    }

    var toggleValue: String {
        switch self {
        case .off: return "0"
        case .on: return "1"
        case .indeterminate: return "2"
        }
    }
}

/// Material 3's checkbox, for a `Toggle`:
///
/// ```swift
/// Toggle("Daily", isOn: $daily)
///     .toggleStyle(.expressiveCheckbox)
/// ```
///
/// The label goes after the box and is part of it: the whole row can be tapped, and fills the width
/// it is given. With an empty label the control is only as big as its touch target.
///
/// A `Toggle` made from several values draws the indeterminate state when they disagree, which is
/// all a parent checkbox needs:
///
/// ```swift
/// Toggle("Receive emails", sources: $lists, isOn: \.isOn)
///     .toggleStyle(.expressiveCheckbox)
/// ```
///
/// Where the state is computed rather than bound, use ``ExpressiveTriStateCheckbox``.
public struct ExpressiveCheckboxStyle: ToggleStyle {
    private let colors: ExpressiveCheckboxColors
    private let checkmarkStroke: StrokeStyle?
    private let outlineStroke: StrokeStyle?

    /// - Parameters:
    ///   - colors: What to draw in other colours than the theme's.
    ///   - checkmarkStroke: How the check is drawn, 2pt wide with square ends unless you say
    ///     otherwise. Compose's rounded sample is `StrokeStyle(lineWidth: 2, lineCap: .round,
    ///     lineJoin: .round)`.
    ///   - outlineStroke: How the box is outlined while off.
    public init(
        colors: ExpressiveCheckboxColors = ExpressiveCheckboxColors(),
        checkmarkStroke: StrokeStyle? = nil,
        outlineStroke: StrokeStyle? = nil
    ) {
        self.colors = colors
        self.checkmarkStroke = checkmarkStroke
        self.outlineStroke = outlineStroke
    }

    public func makeBody(configuration: Configuration) -> some View {
        let state: ExpressiveToggleableState =
            configuration.isMixed ? .indeterminate : ExpressiveToggleableState(configuration.isOn)
        ExpressiveLabelled(label: configuration.label) { showsLabel in
            ExpressiveTriStateCheckbox(
                state: state, colors: colors, checkmarkStroke: checkmarkStroke, outlineStroke: outlineStroke,
                // An indeterminate box turns everything on, as the parent in `TriStateCheckboxSample` does.
                action: { configuration.isOn = state != .on },
                label: { if showsLabel { configuration.label } }
            )
        }
    }
}

public extension ToggleStyle where Self == ExpressiveCheckboxStyle {
    /// Material 3's checkbox. See ``ExpressiveCheckboxStyle``.
    static var expressiveCheckbox: ExpressiveCheckboxStyle { ExpressiveCheckboxStyle() }

    /// Material 3's checkbox, in the colours and strokes of your choice.
    static func expressiveCheckbox(
        colors: ExpressiveCheckboxColors = ExpressiveCheckboxColors(),
        checkmarkStroke: StrokeStyle? = nil,
        outlineStroke: StrokeStyle? = nil
    ) -> ExpressiveCheckboxStyle {
        ExpressiveCheckboxStyle(colors: colors, checkmarkStroke: checkmarkStroke, outlineStroke: outlineStroke)
    }
}

/// Material 3's checkbox with a third state, for the parent of a list of them. Compose's
/// `TriStateCheckbox`.
///
/// ```swift
/// ExpressiveTriStateCheckbox("Receive emails", state: parent) {
///     let isOn = parent != .on
///     daily = isOn
///     weekly = isOn
/// }
/// ```
///
/// What a tap does is up to you, since only you know what the state stands for. With no action it
/// only shows the state and takes no more room than the box. Use that inside a `Button` of your own,
/// which then reads as the checkbox.
public struct ExpressiveTriStateCheckbox<Label: View>: View {
    private let state: ExpressiveToggleableState
    private let colors: ExpressiveCheckboxColors
    private let checkmarkStroke: StrokeStyle?
    private let outlineStroke: StrokeStyle?
    private let action: (() -> Void)?
    private let label: Label

    public init(
        state: ExpressiveToggleableState,
        colors: ExpressiveCheckboxColors = ExpressiveCheckboxColors(),
        checkmarkStroke: StrokeStyle? = nil,
        outlineStroke: StrokeStyle? = nil,
        action: (() -> Void)?,
        @ViewBuilder label: () -> Label
    ) {
        self.state = state
        self.colors = colors
        self.checkmarkStroke = checkmarkStroke
        self.outlineStroke = outlineStroke
        self.action = action
        self.label = label()
    }

    public var body: some View {
        ExpressiveSelectionControl(
            action: action,
            // `focusRingShape = RoundedCornerShape(25)`, a percentage.
            ringShape: ExpressiveCornerShape(.fraction(0.25))
        ) {
            ExpressiveCheckboxMark(
                state: state, colors: colors,
                checkmarkStroke: checkmarkStroke ?? .expressiveCheckmark,
                outlineStroke: outlineStroke ?? StrokeStyle(lineWidth: ExpressiveSelectionMetrics.strokeWidth)
            )
        } label: {
            label
        }
        .modifier(ExpressiveCheckboxSemantics(state: state))
    }
}

public extension ExpressiveTriStateCheckbox where Label == EmptyView {
    /// Without a label. Give it an `accessibilityLabel`.
    init(
        state: ExpressiveToggleableState,
        colors: ExpressiveCheckboxColors = ExpressiveCheckboxColors(),
        checkmarkStroke: StrokeStyle? = nil,
        outlineStroke: StrokeStyle? = nil,
        action: (() -> Void)?
    ) {
        self.init(
            state: state, colors: colors, checkmarkStroke: checkmarkStroke, outlineStroke: outlineStroke,
            action: action, label: { EmptyView() }
        )
    }
}

public extension ExpressiveTriStateCheckbox where Label == Text {
    init(
        _ title: LocalizedStringKey,
        state: ExpressiveToggleableState,
        colors: ExpressiveCheckboxColors = ExpressiveCheckboxColors(),
        checkmarkStroke: StrokeStyle? = nil,
        outlineStroke: StrokeStyle? = nil,
        action: (() -> Void)?
    ) {
        self.init(
            state: state, colors: colors, checkmarkStroke: checkmarkStroke, outlineStroke: outlineStroke,
            action: action, label: { Text(title) }
        )
    }
}

/// Reads as a `Toggle` does: something to turn on and off, and whether it is on. The digits are what
/// SwiftUI gives a toggle of its own, mixed ones included, and the platform says them in the reader's
/// language. Before there was a trait to go with them they would be read out as numbers.
private struct ExpressiveCheckboxSemantics: ViewModifier {
    let state: ExpressiveToggleableState

    func body(content: Content) -> some View {
        if #available(iOS 17.0, macOS 14.0, *) {
            content
                .accessibilityAddTraits(.isToggle)
                .accessibilityValue(Text(verbatim: state.toggleValue))
        } else {
            content.accessibilityValue(Text(state.spokenValue))
        }
    }
}

// MARK: - Colours

/// The colours of a checkbox, part by part. Compose's `CheckboxColors`: whatever is nil comes from
/// the theme.
///
/// There is no error state to turn on, here or in Compose. Material's tokens for one are `error` for
/// the box and its outline and `onError` for the check:
///
/// ```swift
/// ExpressiveCheckboxColors(checked: colors.error, unchecked: colors.error, checkmark: colors.onError)
/// ```
public struct ExpressiveCheckboxColors: Equatable, Sendable {
    public var checkedCheckmark: Color?
    public var uncheckedCheckmark: Color?
    /// The check in a disabled box, on or indeterminate. Compose leaves it the colour it has when
    /// enabled, and so does nil.
    public var disabledCheckmark: Color?
    /// The box while on or indeterminate.
    public var checkedBox: Color?
    public var uncheckedBox: Color?
    public var disabledCheckedBox: Color?
    public var disabledUncheckedBox: Color?
    public var disabledIndeterminateBox: Color?
    public var checkedBorder: Color?
    public var uncheckedBorder: Color?
    public var disabledCheckedBorder: Color?
    public var disabledUncheckedBorder: Color?
    public var disabledIndeterminateBorder: Color?

    /// Every part on its own.
    public init(
        checkedCheckmark: Color? = nil,
        uncheckedCheckmark: Color? = nil,
        disabledCheckmark: Color? = nil,
        checkedBox: Color? = nil,
        uncheckedBox: Color? = nil,
        disabledCheckedBox: Color? = nil,
        disabledUncheckedBox: Color? = nil,
        disabledIndeterminateBox: Color? = nil,
        checkedBorder: Color? = nil,
        uncheckedBorder: Color? = nil,
        disabledCheckedBorder: Color? = nil,
        disabledUncheckedBorder: Color? = nil,
        disabledIndeterminateBorder: Color? = nil
    ) {
        self.checkedCheckmark = checkedCheckmark
        self.uncheckedCheckmark = uncheckedCheckmark
        self.disabledCheckmark = disabledCheckmark
        self.checkedBox = checkedBox
        self.uncheckedBox = uncheckedBox
        self.disabledCheckedBox = disabledCheckedBox
        self.disabledUncheckedBox = disabledUncheckedBox
        self.disabledIndeterminateBox = disabledIndeterminateBox
        self.checkedBorder = checkedBorder
        self.uncheckedBorder = uncheckedBorder
        self.disabledCheckedBorder = disabledCheckedBorder
        self.disabledUncheckedBorder = disabledUncheckedBorder
        self.disabledIndeterminateBorder = disabledIndeterminateBorder
    }

    /// One colour for the box and its outline in each state, which is what they are in Material's
    /// own scheme.
    public init(
        checked: Color?,
        unchecked: Color? = nil,
        checkmark: Color? = nil,
        disabledChecked: Color? = nil,
        disabledUnchecked: Color? = nil,
        disabledIndeterminate: Color? = nil
    ) {
        self.init(
            checkedCheckmark: checkmark,
            checkedBox: checked,
            disabledCheckedBox: disabledChecked,
            disabledIndeterminateBox: disabledIndeterminate,
            checkedBorder: checked,
            uncheckedBorder: unchecked,
            disabledCheckedBorder: disabledChecked,
            disabledUncheckedBorder: disabledUnchecked,
            disabledIndeterminateBorder: disabledIndeterminate
        )
    }

    /// Nil where Compose has `Color.Transparent`, here and for the box.
    func checkmark(_ state: ExpressiveToggleableState, isEnabled: Bool, theme: ExpressiveColors) -> Color? {
        if state == .off { return uncheckedCheckmark }
        let checked = checkedCheckmark ?? theme.onPrimary
        return isEnabled ? checked : disabledCheckmark ?? checked
    }

    func box(_ state: ExpressiveToggleableState, isEnabled: Bool, theme: ExpressiveColors) -> Color? {
        let disabled = theme.onSurface.opacity(ExpressiveStateOpacity.disabledContent)
        switch (isEnabled, state) {
        case (true, .off): return uncheckedBox
        case (true, _): return checkedBox ?? theme.primary
        case (false, .off): return disabledUncheckedBox
        case (false, .on): return disabledCheckedBox ?? disabled
        case (false, .indeterminate): return disabledIndeterminateBox ?? disabled
        }
    }

    func border(_ state: ExpressiveToggleableState, isEnabled: Bool, theme: ExpressiveColors) -> Color {
        let disabled = theme.onSurface.opacity(ExpressiveStateOpacity.disabledContent)
        switch (isEnabled, state) {
        case (true, .off): return uncheckedBorder ?? theme.onSurfaceVariant
        case (true, _): return checkedBorder ?? theme.primary
        case (false, .off): return disabledUncheckedBorder ?? disabled
        case (false, .on): return disabledCheckedBorder ?? disabled
        case (false, .indeterminate): return disabledIndeterminateBorder ?? disabled
        }
    }
}

// MARK: - Drawing

extension StrokeStyle {
    /// `Stroke(width = StrokeWidth, cap = StrokeCap.Square)`, with Compose's miter limit.
    static let expressiveCheckmark = StrokeStyle(
        lineWidth: ExpressiveSelectionMetrics.strokeWidth, lineCap: .square, lineJoin: .miter, miterLimit: 4
    )
}

/// The box and the check in it, 20pt square: `CheckboxImpl`.
///
/// Compose 1.5.0 can also draw an 18dp box with a smaller check, behind
/// `isCheckboxStylingFixEnabled`. The flag is off, so this is the one Android shows.
struct ExpressiveCheckboxMark: View {
    @Environment(\.expressiveColors) private var theme
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.isEnabled) private var isEnabled

    let state: ExpressiveToggleableState
    var colors = ExpressiveCheckboxColors()
    var checkmarkStroke = StrokeStyle.expressiveCheckmark
    var outlineStroke = StrokeStyle(lineWidth: ExpressiveSelectionMetrics.strokeWidth)

    var body: some View {
        // `RadiusSize`.
        let shape = ExpressiveCornerShape(2)
        let box = colors.box(state, isEnabled: isEnabled, theme: theme)
        let ink = colors.checkmark(state, isEnabled: isEnabled, theme: theme)
        let border = colors.border(state, isEnabled: isEnabled, theme: theme)
        // `colorAnimationSpecForState`: in on one spring and out on a faster one.
        let fade = state == .off ? motion.fastEffects : motion.defaultEffects
        // Nothing fades between enabled and disabled.
        let boxFade = isEnabled ? fade : nil
        let isOneColour = box == border

        ZStack {
            shape.inset(by: isOneColour ? 0 : outlineStroke.lineWidth)
                .fill(box ?? colors.box(.on, isEnabled: isEnabled, theme: theme) ?? .clear)
                .modifier(ExpressiveTransparentFade(amount: box == nil ? 0 : 1))
            // `drawBox` fills the whole box and leaves the outline out as soon as the two have come to
            // the same colour. Where that is translucent the outline would show on top of the box.
            shape.strokeBorder(border, style: outlineStroke)
                .animation(boxFade, value: state)
                .opacity(isOneColour ? 0 : 1)
                .animation(isOneColour && isEnabled ? .linear(duration: 0.001).delay(0.3) : nil, value: isOneColour)
        }
        .animation(nil, value: isEnabled)
        .animation(boxFade, value: state)
        .overlay {
            // The colour shows through the check rather than filling it, because the two are on
            // different springs.
            Rectangle()
                .fill(ink ?? colors.checkmark(.on, isEnabled: isEnabled, theme: theme) ?? .clear)
                .modifier(ExpressiveTransparentFade(amount: ink == nil ? 0 : 1))
                .animation(fade, value: state)
                .mask {
                    ExpressiveCheckmark(state)
                        .stroke(style: checkmarkStroke)
                        // `SnapAnimationDelay`: unticked, the check stays whole until its colour has
                        // gone, and is then forgotten.
                        .animation(
                            state == .off ? .linear(duration: 0.001).delay(0.1) : motion.defaultSpatial,
                            value: state
                        )
                }
        }
    }
}

/// A colour on its way in from `Color.Transparent`, or out to it, as `animateColorAsState` takes it.
///
/// `Color.Transparent` is black with no alpha, and Compose moves the colour and the alpha apart from
/// each other, in Oklab. So part of the way in a colour is dark as well as faint, and a box fills
/// sooner than a plain change of opacity would fill it. Oklab makes this one easy to follow: a colour
/// that is `amount` of the way from black has the cube of that of its light.
struct ExpressiveTransparentFade: ViewModifier, Animatable {
    var amount: Double

    var animatableData: Double {
        get { amount }
        set { amount = newValue }
    }

    /// How much of the colour itself is seen: its alpha times its light, the latter as the screen
    /// encodes it.
    static func colour(at amount: Double) -> Double {
        let amount = min(max(amount, 0), 1)
        return amount * pow(amount, 3 / 2.2)
    }

    /// The black behind the colour, which brings the two of them together to an alpha of `amount`.
    static func black(at amount: Double) -> Double {
        let amount = min(max(amount, 0), 1)
        return amount < 1 ? 1 - (1 - amount) / (1 - colour(at: amount)) : 0
    }

    func body(content: Content) -> some View {
        content
            .opacity(Self.colour(at: amount))
            .background { Color.black.mask { content }.opacity(Self.black(at: amount)) }
    }
}

/// The check, or as much of it as has been drawn: `DrawScope.drawCheck`.
struct ExpressiveCheckmark: Shape {
    /// How much of the line is drawn, from its left end. A spring takes it past 1, where there is no
    /// more line to draw.
    var drawn: CGFloat
    /// 0 for a check and 1 for the straight line that means indeterminate. A spring overshoots this
    /// one too, and there the line does bend the other way for a moment, as it does in Compose.
    var flatness: CGFloat { drawn > 0 ? flat / drawn : 0 }
    /// How much of what is drawn is flat. Kept as a share of the line rather than on its own so that
    /// a line coming in from nothing is in its final shape from the start, and only one that is
    /// already there bends. Compose makes the same distinction by where the transition comes from.
    private var flat: CGFloat

    init(drawn: CGFloat, flatness: CGFloat) {
        self.drawn = drawn
        flat = drawn * flatness
    }

    init(_ state: ExpressiveToggleableState) {
        self.init(drawn: state == .off ? 0 : 1, flatness: state == .indeterminate ? 1 : 0)
    }

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(drawn, flat) }
        set {
            drawn = newValue.first
            flat = newValue.second
        }
    }

    /// The left end, the elbow and the right end. The ends move only up and down, so the flat line is
    /// as long as the check is wide.
    func points(in width: CGFloat) -> [CGPoint] {
        func flattened(_ y: CGFloat) -> CGFloat { y + (0.5 - y) * flatness }
        return [
            CGPoint(x: 0.2, y: flattened(0.5)),
            CGPoint(x: flattened(0.4), y: flattened(0.7)),
            CGPoint(x: 0.8, y: flattened(0.3)),
        ].map { CGPoint(x: $0.x * width, y: $0.y * width) }
    }

    func path(in rect: CGRect) -> Path {
        guard drawn > 0 else { return Path() }
        var path = Path()
        path.addLines(points(in: rect.width))
        return (drawn < 1 ? path.trimmedPath(from: 0, to: drawn) : path)
            .offsetBy(dx: rect.minX, dy: rect.minY)
    }

    /// A check is a check in every language.
    @available(iOS 17.0, macOS 14.0, *)
    var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }
}
