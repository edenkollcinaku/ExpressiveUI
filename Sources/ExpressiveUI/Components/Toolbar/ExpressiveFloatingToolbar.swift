import SwiftUI

/// The floating action button a floating toolbar can carry beside it.
///
/// A description rather than a view, because the toolbar owns the FAB's size: it is medium (80pt)
/// while the toolbar is collapsed and baseline (56pt) once it has opened, and that only works if
/// the toolbar is the one deciding. Compose says the same thing the other way round — pass a view
/// and it must carry `Modifier.fillMaxSize()`.
public struct ExpressiveToolbarFAB {
    public var systemImage: String
    /// Spoken, not drawn.
    public var label: LocalizedStringKey
    public var action: () -> Void

    public init(
        systemImage: String = "plus",
        label: LocalizedStringKey,
        action: @escaping () -> Void
    ) {
        self.systemImage = systemImage
        self.label = label
        self.action = action
    }
}

/// Material 3's floating toolbar: a capsule of actions that floats over the content it acts on.
///
/// ```swift
/// ExpressiveFloatingToolbar(items: [
///     .init(systemImage: "bold", label: "Bold", isSelected: isBold) { toggleBold() },
///     .init(systemImage: "italic", label: "Italic", isSelected: isItalic) { toggleItalic() },
///     .init(systemImage: "link", label: "Link") { insertLink() }
/// ])
/// ```
///
/// Place it with ``SwiftUI/View/expressiveFloatingToolbar(alignment:_:)``, which holds it off the
/// edge by the `ScreenOffset` the spec names:
///
/// ```swift
/// editor
///     .expressiveFloatingToolbar(alignment: .bottom) {
///         ExpressiveFloatingToolbar(expanded: isEditing, items: items)
///     }
/// ```
///
/// This is Compose's `HorizontalFloatingToolbar`. Where ``ExpressiveDockedToolbar`` is part of the
/// screen's furniture, this one belongs to the content: it floats above it, it can be put anywhere,
/// and it collapses to get out of the way.
///
/// ## Collapsing
///
/// `expanded` drives what `leading` and `trailing` do — collapsed, only `content` is left, and the
/// two sides slide back under it. Content that must never leave goes in `content`; everything else
/// goes to one of the sides. A toolbar with no sides is unaffected by `expanded`, which is Compose's
/// behaviour too.
///
/// With a FAB, `expanded` does more: collapsed, the toolbar shrinks away entirely and the FAB grows
/// into the medium size to become the one action on screen.
///
/// Compose can drive that state from scrolling, through a `FloatingToolbarScrollBehavior` or
/// `Modifier.floatingToolbarVerticalNestedScroll`. There is no equivalent here: `expanded` is a
/// plain `Bool` the call site owns, so whatever the screen already knows — editing, selecting, a
/// scroll offset it tracks itself — can decide it.
///
/// ## Accessibility
///
/// Compose keeps the toolbar expanded whenever a touch exploration service is running, on the
/// grounds that a control which hides itself cannot be found by one. Pass `expanded: true` when
/// `UIAccessibility.isVoiceOverRunning`, or leave a collapsing toolbar's actions reachable
/// somewhere else.
public struct ExpressiveFloatingToolbar<Leading: View, Content: View, Trailing: View>: View {
    @Environment(\.expressiveColors) private var colors

    private let expanded: Bool
    private let variant: ExpressiveToolbarVariant
    private let fab: ExpressiveToolbarFAB?
    private let fabPosition: ExpressiveToolbarFABPosition
    private let leading: Leading
    private let content: Content
    private let trailing: Trailing

    /// - Parameters:
    ///   - expanded: Whether the sides are showing. See *Collapsing*.
    ///   - variant: Which colour set to paint with. See ``ExpressiveToolbarVariant``.
    ///   - leading: Actions revealed before `content` while expanded.
    ///   - content: The actions that are always there.
    ///   - trailing: Actions revealed after `content` while expanded.
    public init(
        expanded: Bool = true,
        variant: ExpressiveToolbarVariant = .standard,
        @ViewBuilder leading: () -> Leading,
        @ViewBuilder content: () -> Content,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.expanded = expanded
        self.variant = variant
        self.fab = nil
        self.fabPosition = .trailing
        self.leading = leading()
        self.content = content()
        self.trailing = trailing()
    }

    fileprivate init(
        expanded: Bool,
        variant: ExpressiveToolbarVariant,
        fab: ExpressiveToolbarFAB?,
        fabPosition: ExpressiveToolbarFABPosition,
        leading: Leading,
        content: Content,
        trailing: Trailing
    ) {
        self.expanded = expanded
        self.variant = variant
        self.fab = fab
        self.fabPosition = fabPosition
        self.leading = leading
        self.content = content
        self.trailing = trailing
    }

