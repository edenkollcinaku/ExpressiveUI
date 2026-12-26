import CoreText
import SwiftUI

/// One role on Material's type scale: a size, the line it sits on, its tracking and its weight.
///
/// Sizes are Material's `sp`, which on Android follow the reader's font size. They do here too, by
/// way of Dynamic Type: each style names the platform text style it scales alongside.
public struct ExpressiveTextStyle: Equatable, Sendable {
    public var size: CGFloat
    /// The height of one line, text and leading together.
    public var lineHeight: CGFloat
    /// Extra space between letters, in points. Applied only with a ``fontName``.
    ///
    /// Material's tracking is Roboto's. The system font spaces itself by size, and set plain it runs
    /// to the width Roboto has *with* the token — the same line of `bodyMedium` or `labelSmall` is
    /// within a hundredth of the Android one. Adding the token on top makes every label 7% too wide.
    public var tracking: CGFloat
    public var weight: Font.Weight
    /// The platform text style whose Dynamic Type curve this one follows.
    public var relativeTo: Font.TextStyle
    /// A PostScript or family name to draw with, or nil for the system font.
    public var fontName: String?

    public init(
        size: CGFloat,
        lineHeight: CGFloat,
        tracking: CGFloat = 0,
        weight: Font.Weight = .regular,
        relativeTo: Font.TextStyle = .body,
        fontName: String? = nil
    ) {
        self.size = size
        self.lineHeight = lineHeight
        self.tracking = tracking
        self.weight = weight
        self.relativeTo = relativeTo
        self.fontName = fontName
    }

    /// The font, at `scale` times its size.
    func font(scale: CGFloat = 1) -> Font {
        if let fontName {
            return .custom(fontName, fixedSize: size * scale).weight(weight)
        }
        return .system(size: size * scale, weight: weight)
    }

    /// How tall the platform would make one line on its own. The difference between this and
    /// ``lineHeight`` is what has to be added to put the text on Material's line.
    func naturalLineHeight(scale: CGFloat = 1) -> CGFloat {
        let font = platformFont(scale: scale)
        return CTFontGetAscent(font) + CTFontGetDescent(font) + CTFontGetLeading(font)
    }

    /// From the top of that line to its baseline, for text the platform draws in a box of its own.
    func naturalAscent(scale: CGFloat = 1) -> CGFloat {
        CTFontGetAscent(platformFont(scale: scale))
    }

    private func platformFont(scale: CGFloat) -> CTFont {
        if let fontName {
            return CTFontCreateWithName(fontName as CFString, size * scale, nil)
        }
        return CTFontCreateUIFontForLanguage(.system, size * scale, nil)
            ?? CTFontCreateWithName("Helvetica" as CFString, size * scale, nil)
    }
}

