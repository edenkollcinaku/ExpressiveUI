// The way the button closes and opens is ported from Compose's FloatingActionButton.kt.

import SwiftUI

/// The sizes of an extended floating action button.
///
/// Each is the height of the plain FAB it collapses to, so its names run one step ahead of
/// ``ExpressiveFABSize``: the small extended button is as tall as the baseline FAB.
public enum ExpressiveExtendedFABSize: CaseIterable, Sendable {
    /// 56. `SmallExtendedFloatingActionButton`.
    case small
    /// 80. `MediumExtendedFloatingActionButton`.
    case medium
    /// 96. `LargeExtendedFloatingActionButton`.
    case large
    /// 56, with a smaller label and more room around it. `ExtendedFloatingActionButton`, from before
    /// Expressive, which it is kept to match.
    case baseline

    /// `ContainerHeight` of `ExtendedFabSmallTokens` and its siblings. A minimum: the button grows
    /// with its text.
    var height: CGFloat {
        switch self {
        case .small, .baseline: return 56
        case .medium: return 80
        case .large: return 96
        }
    }

    /// `ExtendedFabMinimumWidth` is 80. The others are never narrower than the FAB they collapse to.
    var minimumWidth: CGFloat { self == .baseline ? 80 : height }

    /// The size of the icon in the plain FAB of the same height.
    var icon: CGFloat {
        switch self {
        case .small, .baseline: return 24
        case .medium: return 28
        case .large: return 36
        }
    }

    /// Compose passes over `IconLabelSpace` for the medium and the large, which say 16 and 20, as
    /// incorrect.
    var iconSpacing: CGFloat {
        switch self {
        case .small: return 8
        case .medium, .baseline: return 12
        case .large: return 16
        }
    }

    /// `LeadingSpace` and `TrailingSpace`, around the text on its own.
    var padding: CGFloat {
        switch self {
        case .small: return 16
        case .medium: return 26
        case .large: return 28
        case .baseline: return 20
        }
    }

    /// Only the baseline size starts an icon nearer the edge than it starts a text.
    var iconPadding: CGFloat { self == .baseline ? 16 : padding }

    var textStyle: KeyPath<ExpressiveTypography, ExpressiveTextStyle> {
        switch self {
        case .small: return \.titleMedium
        case .medium: return \.titleLarge
        case .large: return \.headlineSmall
        case .baseline: return \.labelLarge
        }
    }

    func corner(in scale: ExpressiveCornerScale) -> ExpressiveCorner {
        switch self {
        case .small, .baseline: return scale.large
        case .medium: return scale.largeIncreased
        case .large: return scale.extraLarge
        }
    }
}

/// Material 3's extended floating action button: a FAB with room to say what it does.
///
/// ```swift
/// Button("Compose", systemImage: "pencil") { compose() }
///     .buttonStyle(.expressiveExtendedFAB(isExpanded: isAtTop))
///
/// Button("Reroute") { reroute() }
///     .buttonStyle(.expressiveExtendedFAB(.medium))
/// ```
///
/// Give it a `Label` for an icon and a text, or a plain text for a button without an icon. With an
/// icon, `isExpanded` closes the button down to a plain FAB and opens it again. The title stays its
/// name for VoiceOver either way.
public struct ExpressiveExtendedFABStyle: ButtonStyle {
    @Environment(\.expressiveCorners) private var corners

    private let size: ExpressiveExtendedFABSize
    private let isExpanded: Bool
    private let color: ExpressiveFABColor
    private let elevation: ExpressiveStateElevation
    private let shape: ExpressiveAnyShape?

    /// - Parameters:
    ///   - size: How tall it is, and how its text is set.
    ///   - isExpanded: Whether the text shows. Has no effect on a button without an icon, which would
    ///     have nothing left.
    ///   - color: What it is painted with.
    ///   - elevation: How high it sits in each state.
    ///   - shape: Something other than the size's own rounded rectangle.
    public init(
        _ size: ExpressiveExtendedFABSize = .small,
        isExpanded: Bool = true,
        color: ExpressiveFABColor = .primaryContainer,
        elevation: ExpressiveStateElevation = .fab,
        shape: (any Shape)? = nil
    ) {
        self.size = size
        self.isExpanded = isExpanded
        self.color = color
        self.elevation = elevation
        self.shape = shape.map { ExpressiveAnyShape($0) }
    }