    private var palette: ExpressiveToolbarPalette {
        ExpressiveToolbarPalette(variant, colors: colors)
    }

    private var progress: CGFloat { expanded ? 1 : 0 }

    public var body: some View {
        Group {
            if let fab {
                WithFABLayout(progress: progress, position: fabPosition) {
                    capsule {
                        // Compose drops the sides in the FAB overload: the toolbar itself is what
                        // collapses, so there is nothing for them to hide behind.
                        row { content }
                    }
                    FAB(fab: fab, palette: palette)
                }
            } else {
                capsule {
                    row {
                        Reveal(progress: progress, anchor: .leading) { leading }
                            .clipped()
                        content
                        Reveal(progress: progress, anchor: .trailing) { trailing }
                            .clipped()
                    }
                }
            }
        }
        .environment(\.expressiveToolbarVariant, variant)
        // One spring for the whole thing, so the sides' widths, the toolbar's own width, and the
        // FAB's size are all interpolated by the same motion and land together.
        // `FloatingToolbarDefaults.animationSpec()` is `MotionSchemeKeyTokens.FastSpatial`.
        .animation(ExpressiveMotion.fastSpatial, value: expanded)
    }

    private func row<RowContent: View>(@ViewBuilder _ content: () -> RowContent) -> some View {
        HStack(spacing: 0) {
            content()
        }
        // What Compose does with `LocalContentColor`, so content that is not an
        // ``ExpressiveToolbarButton`` — a divider, a label — is still the toolbar's own tone.
        .foregroundStyle(palette.content)
    }

    private func capsule<CapsuleContent: View>(
        @ViewBuilder _ content: () -> CapsuleContent
    ) -> some View {
        // `Fitted` is what makes a collapsing toolbar collapse: the buttons inside are a fixed
        // size and will not shrink for anybody, so being handed a narrower width has to mean being
        // *cut* to it rather than squeezed into it.
        Fitted {
            content()
                .padding(ExpressiveToolbarMetrics.floatingContentPadding)
        }
        .frame(minHeight: ExpressiveToolbarMetrics.floatingHeight)
        // Clipped before the background, not after, so the container keeps its shadow while the
        // content is cut to the shape. The capsule is the clip as well as the fill: a toolbar
        // halfway into a collapse ends in a round cap rather than a sliced edge.
        .clipShape(Capsule(style: .continuous))
        .background {
            Capsule(style: .continuous)
                .fill(palette.container)
                // `FloatingToolbarTokens.ContainerElevation` is level 3.
                //
                // `FloatingToolbarDefaults` does not read it: it hardcodes level 0 expanded and
                // collapsed, level 1 expanded with a FAB, each under a `TODO read from token`.
                // Those are placeholders waiting for this token, and a floating toolbar with no
                // shadow does not float — so the token is what this casts, at every state, rather
                // than the stopgap.
                //
                // Cast by the container alone. A shadow on the whole toolbar would be inherited by
                // everything drawn inside it, and every selected button would come out with a
                // shadow of its own.
                .expressiveElevation(.level3)
        }
    }
}

// MARK: - Shorthands

public extension ExpressiveFloatingToolbar where Leading == EmptyView, Trailing == EmptyView {
    /// A toolbar whose actions are always showing.
    init(
        expanded: Bool = true,
        variant: ExpressiveToolbarVariant = .standard,
        @ViewBuilder content: () -> Content
    ) {
        self.init(
            expanded: expanded,
            variant: variant,
            fab: nil,
            fabPosition: .trailing,
            leading: EmptyView(),
            content: content(),
            trailing: EmptyView()
        )
    }

    /// A toolbar with a FAB beside it, which is Compose's second `HorizontalFloatingToolbar`
    /// overload.
    ///
    /// Collapsed, the toolbar is gone and the FAB has grown to medium; expanded, the FAB steps back
    /// to its baseline size and the toolbar unrolls from it. The pair keeps a constant footprint
    /// throughout — the FAB is anchored to the far edge of a box that never changes size — so
    /// collapsing cannot drag the one control the user is reaching for across the screen.
    ///
    /// - Parameters:
    ///   - expanded: Whether the toolbar is showing beside the FAB.
    ///   - variant: Which colour set to paint with. The FAB follows it: `primaryContainer` for
    ///     standard, `tertiaryContainer` for vibrant.
    ///   - fab: The action that stays when everything else has gone.
    ///   - fabPosition: Which side the FAB sits on. `.trailing` by default, as in Compose.
    ///   - content: The toolbar's actions.
    init(
        expanded: Bool,
        variant: ExpressiveToolbarVariant = .standard,
        fab: ExpressiveToolbarFAB,
        fabPosition: ExpressiveToolbarFABPosition = .trailing,
        @ViewBuilder content: () -> Content
    ) {
        self.init(
            expanded: expanded,
            variant: variant,
            fab: fab,
            fabPosition: fabPosition,
            leading: EmptyView(),
            content: content(),
            trailing: EmptyView()
        )
    }
}

