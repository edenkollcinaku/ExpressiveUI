import CoreGraphics

/// How a docked toolbar spreads its items across the bar.
public enum ExpressiveToolbarArrangement: Sendable, Hashable {
    /// `BottomAppBarDefaults.FlexibleHorizontalArrangement` — `Arrangement.SpaceBetween`, and the
    /// default. The first item sits against the leading padding, the last against the trailing one,
    /// and what is left over is split evenly between them. A bar of four icons then reads as the
    /// width of the screen rather than as a clump in the middle.
    case spaceBetween
    /// `BottomAppBarDefaults.FlexibleFixedHorizontalArrangement` — `Arrangement.spacedBy(32,
    /// CenterHorizontally)`. The items keep a fixed 32pt gap and the group is centred, which is what
    /// two or three items want: spread, they would sit so far apart that they stop reading as one
    /// set of actions.
    case fixed
}

/// Where a toolbar's parts go.
///
/// Split out from the views because it is the part worth testing, and because the same arithmetic
/// serves both versions: the docked bar's two arrangements and the floating bar's FAB are all
/// positions along one axis.
///
/// Every measurement here is named by the token it comes from. The docked bar's come from
/// `DockedToolbarTokens`, which is what `FlexibleBottomAppBar` reads through `BottomAppBarDefaults`
/// — not from `BottomAppBarTokens`, which is the 80pt bar the flexible one replaces.
enum ExpressiveToolbarMetrics {
    // MARK: Docked

    /// `DockedToolbarTokens.ContainerHeight`. Sixteen points shorter than the bottom app bar it
    /// supersedes, which is where the "flexible" in Compose's name comes from.
    static let dockedHeight: CGFloat = 64
    /// `DockedToolbarTokens.ContainerLeadingSpace` / `ContainerTrailingSpace`, both
    /// `MeasurementTokens.Space200`.
    static let dockedHorizontalPadding: CGFloat = 16
    /// `DockedToolbarTokens.ContainerMaxSpacing` — the gap ``ExpressiveToolbarArrangement/fixed``
    /// holds its items at.
    static let dockedFixedSpacing: CGFloat = 32
    /// `DockedToolbarTokens.ContainerMinSpacing`. The floor a crowded bar closes to rather than
    /// letting its items touch.
    static let dockedMinSpacing: CGFloat = 4

    // MARK: Floating

    /// `FloatingToolbarTokens.HorizontalContainerHeight`, and `FloatingToolbarDefaults.ContainerSize`.
    static let floatingHeight: CGFloat = 64
    /// `FloatingToolbarDefaults.ContentPadding`, which is
    /// `FloatingToolbarTokens.ContainerLeadingSpace` (`Space100`) on all four edges. Eight points
    /// around a 48pt button is what makes the container 64.
    static let floatingContentPadding: CGFloat = 8
    /// `FloatingToolbarTokens.HorizontalContainerExternalSpace` (`Space200`), which
    /// `FloatingToolbarDefaults.ScreenOffset` is. How far a horizontal toolbar floats off the edge
    /// it is aligned to. The vertical toolbar's own token is 24, not this.
    static let floatingScreenOffset: CGFloat = 16

    // MARK: The adjacent FAB

    /// `FloatingToolbarDefaults.FabSizeRange.endInclusive` — `FabMediumTokens.ContainerWidth`. The
    /// FAB is at its *largest* while the toolbar is collapsed, because then it is the only thing
    /// there and has to be the screen's one obvious action.
    static let fabCollapsedSize: CGFloat = 80
    /// `FabSizeRange.start` — `FabBaselineTokens.ContainerWidth`. Expanded, the FAB gives way to the
    /// toolbar beside it.
    static let fabExpandedSize: CGFloat = 56
    /// `FloatingToolbarFabTokens.BetweenSpace` (`Space100`).
    static let toolbarToFabGap: CGFloat = 8

    // MARK: Buttons

    /// The minimum touch target `FloatingToolbarDefaults.ContentPadding` is documented against:
    /// "default size (24dp) icons in IconButton that meet the minimum touch target (48.dp)".
    static let buttonSize: CGFloat = 48
    /// `FabBaselineTokens.IconSize`, which is also the icon size both toolbars are padded for, and
    /// the glyph in the adjacent FAB at either of its sizes — Compose gives that FAB's content the
    /// full container and lets the icon stay put, so a grown FAB is a bigger target rather than a
    /// bigger picture.
    static let iconSize: CGFloat = 24
    /// `FabPrimaryTokens.ContainerShape`, which is corner large. The FAB keeps it at both sizes:
    /// `FloatingToolbarDefaults`' FABs take `FloatingActionButtonDefaults.shape` and never morph.
    static let fabCorner: CGFloat = 16
}