/// Material 3's type scale: fifteen roles, and an emphasised version of each.
///
/// Components take their text from here by role, so a brand font is one call near the root:
///
/// ```swift
/// ContentView()
///     .expressiveTypography(.init().fontName("Figtree"))
/// ```
///
/// Your own text takes a role the same way the components do:
///
/// ```swift
/// Text("Reminders").expressiveTextStyle(\.titleLarge)
/// ```
public struct ExpressiveTypography: Equatable, Sendable {
    public var displayLarge = ExpressiveTextStyle(size: 57, lineHeight: 64, tracking: -0.2, weight: .regular, relativeTo: .largeTitle)
    public var displayMedium = ExpressiveTextStyle(size: 45, lineHeight: 52, tracking: 0, weight: .regular, relativeTo: .largeTitle)
    public var displaySmall = ExpressiveTextStyle(size: 36, lineHeight: 44, tracking: 0, weight: .regular, relativeTo: .largeTitle)
    public var headlineLarge = ExpressiveTextStyle(size: 32, lineHeight: 40, tracking: 0, weight: .regular, relativeTo: .title)
    public var headlineMedium = ExpressiveTextStyle(size: 28, lineHeight: 36, tracking: 0, weight: .regular, relativeTo: .title)
    public var headlineSmall = ExpressiveTextStyle(size: 24, lineHeight: 32, tracking: 0, weight: .regular, relativeTo: .title2)
    public var titleLarge = ExpressiveTextStyle(size: 22, lineHeight: 28, tracking: 0, weight: .regular, relativeTo: .title2)
    public var titleMedium = ExpressiveTextStyle(size: 16, lineHeight: 24, tracking: 0.2, weight: .medium, relativeTo: .headline)
    public var titleSmall = ExpressiveTextStyle(size: 14, lineHeight: 20, tracking: 0.1, weight: .medium, relativeTo: .subheadline)
    public var bodyLarge = ExpressiveTextStyle(size: 16, lineHeight: 24, tracking: 0.5, weight: .regular, relativeTo: .body)
    public var bodyMedium = ExpressiveTextStyle(size: 14, lineHeight: 20, tracking: 0.2, weight: .regular, relativeTo: .callout)
    public var bodySmall = ExpressiveTextStyle(size: 12, lineHeight: 16, tracking: 0.4, weight: .regular, relativeTo: .footnote)
    public var labelLarge = ExpressiveTextStyle(size: 14, lineHeight: 20, tracking: 0.1, weight: .medium, relativeTo: .callout)
    public var labelMedium = ExpressiveTextStyle(size: 12, lineHeight: 16, tracking: 0.5, weight: .medium, relativeTo: .footnote)
    public var labelSmall = ExpressiveTextStyle(size: 11, lineHeight: 16, tracking: 0.5, weight: .medium, relativeTo: .caption2)

    public var displayLargeEmphasized = ExpressiveTextStyle(size: 57, lineHeight: 64, tracking: 0, weight: .medium, relativeTo: .largeTitle)
    public var displayMediumEmphasized = ExpressiveTextStyle(size: 45, lineHeight: 52, tracking: 0, weight: .medium, relativeTo: .largeTitle)
    public var displaySmallEmphasized = ExpressiveTextStyle(size: 36, lineHeight: 44, tracking: 0, weight: .medium, relativeTo: .largeTitle)
    public var headlineLargeEmphasized = ExpressiveTextStyle(size: 32, lineHeight: 40, tracking: 0, weight: .medium, relativeTo: .title)
    public var headlineMediumEmphasized = ExpressiveTextStyle(size: 28, lineHeight: 36, tracking: 0, weight: .medium, relativeTo: .title)
    public var headlineSmallEmphasized = ExpressiveTextStyle(size: 24, lineHeight: 32, tracking: 0, weight: .medium, relativeTo: .title2)
    public var titleLargeEmphasized = ExpressiveTextStyle(size: 22, lineHeight: 28, tracking: 0, weight: .medium, relativeTo: .title2)
    public var titleMediumEmphasized = ExpressiveTextStyle(size: 16, lineHeight: 24, tracking: 0.15, weight: .bold, relativeTo: .headline)
    public var titleSmallEmphasized = ExpressiveTextStyle(size: 14, lineHeight: 20, tracking: 0.1, weight: .bold, relativeTo: .subheadline)
    public var bodyLargeEmphasized = ExpressiveTextStyle(size: 16, lineHeight: 24, tracking: 0.15, weight: .medium, relativeTo: .body)
    public var bodyMediumEmphasized = ExpressiveTextStyle(size: 14, lineHeight: 20, tracking: 0.25, weight: .medium, relativeTo: .callout)
    public var bodySmallEmphasized = ExpressiveTextStyle(size: 12, lineHeight: 16, tracking: 0.4, weight: .medium, relativeTo: .footnote)
    public var labelLargeEmphasized = ExpressiveTextStyle(size: 14, lineHeight: 20, tracking: 0.1, weight: .bold, relativeTo: .callout)
    public var labelMediumEmphasized = ExpressiveTextStyle(size: 12, lineHeight: 16, tracking: 0.5, weight: .bold, relativeTo: .footnote)
    public var labelSmallEmphasized = ExpressiveTextStyle(size: 11, lineHeight: 16, tracking: 0.5, weight: .bold, relativeTo: .caption2)