    public func makeBody(configuration: Configuration) -> some View {
        ExtendedFABTextLayout(size: size) {
            // Compose's `RowScope` content is a row: an image and a text written one after the other sit
            // side by side.
            HStack(spacing: size.iconSpacing) { configuration.label }
                .labelStyle(ExtendedFABLabelStyle(size: size, isExpanded: isExpanded))
                .expressiveSlotTextStyle(size.textStyle)
        }
        .modifier(
            ExpressiveFABContainer(
                shape: shape ?? ExpressiveAnyShape(ExpressiveCornerShape(size.corner(in: corners))),
                color: color,
                elevation: elevation,
                isExpanded: isExpanded,
                isPressed: configuration.isPressed
            )
        )
        // The baseline size loses its padding in one frame, and against a trailing edge that moves it.
        .animation(nil, value: size == .baseline && isExpanded)
    }
}

public extension ButtonStyle where Self == ExpressiveExtendedFABStyle {
    /// Material 3's extended floating action button. See ``ExpressiveExtendedFABStyle``.
    static var expressiveExtendedFAB: ExpressiveExtendedFABStyle { ExpressiveExtendedFABStyle() }

    /// Material 3's extended floating action button. See ``ExpressiveExtendedFABStyle``.
    static func expressiveExtendedFAB(
        _ size: ExpressiveExtendedFABSize = .small,
        isExpanded: Bool = true,
        color: ExpressiveFABColor = .primaryContainer,
        elevation: ExpressiveStateElevation = .fab,
        shape: (any Shape)? = nil
    ) -> ExpressiveExtendedFABStyle {
        ExpressiveExtendedFABStyle(size, isExpanded: isExpanded, color: color, elevation: elevation, shape: shape)
    }
}

// MARK: - Geometry

/// How wide an extended FAB is on its way between the two states, and where its parts sit.
///
/// The two motions are not the same. The Expressive sizes slide one width into the other and let the
/// container's edge cut the text off. The baseline size comes from an older implementation: it drops
/// its padding in one frame and then closes over the text, so its icon jumps to the edge and drifts
/// back to the middle.
struct ExpressiveExtendedFABGeometry: Equatable {
    var width: CGFloat
    var iconX: CGFloat
    var textX: CGFloat

    /// - Parameters:
    ///   - text: The width of the text and the space before it. For the baseline size, of as much of
    ///     them as shows.
    ///   - progress: 0 collapsed, 1 expanded, and past either while the spring settles.
    init(size: ExpressiveExtendedFABSize, icon: CGFloat, text: CGFloat, isExpanded: Bool, progress: CGFloat) {
        switch (size, isExpanded) {
        case (.baseline, true):
            width = max(size.iconPadding + icon + text + size.padding, size.minimumWidth)
            iconX = size.iconPadding
        case (.baseline, false):
            width = max(icon + text, size.height)
            iconX = (width - icon - text) / 2
        default:
            let expanded = max(size.iconPadding + icon + text + size.padding, size.minimumWidth)
            width = max(lerp(size.minimumWidth, expanded, progress), 0)
            iconX = size.iconPadding
        }
        textX = iconX + icon
    }
}

// MARK: - Layout

private extension HorizontalAlignment {
    /// Set by a label that brings its own padding, so that the layout around it can tell. A
    /// `ButtonStyle` is not told whether it was given a `Label` or a text.
    ///
    /// Its value is the label's height. What the label arrives in is made for a text, and keeps room for
    /// the lines of one that is no longer showing.
    enum PaddedFABLabel: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { 0 }
    }

    static let paddedFABLabel = HorizontalAlignment(PaddedFABLabel.self)
}

/// The space around a text on its own. Around a `Label` it does nothing.
private struct ExtendedFABTextLayout: Layout {
    let size: ExpressiveExtendedFABSize

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let label = subviews.first else { return .zero }
        if let height = paddedHeight(label, proposal) {
            return CGSize(width: label.sizeThatFits(proposal).width, height: height)
        }
        let text = label.expressiveTextSize(inner(proposal))
        return CGSize(
            width: max(text.width + 2 * size.padding, size.minimumWidth),
            height: max(text.height, size.height)
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let label = subviews.first else { return }
        if paddedHeight(label, proposal) != nil {
            label.place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading, proposal: proposal)
        } else {
            let text = label.expressiveTextSize(inner(proposal))
            label.place(
                at: CGPoint(x: bounds.midX - text.width / 2, y: bounds.midY),
                anchor: .leading, proposal: inner(proposal)
            )
        }
    }

    /// Nil for a text on its own.
    private func paddedHeight(_ label: LayoutSubview, _ proposal: ProposedViewSize) -> CGFloat? {
        label.dimensions(in: proposal)[explicit: .paddedFABLabel]
    }

    private func inner(_ proposal: ProposedViewSize) -> ProposedViewSize {
        ProposedViewSize(width: proposal.width.map { max($0 - 2 * size.padding, 0) }, height: nil)
    }
}