public extension ExpressiveFloatingToolbar where Leading == EmptyView {
    /// A toolbar whose trailing actions come and go with `expanded`.
    init(
        expanded: Bool,
        variant: ExpressiveToolbarVariant = .standard,
        @ViewBuilder content: () -> Content,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.init(
            expanded: expanded,
            variant: variant,
            fab: nil,
            fabPosition: .trailing,
            leading: EmptyView(),
            content: content(),
            trailing: trailing()
        )
    }
}

public extension ExpressiveFloatingToolbar where Trailing == EmptyView {
    /// A toolbar whose leading actions come and go with `expanded`.
    init(
        expanded: Bool,
        variant: ExpressiveToolbarVariant = .standard,
        @ViewBuilder leading: () -> Leading,
        @ViewBuilder content: () -> Content
    ) {
        self.init(
            expanded: expanded,
            variant: variant,
            fab: nil,
            fabPosition: .trailing,
            leading: leading(),
            content: content(),
            trailing: EmptyView()
        )
    }
}

public extension ExpressiveFloatingToolbar
where Leading == EmptyView, Content == ExpressiveToolbarItemContent, Trailing == EmptyView {
    /// The same toolbar, built from a list of actions.
    init(
        expanded: Bool = true,
        variant: ExpressiveToolbarVariant = .standard,
        items: [ExpressiveToolbarItem]
    ) {
        self.init(expanded: expanded, variant: variant) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                ExpressiveToolbarButton(item: item)
            }
        }
    }

    /// The same toolbar with a FAB, built from a list of actions.
    init(
        expanded: Bool,
        variant: ExpressiveToolbarVariant = .standard,
        fab: ExpressiveToolbarFAB,
        fabPosition: ExpressiveToolbarFABPosition = .trailing,
        items: [ExpressiveToolbarItem]
    ) {
        self.init(expanded: expanded, variant: variant, fab: fab, fabPosition: fabPosition) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                ExpressiveToolbarButton(item: item)
            }
        }
    }
}

// MARK: - Placement

public extension View {
    /// Floats `toolbar` over this view, held off the edge by the spec's own `ScreenOffset`.
    ///
    /// `FloatingToolbarTokens.HorizontalContainerExternalSpace` is 16, which is what this insets by
    /// on every edge. The vertical toolbar's 24 is a different token and not this one.
    ///
    /// An overlay rather than a `safeAreaInset`: a floating toolbar floats *over* the content, so it
    /// takes no room from it. Which means long content can end up underneath — give the scrolling
    /// view its own bottom padding of about 80pt where that matters, the way you would for a FAB.
    ///
    /// - Parameters:
    ///   - alignment: Where in the view it sits. `.bottom` by default, and `.bottomTrailing` for a
    ///     toolbar that carries a FAB — a corner rather than the centre, because that pair keeps a
    ///     constant footprint: collapsed and centred, the FAB is left at the far end of a box that
    ///     is now mostly empty and sits well right of the centre line. Aligned to the corner it is
    ///     anchored to, the empty half falls outside the screen instead. Centre a FAB toolbar only
    ///     if it never collapses.
    ///   - toolbar: The toolbar.
    func expressiveFloatingToolbar<Toolbar: View>(
        alignment: Alignment = .bottom,
        @ViewBuilder _ toolbar: () -> Toolbar
    ) -> some View {
        overlay(alignment: alignment) {
            toolbar()
                .padding(ExpressiveToolbarMetrics.floatingScreenOffset)
        }
    }
}

// MARK: - The adjacent FAB

private struct FAB: View {
    let fab: ExpressiveToolbarFAB
    let palette: ExpressiveToolbarPalette

    var body: some View {
        Button(action: fab.action) {
            Image(systemName: fab.systemImage)
                .font(.system(size: ExpressiveToolbarMetrics.iconSize * 0.8, weight: .medium))
                .foregroundStyle(palette.fabContent)
                // The FAB is handed its size by the layout around it, which is the whole point of
                // taking a description rather than a view: `maxWidth`/`maxHeight` let it take that
                // size instead of asking for one.
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    palette.fabContainer,
                    in: RoundedRectangle(
                        cornerRadius: ExpressiveToolbarMetrics.fabCorner,
                        style: .continuous
                    )
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(fab.label))
        // The FAB carries its own elevation and is not affected by the toolbar's: Compose says so
        // outright in `ContainerExpandedElevationWithFab`'s documentation. Level 3 is
        // `FabPrimaryTokens.ContainerElevation`.
        .expressiveElevation(.level3)
    }
}

// MARK: - Layouts