    public init() {}

    /// The same scale drawn in another typeface. `brand` is for the display, headline and large
    /// title roles, which is the split Material's own `TypefaceTokens` make; it is `plain` unless
    /// you give it.
    public func fontName(_ plain: String?, brand: String? = nil) -> ExpressiveTypography {
        var scale = self
        for role in Self.brandRoles { scale[keyPath: role].fontName = brand ?? plain }
        for role in Self.plainRoles { scale[keyPath: role].fontName = plain }
        return scale
    }

    private static var brandRoles: [WritableKeyPath<ExpressiveTypography, ExpressiveTextStyle>] {
        [
            \.displayLarge, \.displayLargeEmphasized,
            \.displayMedium, \.displayMediumEmphasized,
            \.displaySmall, \.displaySmallEmphasized,
            \.headlineLarge, \.headlineLargeEmphasized,
            \.headlineMedium, \.headlineMediumEmphasized,
            \.headlineSmall, \.headlineSmallEmphasized,
            \.titleLarge, \.titleLargeEmphasized,
        ]
    }

    private static var plainRoles: [WritableKeyPath<ExpressiveTypography, ExpressiveTextStyle>] {
        [
            \.titleMedium, \.titleMediumEmphasized,
            \.titleSmall, \.titleSmallEmphasized,
            \.bodyLarge, \.bodyLargeEmphasized,
            \.bodyMedium, \.bodyMediumEmphasized,
            \.bodySmall, \.bodySmallEmphasized,
            \.labelLarge, \.labelLargeEmphasized,
            \.labelMedium, \.labelMediumEmphasized,
            \.labelSmall, \.labelSmallEmphasized,
        ]
    }
}

private struct ExpressiveTypographyKey: EnvironmentKey {
    static let defaultValue = ExpressiveTypography()
}

public extension EnvironmentValues {
    /// The type scale components set their text in.
    var expressiveTypography: ExpressiveTypography {
        get { self[ExpressiveTypographyKey.self] }
        set { self[ExpressiveTypographyKey.self] = newValue }
    }
}

public extension View {
    /// Sets the text of every ExpressiveUI component beneath this view in `typography`.
    func expressiveTypography(_ typography: ExpressiveTypography) -> some View {
        environment(\.expressiveTypography, typography)
    }

    /// Sets this text in a role of the type scale in effect: font, tracking and line height.
    ///
    /// Meant for a `Text`. The line height is made up with leading and padding, so on a view that
    /// is not one run of text use ``expressiveFont(_:)``, which leaves the box alone.
    func expressiveTextStyle(_ role: KeyPath<ExpressiveTypography, ExpressiveTextStyle>) -> some View {
        modifier(ExpressiveTextStyleModifier(role: role, box: .text))
    }

    /// Sets the font and tracking of a role without its line height, for a slot that may hold more
    /// than one run of text, or none.
    func expressiveFont(_ role: KeyPath<ExpressiveTypography, ExpressiveTextStyle>) -> some View {
        modifier(ExpressiveTextStyleModifier(role: role, box: .none))
    }
}

extension View {
    /// Sets a slot's text in a role, on the role's lines. For a slot that usually holds a word or two
    /// but may hold anything: what is taller than one line keeps its height, so an icon or a picture
    /// in the slot is left as it is.
    func expressiveSlotTextStyle(_ role: KeyPath<ExpressiveTypography, ExpressiveTextStyle>) -> some View {
        modifier(ExpressiveTextStyleModifier(role: role, box: .slot))
    }
}

private struct ExpressiveTextStyleModifier: ViewModifier {
    enum Box { case none, text, slot }

    @Environment(\.expressiveTypography) private var typography
    @ScaledMetric private var scale: CGFloat

