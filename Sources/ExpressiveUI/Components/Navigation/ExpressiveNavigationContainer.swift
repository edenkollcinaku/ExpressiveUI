import SwiftUI

// What the bars and the rails have in common: the list their destinations can be made from, and the
// surface they are on.

/// One destination in a navigation bar or rail, as a value.
///
/// The icon is an SF Symbol name so a call site needs no asset catalogue, and the label is a
/// `LocalizedStringKey`, which means a literal here is looked up in the app's `Localizable.strings`
/// for free.
///
/// Material draws the selected destination's icon filled and the rest outlined. SF Symbols has the
/// same pair under a `.fill` suffix, but not for every symbol, so the filled one is passed rather
/// than guessed: `selectedSystemImage` is used while this destination is the current one, and when
/// it is left out the same glyph serves both states.
///
/// The same array goes in a bar and in a rail, so an app that shows one on a phone and the other on an
/// iPad has one list of destinations.
public struct ExpressiveNavigationBarItem<Value: Hashable>: Identifiable {
    public var id: Value { value }
    /// What `selection` is set to when this destination is chosen.
    public var value: Value
    /// The icon shown while this destination is not the current one — Material's outlined variant.
    public var systemImage: String
    /// The icon shown while it is. Leave it out to keep `systemImage` in both states.
    public var selectedSystemImage: String?
    /// Nil leaves the icon alone in the middle of its pill. Material asks for a label. An item without
    /// one needs an `accessibilityLabel`.
    public var label: LocalizedStringKey?
    /// A dot, a number or a word on the icon's corner.
    public var badge: ExpressiveNavigationBadge?
    /// Spoken in place of `label`. Required in practice only for an item with no label at all.
    public var accessibilityLabel: LocalizedStringKey?
    public var isEnabled: Bool

    public init(
        value: Value,
        systemImage: String,
        selectedSystemImage: String? = nil,
        label: LocalizedStringKey? = nil,
        badge: ExpressiveNavigationBadge? = nil,
        accessibilityLabel: LocalizedStringKey? = nil,
        isEnabled: Bool = true
    ) {
        self.value = value
        self.systemImage = systemImage
        self.selectedSystemImage = selectedSystemImage
        self.label = label
        self.badge = badge
        self.accessibilityLabel = accessibilityLabel
        self.isEnabled = isEnabled
    }
}

/// The destinations of a bar or a rail that was given an array of them.
public struct ExpressiveNavigationItems<Value: Hashable>: View {
    let selection: Binding<Value>
    let items: [ExpressiveNavigationBarItem<Value>]
    let onReselect: ((Value) -> Void)?

    public var body: some View {
        ForEach(items) { item in
            ExpressiveNavigationItem(item, isSelected: item.value == selection.wrappedValue) {
                let isCurrent = item.value == selection.wrappedValue
                selection.wrappedValue = item.value
                if isCurrent { onReselect?(item.value) }
            }
            .disabled(!item.isEnabled)
        }
    }
}

// MARK: - The surface

extension View {
    /// Has the destinations read as the tabs of one bar. Only them: what is in a rail's header is not a
    /// destination, and a menu button read as "tab, 1 of 4" would be taken for one.
    func expressiveNavigationTabs() -> some View {
        accessibilityElement(children: .contain).modifier(TabBarTrait())
    }

    /// Puts a bar's or a rail's destinations on their container.
    ///
    /// The container reaches into the safe area beside it and the destinations stay out of it, which is
    /// what Compose's `windowInsets` parameter is for.
    ///
    /// - Parameter clips: Whether what runs over the container's edge is cut off, as a `Surface` cuts it
    ///   off. A rail needs it, whose labels are wider than it is until it has opened.
    func expressiveNavigationSurface(
        _ color: Color, contentColor: Color?, shape: ExpressiveCornerShape = ExpressiveCornerShape(.none),
        edges: Edge.Set, clips: Bool = false
    ) -> some View {
        modifier(
            ExpressiveNavigationSurface(color: color, contentColor: contentColor, shape: shape, edges: edges, clips: clips)
        )
    }
}

private struct ExpressiveNavigationSurface: ViewModifier {
    @Environment(\.expressiveColors) private var theme
    @Environment(\.expressiveContentColor) private var surrounding
    @Environment(\.expressiveTonalElevation) private var tonalElevation

    let color: Color
    let contentColor: Color?
    let shape: ExpressiveCornerShape
    let edges: Edge.Set
    let clips: Bool