/// A docked toolbar's item positions.
enum ExpressiveToolbarRowGeometry {
    /// Where each item's leading edge goes, measured from the bar's own leading edge.
    ///
    /// - Parameters:
    ///   - widths: Each item's measured width, in order.
    ///   - width: The bar's full width, padding included.
    ///   - arrangement: Which of Compose's two arrangements to lay the items out under.
    ///   - padding: The leading and trailing space, which is the same token on both sides.
    static func offsets(
        for widths: [CGFloat],
        in width: CGFloat,
        arrangement: ExpressiveToolbarArrangement,
        padding: CGFloat = ExpressiveToolbarMetrics.dockedHorizontalPadding
    ) -> [CGFloat] {
        guard !widths.isEmpty else { return [] }

        let inner = width - padding * 2
        let total = widths.reduce(0, +)

        switch arrangement {
        case .spaceBetween:
            // One item has nothing to be spread against, and `Arrangement.SpaceBetween` leaves it at
            // the start rather than centring it.
            guard widths.count > 1 else { return [padding] }
            // Clamped at zero: with more items than the bar can hold, the gap would go negative and
            // the items would be drawn through each other. Compose clips instead; neither is a
            // layout you want to ship, but overlapping icons are the one that looks like a bug.
            let gap = max((inner - total) / CGFloat(widths.count - 1), 0)
            return positions(widths, from: padding, gap: gap)

        case .fixed:
            let span = total + ExpressiveToolbarMetrics.dockedFixedSpacing * CGFloat(widths.count - 1)
            // Centred inside the padded width, and never started before the leading padding: a
            // group too wide to centre overflows its trailing edge rather than both of them.
            let start = max(padding + (inner - span) / 2, padding)
            return positions(widths, from: start, gap: ExpressiveToolbarMetrics.dockedFixedSpacing)
        }
    }

    private static func positions(_ widths: [CGFloat], from start: CGFloat, gap: CGFloat) -> [CGFloat] {
        var x = start
        var result: [CGFloat] = []
        result.reserveCapacity(widths.count)
        for width in widths {
            result.append(x)
            x += width + gap
        }
        return result
    }
}

/// Which side of a floating toolbar its FAB sits on.
public enum ExpressiveToolbarFABPosition: Sendable, Hashable {
    /// `FloatingToolbarHorizontalFabPosition.Start`.
    case leading
    /// `FloatingToolbarHorizontalFabPosition.End`, and the default.
    case trailing
}

/// Where the toolbar and its FAB go while the one is collapsing into the other.
///
/// Compose reports a *constant* width for this layout — the toolbar at full stretch, the gap, and a
/// collapsed FAB — and places both children inside it. That is what keeps the FAB still: it is
/// anchored to the far edge of a box that never changes size, so collapsing the toolbar cannot drag
/// the one control the user is reaching for across the screen.
enum ExpressiveToolbarFABGeometry {
    /// The FAB's side at `progress`, where 0 is collapsed and 1 expanded.
    ///
    /// Note the inversion: the FAB is medium (80) at 0 and baseline (56) at 1. Compose spells it
    /// `FabSizeRange.lerp(1f - expandedProgress)`.
    static func fabSize(progress: CGFloat) -> CGFloat {
        let clamped = min(max(progress, 0), 1)
        return ExpressiveToolbarMetrics.fabCollapsedSize
            + (ExpressiveToolbarMetrics.fabExpandedSize - ExpressiveToolbarMetrics.fabCollapsedSize) * clamped
    }

    /// The footprint the pair always occupies, whatever the progress.
    static func width(maxToolbarWidth: CGFloat) -> CGFloat {
        maxToolbarWidth
            + ExpressiveToolbarMetrics.toolbarToFabGap
            + ExpressiveToolbarMetrics.fabExpandedSize
    }

    /// The FAB's leading edge. Anchored to its own end of the footprint, so a FAB grown to 80
    /// reaches back *into* the toolbar's space rather than out of the layout.
    static func fabX(
        maxToolbarWidth: CGFloat,
        fabSize: CGFloat,
        position: ExpressiveToolbarFABPosition
    ) -> CGFloat {
        switch position {
        case .trailing: return width(maxToolbarWidth: maxToolbarWidth) - fabSize
        case .leading: return 0
        }
    }

    /// The toolbar's leading edge. Its edge *away* from the FAB is the one that is pinned, so the
    /// toolbar collapses towards the FAB and the two never pull apart.
    static func toolbarX(
        maxToolbarWidth: CGFloat,
        toolbarWidth: CGFloat,
        position: ExpressiveToolbarFABPosition
    ) -> CGFloat {
        switch position {
        case .trailing: return maxToolbarWidth - toolbarWidth
        case .leading: return width(maxToolbarWidth: maxToolbarWidth) - maxToolbarWidth
        }
    }
}