/// Takes the width it is offered, up to the width its content wants, and lets the content overhang
/// for the caller to clip.
///
/// Compose gets this from measuring the toolbar `Row` against `maxWidth = targetWidth` while the
/// row scrolls horizontally inside it. SwiftUI has no equivalent: propose less than a fixed-size
/// view wants and it simply takes the space anyway, and `clipShape` then clips to the size it took
/// rather than to the size it was asked for. So the honouring has to be written out.
private struct Fitted: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let ideal = idealSize(subviews)
        guard let width = proposal.width else { return ideal }
        // Never wider than the content wants, so a toolbar in a roomy parent stays its own size
        // rather than stretching to fill it.
        return CGSize(width: min(width, ideal.width), height: ideal.height)
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        let ideal = idealSize(subviews)
        for subview in subviews {
            // Placed at its full width and left to overhang: the actions keep their size and their
            // spacing throughout, and the container's edge passes over them.
            subview.place(
                at: CGPoint(x: bounds.minX, y: bounds.midY - ideal.height / 2),
                proposal: ProposedViewSize(ideal)
            )
        }
    }

    private func idealSize(_ subviews: Subviews) -> CGSize {
        subviews.first?.sizeThatFits(.unspecified) ?? .zero
    }
}

/// Reveals its content from one edge by reporting a fraction of the width it wants.
///
/// Compose's `expandHorizontally` / `shrinkHorizontally`, which is what
/// `FloatingToolbarDefaults.horizontalEnterTransition(expandFrom:)` returns. A `Layout` rather than
/// a SwiftUI transition because the width is then `animatableData` — one interpolated number the
/// whole row is laid out from on every frame, instead of several views' frames each springing on
/// their own and crossing each other on the way.
private struct Reveal: Layout {
    enum Anchor {
        /// The content's leading edge stays put and it grows to the trailing side.
        case leading
        /// Its trailing edge stays put and it grows to the leading side.
        case trailing
    }

    var progress: CGFloat
    let anchor: Anchor

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let total = sizes.reduce(0) { $0 + $1.width }
        return CGSize(
            width: total * min(max(progress, 0), 1),
            height: sizes.map(\.height).max() ?? 0
        )
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let total = sizes.reduce(0) { $0 + $1.width }
        // Laid out at full width and left to overhang the bounds, which the caller clips: that is
        // what makes this a reveal rather than a squeeze. The anchored edge decides which way the
        // overhang goes.
        var x = anchor == .leading ? bounds.minX : bounds.maxX - total
        for (index, subview) in subviews.enumerated() {
            let size = sizes[index]
            subview.place(
                at: CGPoint(x: x, y: bounds.midY - size.height / 2),
                proposal: ProposedViewSize(size)
            )
            x += size.width
        }
    }
}

/// Places a floating toolbar and its FAB while the one collapses into the other.
///
/// See ``ExpressiveToolbarFABGeometry`` for the arithmetic, which is Compose's
/// `HorizontalFloatingToolbarWithFabLayout` measure block.
private struct WithFABLayout: Layout {
    var progress: CGFloat
    let position: ExpressiveToolbarFABPosition

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    private func maxToolbarWidth(_ subviews: Subviews) -> CGFloat {
        subviews.first?.sizeThatFits(.unspecified).width ?? 0
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(
            width: ExpressiveToolbarFABGeometry.width(maxToolbarWidth: maxToolbarWidth(subviews)),
            // The collapsed FAB is the tallest thing here, so the pair is as tall as that
            // throughout and the FAB has room to grow into without the layout jumping.
            height: ExpressiveToolbarMetrics.fabCollapsedSize
        )
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        guard subviews.count == 2 else { return }
        let clamped = min(max(progress, 0), 1)
        let maxWidth = maxToolbarWidth(subviews)
        let toolbarWidth = maxWidth * clamped
        let fabSize = ExpressiveToolbarFABGeometry.fabSize(progress: clamped)

        let toolbarX = ExpressiveToolbarFABGeometry.toolbarX(
            maxToolbarWidth: maxWidth,
            toolbarWidth: toolbarWidth,
            position: position
        )
        subviews[0].place(
            at: CGPoint(
                x: bounds.minX + toolbarX,
                y: bounds.midY - ExpressiveToolbarMetrics.floatingHeight / 2
            ),
            proposal: ProposedViewSize(
                width: toolbarWidth,
                height: ExpressiveToolbarMetrics.floatingHeight
            )
        )

        let fabX = ExpressiveToolbarFABGeometry.fabX(
            maxToolbarWidth: maxWidth,
            fabSize: fabSize,
            position: position
        )
        subviews[1].place(
            at: CGPoint(x: bounds.minX + fabX, y: bounds.midY - fabSize / 2),
            proposal: ProposedViewSize(width: fabSize, height: fabSize)
        )
    }
}