    let role: KeyPath<ExpressiveTypography, ExpressiveTextStyle>
    let box: Box

    init(role: KeyPath<ExpressiveTypography, ExpressiveTextStyle>, box: Box) {
        self.role = role
        self.box = box
        // The environment cannot be read from an initialiser, so the curve comes from Material's own
        // scale. A custom one changes the size and the face, and keeps the role.
        _scale = ScaledMetric(wrappedValue: 1, relativeTo: ExpressiveTypography()[keyPath: role].relativeTo)
    }

    @ViewBuilder
    func body(content: Content) -> some View {
        let style = typography[keyPath: role]
        let text = content
            .font(style.font(scale: scale))
            .tracking(style.fontName == nil ? 0 : style.tracking * scale)
        let leading = max(style.lineHeight * scale - style.naturalLineHeight(scale: scale), 0)
        switch box {
        case .none:
            text
        case .text:
            ExpressiveLineBox(lineHeight: style.lineHeight * scale) { text.lineSpacing(leading) }
        case .slot:
            ExpressiveSlotLineBox(lineHeight: style.lineHeight * scale) { text.lineSpacing(leading) }
        }
    }
}

/// Lays a run of text out on lines of a given height, with the glyphs centred on them as Android
/// centres them.
///
/// The leading between lines is asked for up front, from the font's own metrics. What the platform
/// then makes of a line — it rounds, and not the same way on a phone and a Mac — is only known once
/// the text has been laid out, so the box is made from the baselines it reports rather than from the
/// same prediction again. That is what keeps one line exactly as tall as its role says.
struct ExpressiveLineBox: Layout {
    let lineHeight: CGFloat

    private func height(of text: ViewDimensions) -> CGFloat {
        let between = text[.lastTextBaseline] - text[.firstTextBaseline]
        let natural = text.height - between
        guard natural > 0, lineHeight > 0 else { return text.height }
        let lines = (between / max(lineHeight, natural)).rounded() + 1
        return lines * lineHeight
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let text = subviews.first?.dimensions(in: textProposal(proposal)) else { return .zero }
        return CGSize(width: text.width, height: height(of: text))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let subview = subviews.first else { return }
        let size = subview.sizeThatFits(textProposal(proposal))
        subview.place(
            at: CGPoint(x: bounds.minX, y: bounds.midY - size.height / 2),
            proposal: textProposal(proposal)
        )
    }

    /// Text given less height than it wants truncates to the lines that fit, and it is about to be
    /// given the height of its line box, which for a tight role is less than its own.
    private func textProposal(_ proposal: ProposedViewSize) -> ProposedViewSize {
        guard let height = proposal.height, height.isFinite, height > 0 else { return proposal }
        let lines = max((height / max(lineHeight, 1)).rounded(.down), 1)
        return ProposedViewSize(width: proposal.width, height: max(height, lines * lineHeight * 1.3))
    }

    func explicitAlignment(
        of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) -> CGFloat? {
        guard guide == .firstTextBaseline || guide == .lastTextBaseline, let subview = subviews.first else { return nil }
        let text = subview.dimensions(in: textProposal(proposal))
        return bounds.midY - text.height / 2 + text[guide]
    }
}

/// Gives a slot the height its lines have in the role, or its own if that is more. The platform draws
/// the last line without the leading it puts between lines, so a text alone comes out short of it.
private struct ExpressiveSlotLineBox: Layout {
    let lineHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let slot = subviews.first?.dimensions(in: proposal) else { return .zero }
        // An icon beside the text has a baseline of its own a point or two away. Only a whole line
        // between the first and the last means that there are more of them.
        let between = max(slot[.lastTextBaseline] - slot[.firstTextBaseline], 0)
        let lines = lineHeight > 0 ? (between / lineHeight).rounded() + 1 : 0
        return CGSize(width: slot.width, height: max(slot.height, lines * lineHeight))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading, proposal: proposal)
    }
}