    func body(content: Content) -> some View {
        content
            .accessibilityElement(children: .contain)
            .expressiveContentColor(contentColor ?? theme.contentColor(for: color) ?? surrounding)
            .modifier(ExpressiveNavigationClip(shape: clips ? shape : nil, edges: edges))
            .background {
                shape.fill(theme.tinted(color, at: tonalElevation))
                    .ignoresSafeArea(edges: edges)
                    // A `Surface` keeps the touches that land on it from the page behind it.
                    .contentShape(Rectangle())
                    .onTapGesture {}
                    .accessibilityHidden(true)
            }
    }
}

private struct ExpressiveNavigationClip: ViewModifier {
    let shape: ExpressiveCornerShape?
    let edges: Edge.Set

    @ViewBuilder
    func body(content: Content) -> some View {
        if let shape {
            content.mask { shape.ignoresSafeArea(edges: edges) }.contentShape(shape)
        } else {
            content
        }
    }
}

// MARK: - The row

/// How an ``ExpressiveShortNavigationBar`` shares its width out. Compose's
/// `ShortNavigationBarArrangement`.
public enum ExpressiveShortNavigationBarArrangement: Hashable, Sendable {
    /// Every destination gets the same share of the bar. For a narrow window.
    case equalWeight
    /// The destinations are grouped in the middle, with more room at the sides the fewer there are.
    /// For a wider one.
    case centered
}

/// Lays the destinations of a bar out. `NavigationBar`'s row, and the short bar's
/// `EqualWeightContentMeasurePolicy` and `CenteredContentMeasurePolicy`.
struct ExpressiveNavigationRow: Layout {
    var arrangement = ExpressiveShortNavigationBarArrangement.equalWeight
    var spacing: CGFloat = 0
    let minHeight: CGFloat
    /// Whether every item is made as high as the highest, or keeps to the middle at its own height.
    let stretchesItems: Bool

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let columns = columns(in: width, subviews)
        let heights = zip(subviews, columns.widths).map {
            $0.sizeThatFits(ProposedViewSize(width: $1, height: nil)).height
        }
        return CGSize(width: width ?? columns.end, height: max(minHeight, heights.max() ?? 0))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let columns = columns(in: bounds.width, subviews)
        for (index, subview) in subviews.enumerated() {
            let width = columns.widths[index]
            subview.place(
                at: CGPoint(x: bounds.minX + columns.starts[index], y: bounds.midY), anchor: .leading,
                proposal: ProposedViewSize(width: width, height: stretchesItems ? bounds.height : nil)
            )
        }
    }

    private func columns(in width: CGFloat?, _ subviews: Subviews) -> Columns {
        Columns(
            arrangement: arrangement, spacing: spacing, count: subviews.count, width: width,
            naturalWidths: { subviews.map { $0.sizeThatFits(.unspecified).width } }
        )
    }

    /// Where the items begin and how wide each is.
    struct Columns: Equatable {
        private(set) var starts: [CGFloat] = []
        private(set) var widths: [CGFloat] = []
        var end: CGFloat { (starts.last ?? 0) + (widths.last ?? 0) }

        init(
            arrangement: ExpressiveShortNavigationBarArrangement, spacing: CGFloat, count: Int, width: CGFloat?,
            naturalWidths: () -> [CGFloat]
        ) {
            guard count > 0 else { return }
            var x: CGFloat = 0
            if let width {
                let share = max((width - spacing * CGFloat(count - 1)) / CGFloat(count), 0)
                switch arrangement {
                case .equalWeight:
                    widths = Array(repeating: share, count: count)
                case .centered:
                    var margin = Self.margin(count: count, width: width)
                    let least = (width - margin * 2) / CGFloat(count)
                    widths = naturalWidths().map { natural in
                        guard natural > least else { return least }
                        // An item that needs more gets it from the margins, up to an equal share.
                        margin -= (min(natural, share) - least) / 2
                        return min(natural, share)
                    }
                    x = margin
                }
            } else {
                widths = naturalWidths()
            }
            for width in widths {
                starts.append(x)
                x += width + spacing
            }
        }

        /// `calculateCenteredContentHorizontalPadding`: three items take up 60% of the bar, and each
        /// one more takes another 10%, up to six.
        static func margin(count: Int, width: CGFloat) -> CGFloat {
            count > 6 ? 0 : CGFloat(100 - 10 * (count + 3)) / 200 * width
        }
    }
}