private struct ExtendedFABLabelStyle: LabelStyle {
    let size: ExpressiveExtendedFABSize
    let isExpanded: Bool

    func makeBody(configuration: Configuration) -> some View {
        ExtendedFABLabel(size: size, isExpanded: isExpanded, title: configuration.title, icon: configuration.icon)
    }
}

private struct ExtendedFABLabel<Title: View, Icon: View>: View {
    @Environment(\.expressiveMotion) private var motion

    let size: ExpressiveExtendedFABSize
    let isExpanded: Bool
    let title: Title
    let icon: Icon

    var body: some View {
        ExpressiveAnimatedNumber(value: isExpanded ? 1 : 0, animation: resize) { progress in
            ExtendedFABLabelLayout(size: size, isExpanded: isExpanded, progress: progress) {
                icon.expressiveIconSize(size.icon)
                ExpressiveAnimatedNumber(value: isExpanded ? 1 : 0, animation: fade) { opacity in
                    text(progress).opacity(opacity)
                }
            }
        }
        .alignmentGuide(.paddedFABLabel) { $0.height }
        // The title is the button's name whether or not there is room for it.
        .accessibilityRepresentation { title }
    }

    @ViewBuilder private func text(_ progress: CGFloat) -> some View {
        let text = title
            .expressiveTextStyle(size.textStyle)
            .padding(.leading, size.iconSpacing)
        if size == .baseline {
            ExpressiveRevealLayout(progress: progress, from: .leading) { text }.clipped()
        } else {
            text
        }
    }

    /// `extendedFabExpandAnimation` fades in on the default spring. Everything else fades on the fast
    /// one.
    private var fade: Animation {
        size == .baseline && isExpanded ? motion.defaultEffects : motion.fastEffects
    }

    /// `extendedFabCollapseAnimation` closes on the default spring. Everything else moves on the fast
    /// one.
    private var resize: Animation {
        size == .baseline && !isExpanded ? motion.defaultSpatial : motion.fastSpatial
    }
}

private struct ExtendedFABLabelLayout: Layout {
    let size: ExpressiveExtendedFABSize
    let isExpanded: Bool
    let progress: CGFloat

    func makeCache(subviews: Subviews) -> ExpressiveOfferedWidth { ExpressiveOfferedWidth() }
    func updateCache(_ cache: inout ExpressiveOfferedWidth, subviews: Subviews) {}

    func sizeThatFits(
        proposal: ProposedViewSize, subviews: Subviews, cache: inout ExpressiveOfferedWidth
    ) -> CGSize {
        guard subviews.count == 2 else { return .zero }
        let icon = subviews[0].sizeThatFits(.unspecified)
        let room = textProposal(proposal, icon: icon, &cache)
        let text = subviews[1].expressiveTextSize(room)
        let geometry = ExpressiveExtendedFABGeometry(
            size: size, icon: icon.width, text: text.width,
            isExpanded: isExpanded, progress: progress
        )
        // Only once it has settled: the spring passes 0 on its way there.
        let isTextGone = !isExpanded && progress == 0
        return CGSize(
            width: geometry.width,
            height: max(size.height, icon.height, isTextGone ? 0 : text.height)
        )
    }

    func placeSubviews(
        in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ExpressiveOfferedWidth
    ) {
        guard subviews.count == 2 else { return }
        let icon = subviews[0].sizeThatFits(.unspecified)
        let room = textProposal(proposal, icon: icon, &cache)
        let geometry = ExpressiveExtendedFABGeometry(
            size: size, icon: icon.width, text: subviews[1].sizeThatFits(room).width,
            isExpanded: isExpanded, progress: progress
        )
        subviews[0].place(
            at: CGPoint(x: bounds.minX + geometry.iconX, y: bounds.midY),
            anchor: .leading, proposal: .unspecified
        )
        subviews[1].place(
            at: CGPoint(x: bounds.minX + geometry.textX, y: bounds.midY),
            anchor: .leading, proposal: room
        )
    }

    private func textProposal(
        _ proposal: ProposedViewSize, icon: CGSize, _ offered: inout ExpressiveOfferedWidth
    ) -> ProposedViewSize {
        let width = offered.resolve(proposal.width, isResting: isExpanded && progress == 1)
        return ProposedViewSize(
            width: width.map { max($0 - size.iconPadding - icon.width - size.padding, 0) },
            height: nil
        )
    }
}
