// The layouts are ported from `FullScreenSearchBarLayout` and `DockedSearchBarLayoutImpl` in Compose
// Material3's `SearchBar.kt`. Copyright 2024 The Android Open Source Project, Apache License 2.0.

import SwiftUI

/// `SearchBarTokens`, `SearchViewTokens`, and the sizes `SearchBar.kt` keeps as private constants.
enum ExpressiveSearchMetrics {
    /// `SearchBarTokens.ContainerHeight`.
    static let height: CGFloat = 56
    /// `SearchBarMinWidth`, which is how wide a bar is that is left to itself.
    static let minWidth: CGFloat = 360
    /// `SearchBarMaxWidth`.
    static let maxWidth: CGFloat = 720
    /// `SearchBarIconOffsetX`: 16 from the end of the bar to an icon, where a text field has 12.
    static let iconOffset: CGFloat = 4
    /// `SearchBarVerticalPadding`, over and under the input field of a full-screen view.
    static let verticalPadding: CGFloat = 8
    /// `FullScreenExpandedHorizontalPadding`, beside the field of a contained one.
    static let containedPadding: CGFloat = 8

    /// `DockedExpandedTableMinHeight`.
    static let dockedMinHeight: CGFloat = 240
    /// `DockedExpandedTableMaxHeightScreenRatio`.
    static let dockedMaxHeightRatio: CGFloat = 2 / 3
    /// `DockedExpandedWithGapTableMaxHeightScreenRatio`.
    static let dockedWithGapMaxHeightRatio: CGFloat = 1 / 2
    /// `SearchBarDefaults.dockedDropdownGapSize`.
    static let dropdownGap: CGFloat = 2
    /// `SearchBarDefaults.dockedDropdownShape`.
    static let dropdownCorner: CGFloat = 12
    /// `ScrimTokens.ContainerOpacity`.
    static let scrimOpacity: Double = 0.32

    /// `SearchBarAsTopBarPadding`, beside the bar in an app bar.
    static let appBarBarPadding: CGFloat = 8
    /// `AppBarWithSearchHorizontalPadding` and `AppBarWithSearchVerticalPadding`.
    static let appBarPadding: CGFloat = 4

    /// Up to here a spring counts as arrived, and the search view as gone. `SearchBarState.currentValue`.
    static let arrivalTolerance: CGFloat = 0.02
    /// How far the view opens before there is anything in its dropdown. `hasSufficientProgress`.
    static let dropdownThreshold: CGFloat = 0.1
}

/// Where the parts of a full-screen search view are while it grows out of its bar.
///
/// Everything is in the window's coordinates, which run left to right whatever the text does.
struct ExpressiveFullScreenSearchGeometry: Equatable {
    /// The bar it grows out of.
    var collapsed: CGRect
    var window: CGSize
    /// What the window's edges take up. Left and right, not leading and trailing.
    var insets = EdgeInsets()
    /// Whether the input field keeps the shape of the bar, on a view that fades in behind it.
    var isContained = false
    /// Where the spring is. It swings past 1, and only the input field follows it there.
    var progress: CGFloat

    private var fraction: CGFloat { min(max(progress, 0), 1) }

    private var start: CGRect {
        // `collapsedBounds` before there is a bar to ask.
        CGRect(
            x: collapsed.minX, y: collapsed.minY,
            width: collapsed.width > 0 ? collapsed.width : ExpressiveSearchMetrics.minWidth,
            height: collapsed.height > 0 ? collapsed.height : ExpressiveSearchMetrics.height
        )
    }

    var surface: CGRect {
        guard !isContained else { return CGRect(origin: .zero, size: window) }
        let start = start
        return CGRect(
            x: expressiveInterpolate(start.minX, 0, fraction),
            y: expressiveInterpolate(start.minY, 0, fraction),
            width: expressiveInterpolate(start.width, window.width, fraction),
            height: expressiveInterpolate(start.height, window.height, fraction)
        )
    }

    var field: CGRect {
        let start = start
        let surface = surface
        let padding = isContained ? ExpressiveSearchMetrics.containedPadding : 0
        let left = expressiveInterpolate(0, insets.leading, fraction)
        let right = expressiveInterpolate(0, insets.trailing, fraction)
        let width = max(expressiveInterpolate(start.width, surface.width - 2 * padding, progress), 0)
        let centre = expressiveInterpolate(start.midX, surface.midX, progress)
        // `AppBarWithSearchVerticalPadding` is what the app bar behind a contained view has, so the
        // field does not move down.
        let top = insets.top
            + (isContained ? ExpressiveSearchMetrics.appBarPadding : ExpressiveSearchMetrics.verticalPadding)
        return CGRect(
            x: centre - width / 2 + left,
            y: expressiveInterpolate(start.minY, 0, fraction) + expressiveInterpolate(0, top, fraction),
            width: max(width - left - right, 0),
            height: start.height
        )
    }

