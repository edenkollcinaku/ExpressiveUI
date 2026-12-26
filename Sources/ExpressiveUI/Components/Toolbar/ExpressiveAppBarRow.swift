import SwiftUI

// Ported from AppBarRow.kt, AppBarColumn.kt and AppBarDsl.kt of `androidx.compose.material3`.

/// Buttons side by side, as many as there is room for, and a menu behind three dots with the others.
/// Compose's `AppBarRow`.
///
/// ```swift
/// ExpressiveFloatingToolbar {
///     ExpressiveAppBarRow(items: [
///         .init(systemImage: "bold", label: "Bold", isOn: $isBold),
///         .init(systemImage: "italic", label: "Italic", isOn: $isItalic),
///         .init(systemImage: "link", label: "Link") { insertLink() }
///     ], maxItemCount: 5)
/// }
/// ```
///
/// Give it to a toolbar beside other views, or to anything else that has a row of actions. A toolbar
/// made from `items` alone does this by itself.
public struct ExpressiveAppBarRow: View {
    private let content: ExpressiveToolbarItemContent

    /// - Parameters:
    ///   - maxItemCount: The most places there are, however much room. The three dots take one of them
    ///     if they are needed.
    ///   - overflowLabel: What VoiceOver reads for the three dots.
    public init(
        items: [ExpressiveToolbarItem],
        maxItemCount: Int = .max,
        overflowLabel: LocalizedStringKey = "More options"
    ) {
        content = ExpressiveToolbarItemContent(
            items: items, axis: .horizontal, maxItemCount: maxItemCount, overflowLabel: overflowLabel
        )
    }

    /// - Parameter overflowIndicator: A button of your own in place of the three dots. It opens the
    ///   menu by setting the binding it is given.
    public init<Indicator: View>(
        items: [ExpressiveToolbarItem],
        maxItemCount: Int = .max,
        @ViewBuilder overflowIndicator: @escaping (_ showsMenu: Binding<Bool>) -> Indicator
    ) {
        content = ExpressiveToolbarItemContent(
            items: items, axis: .horizontal, maxItemCount: maxItemCount, overflowLabel: "",
            overflowIndicator: { AnyView(overflowIndicator($0)) }
        )
    }

    public var body: some View { content }
}

/// Buttons one below the other, as many as there is room for, and a menu behind three dots with the
/// others. Compose's `AppBarColumn`, for a vertical toolbar. See ``ExpressiveAppBarRow``.
public struct ExpressiveAppBarColumn: View {
    private let content: ExpressiveToolbarItemContent

    /// - Parameters:
    ///   - maxItemCount: The most places there are, however much room. The three dots take one of them
    ///     if they are needed.
    ///   - overflowLabel: What VoiceOver reads for the three dots.
    public init(
        items: [ExpressiveToolbarItem],
        maxItemCount: Int = .max,
        overflowLabel: LocalizedStringKey = "More options"
    ) {
        content = ExpressiveToolbarItemContent(
            items: items, axis: .vertical, maxItemCount: maxItemCount, overflowLabel: overflowLabel
        )
    }

    /// - Parameter overflowIndicator: A button of your own in place of the three dots. It opens the
    ///   menu by setting the binding it is given.
    public init<Indicator: View>(
        items: [ExpressiveToolbarItem],
        maxItemCount: Int = .max,
        @ViewBuilder overflowIndicator: @escaping (_ showsMenu: Binding<Bool>) -> Indicator
    ) {
        content = ExpressiveToolbarItemContent(
            items: items, axis: .vertical, maxItemCount: maxItemCount, overflowLabel: "",
            overflowIndicator: { AnyView(overflowIndicator($0)) }
        )
    }

    public var body: some View { content }
}

/// What the `items` initialisers of the toolbars build: an ``ExpressiveAppBarRow``, or the column in a
/// vertical toolbar.
public struct ExpressiveToolbarItemContent: View {
    @Environment(\.expressiveToolbarAxis) private var surroundingAxis
    @Environment(\.expressiveMinimumInteractiveSize) private var minimum
    /// Nil until the layout has counted them.
    @State private var visibleCount: Int?
    @State private var showsMenu = false

    let items: [ExpressiveToolbarItem]
    /// Nil is the toolbar's.
    var axis: Axis?
    var maxItemCount = Int.max
    var overflowLabel: LocalizedStringKey = "More options"
    /// How to spread the buttons over the whole width. Nil packs them together.
    var arrangement: ExpressiveToolbarArrangement?
    var overflowIndicator: ((Binding<Bool>) -> AnyView)?