    /// The results. They reach the bottom of the view, and scroll clear of the window's inset there.
    var content: CGRect {
        let surface = surface
        let padding = isContained
            ? ExpressiveSearchMetrics.verticalPadding
            : expressiveInterpolate(0, ExpressiveSearchMetrics.verticalPadding, fraction)
        let top = field.maxY + padding
        return CGRect(
            x: surface.minX + insets.leading,
            y: top,
            width: max(surface.width - insets.leading - insets.trailing, 0),
            height: max(surface.maxY - top, 0)
        )
    }

    /// The corners of the bar, straightening out. `SearchBarCornerRadius * (1 - progress)`: a length
    /// and not a share, or the view would be a pill until it is nearly there.
    func shape(from collapsedShape: ExpressiveCornerShape) -> ExpressiveCornerShape {
        guard !isContained else { return ExpressiveCornerShape(.none) }
        let radii = collapsedShape.radii(in: start.size)
        func corner(_ radius: CGFloat) -> ExpressiveCorner { .points(radius * (1 - fraction)) }
        return ExpressiveCornerShape(
            topLeading: corner(radii.topLeading), topTrailing: corner(radii.topTrailing),
            bottomLeading: corner(radii.bottomLeading), bottomTrailing: corner(radii.bottomTrailing)
        )
    }
}

/// How tall a docked search view is while it opens under its input field.
struct ExpressiveDockedSearchGeometry: Equatable {
    var collapsed: CGRect
    var windowHeight: CGFloat
    /// As far down as it may reach: the top of the keyboard, if there is one up.
    var bottom: CGFloat = .infinity
    /// How tall the results are when nothing holds them back, the divider over them included.
    var contentHeight: CGFloat
    /// Nil for the view that is one surface with its field.
    var gap: CGFloat?
    /// Whether results that are short of 240 are given that much anyway. Not those of a caller who
    /// said how tall they are.
    var hasMinHeight = true
    /// Where the spring is, past 1 included.
    var progress: CGFloat

    private var maxHeight: CGFloat {
        let ratio = gap == nil
            ? ExpressiveSearchMetrics.dockedMaxHeightRatio : ExpressiveSearchMetrics.dockedWithGapMaxHeightRatio
        return max(min(windowHeight * ratio, bottom - collapsed.minY), collapsed.height)
    }

    /// The field and the results together. `constraintMaxHeight` and `minHeight`.
    var height: CGFloat {
        let most = expressiveInterpolate(collapsed.height, maxHeight, max(progress, 0))
        let least = hasMinHeight ? min(ExpressiveSearchMetrics.dockedMinHeight, most) : 0
        return min(max(collapsed.height + max(contentHeight, 0), least), most)
    }

    /// The dropdown of a view with a gap, which is no taller than what is in it.
    var dropdownHeight: CGFloat {
        let most = expressiveInterpolate(collapsed.height, maxHeight, max(progress, 0))
        return max(min(max(contentHeight, 0), most - collapsed.height - (gap ?? 0)), 0)
    }
}

/// The width of a collapsed bar: `sizeIn(minWidth = 360, maxWidth = 720)`.
///
/// Compose's bar is as wide as its text needs, from 360 up. Like the library's text fields this one
/// takes the width it is offered instead, up to 720, unless it is told to hug: `fixedSize()`, or an
/// app bar around it.
struct ExpressiveSearchBarWidth: Layout {
    var hugs: Bool

    static func width(offered: CGFloat?, ideal: CGFloat, hugs: Bool) -> CGFloat {
        let own = min(max(ideal, ExpressiveSearchMetrics.minWidth), ExpressiveSearchMetrics.maxWidth)
        guard let offered else { return own }
        return max(min(offered, hugs ? own : ExpressiveSearchMetrics.maxWidth), 0)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let bar = subviews.first else { return .zero }
        let needsIdeal = hugs || proposal.width == nil
        let width = Self.width(
            offered: proposal.width, ideal: needsIdeal ? bar.sizeThatFits(.unspecified).width : 0, hugs: hugs
        )
        return CGSize(width: width, height: bar.sizeThatFits(ProposedViewSize(width: width, height: nil)).height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

extension ExpressiveSpring {
    /// How long until something at rest is within `tolerance` of the way there. The first time: this
    /// spring may swing past and come back.
    func arrivalTime(tolerance: Double) -> TimeInterval {
        guard stiffness > 0, stiffness.isFinite, dampingRatio.isFinite else { return 0 }
        let step = 1 / 480.0
        var time = 0.0
        while time < 5, displacement(from: 1, velocity: 0, at: time).value > tolerance { time += step }
        return time
    }
}