    public var body: some View {
        let axis = axis ?? surroundingAxis
        let menuItems = items.dropFirst(visibleCount ?? items.count).map(\.menuItem)
        ExpressiveToolbarOverflowLayout(axis: axis, maxItemCount: maxItemCount, arrangement: arrangement) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                ExpressiveToolbarButton(item: item)
                    .modifier(ExpressiveToolbarOverflowCell(isVisible: visibleCount.map { index < $0 } ?? true))
            }
            indicator
                .expressiveDropdownMenu(isPresented: $showsMenu, items: menuItems)
                .modifier(ExpressiveToolbarOverflowCell(isVisible: visibleCount == nil || !menuItems.isEmpty))
            // As wide as there are buttons to be seen. A layout can only say so in the sizes it hands out.
            GeometryReader { proxy in
                Color.clear.preference(key: ExpressiveToolbarVisibleCount.self, value: Int(proxy.size.width.rounded()))
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .onPreferenceChange(ExpressiveToolbarVisibleCount.self) { visibleCount = $0 < 0 ? nil : $0 }
        .onChange(of: menuItems.isEmpty) { if $0 { showsMenu = false } }
        .environment(\.expressiveToolbarAxis, axis)
        // The alignment lines of Compose come through a layout. These have to be passed on.
        .layoutValue(
            key: ExpressiveInteractiveInset.self,
            value: visibleCount == 0 ? nil : items.first?.inset(in: minimum, along: axis)
        )
    }

    /// `AppBarOverflowIndicator`, with `MoreVert`.
    @ViewBuilder private var indicator: some View {
        if let overflowIndicator {
            overflowIndicator($showsMenu)
        } else {
            ExpressiveToolbarButton(
                item: ExpressiveToolbarItem(systemImage: "", label: overflowLabel) { showsMenu.toggle() }
                    .iconContent { Image(systemName: "ellipsis").rotationEffect(.degrees(90)) }
            )
        }
    }
}

private struct ExpressiveToolbarVisibleCount: PreferenceKey {
    static let defaultValue = -1
    static func reduce(value: inout Int, nextValue: () -> Int) { value = max(value, nextValue()) }
}

// MARK: - Layout

/// A button of a row that may have no room for it. There it is given no size, and must not be drawn,
/// touched, read out or tabbed to.
private struct ExpressiveToolbarOverflowCell: ViewModifier {
    let isVisible: Bool

    func body(content: Content) -> some View {
        Room { content }
            .clipShape(Clip())
            .disabled(!isVisible)
            .allowsHitTesting(isVisible)
            .expressiveAccessibilityHidden(!isVisible)
    }

    /// As large as its content, unless it is given nothing.
    private struct Room: Layout {
        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            proposal == .zero ? .zero : subviews.first?.sizeThatFits(proposal) ?? .zero
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            subviews.first?.place(at: bounds.origin, proposal: proposal == .zero ? .unspecified : proposal)
        }
    }

    /// Takes away what has no room, and nothing from what has, which may cast a shadow.
    private struct Clip: Shape {
        func path(in rect: CGRect) -> Path {
            rect.isEmpty ? Path() : Path(rect.insetBy(dx: -100, dy: -100))
        }
    }
}

/// `OverflowMeasurePolicy`. The last two subviews are the overflow indicator, and one that is told in its
/// width how many of the others can be seen.
struct ExpressiveToolbarOverflowLayout: Layout {
    let axis: Axis
    let maxItemCount: Int
    let arrangement: ExpressiveToolbarArrangement?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = shown(proposal, subviews).map(\.size)
        let length = sizes.reduce(0) { $0 + axis.main($1) }
        let spread = arrangement == nil ? nil : axis.main(proposal).flatMap { $0.isFinite ? $0 : nil }
        return axis.size(max(length, spread ?? 0), sizes.map(axis.cross).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let shown = shown(proposal, subviews)
        let lengths = shown.map { axis.main($0.size) }
        let offsets = arrangement.map {
            ExpressiveToolbarRowGeometry.offsets(
                for: lengths, in: axis.main(bounds.size), arrangement: $0, leading: 0, trailing: 0
            )
        } ?? lengths.indices.map { lengths[..<$0].reduce(0, +) }

        for (item, offset) in zip(shown, offsets) {
            subviews[item.index].place(
                at: axis.point(offset, (axis.cross(bounds.size) - axis.cross(item.size)) / 2, in: bounds),
                proposal: ProposedViewSize(item.size)
            )
        }
        for index in subviews.indices.dropLast() where !shown.contains(where: { $0.index == index }) {
            subviews[index].place(at: bounds.origin, proposal: .zero)
        }
        let count = shown.filter { $0.index < subviews.count - 2 }.count
        subviews.last?.place(at: bounds.origin, proposal: ProposedViewSize(width: CGFloat(count), height: 0))
    }

    /// The subviews there is room for, and the indicator if that is not all of them.
    private func shown(_ proposal: ProposedViewSize, _ subviews: Subviews) -> [(index: Int, size: CGSize)] {
        // Each is as large as it likes: a button does not shrink.
        let offered = axis.proposal(nil, axis.cross(proposal))
        let items = subviews.indices.dropLast(2)
        let sizes = subviews.dropLast().map { $0.sizeThatFits(offered) }
        let count = ExpressiveToolbarOverflow.visibleCount(
            of: items.map { axis.main(sizes[$0]) }, indicator: axis.main(sizes[items.count]),
            in: axis.main(proposal), maxItemCount: maxItemCount
        )
        let indices = Array(items.prefix(count)) + (count < items.count ? [items.count] : [])
        return indices.map { ($0, sizes[$0]) }
    }
}
