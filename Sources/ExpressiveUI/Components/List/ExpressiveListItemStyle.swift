import SwiftUI

// MARK: - Colours

/// The colours of an ``ExpressiveListItem``, part by part and state by state. Compose's
/// `ListItemColors`. Whatever is left nil comes from the theme.
///
/// ```swift
/// ExpressiveSegmentedList { … }
///     .expressiveListItemColors(.init(container: colors.surfaceContainer))
/// ```
public struct ExpressiveListItemColors: Equatable {
    /// One state's colours.
    public struct Palette: Equatable {
        public var container: Color?
        public var headline: Color?
        public var overline: Color?
        public var supporting: Color?
        public var leading: Color?
        public var trailing: Color?

        public init(
            container: Color? = nil,
            headline: Color? = nil,
            overline: Color? = nil,
            supporting: Color? = nil,
            leading: Color? = nil,
            trailing: Color? = nil
        ) {
            self.container = container
            self.headline = headline
            self.overline = overline
            self.supporting = supporting
            self.leading = leading
            self.trailing = trailing
        }
    }

    /// An item in none of the states below.
    public var resting: Palette
    public var selected: Palette
    public var disabled: Palette
    public var dragged: Palette

    /// The unlabelled palette's fields are the resting colours. Changing them leaves the other
    /// states alone, as it does in Compose: a disabled item in a list whose container was changed
    /// still sits on `surface` until `disabled` says otherwise.
    public init(
        container: Color? = nil,
        headline: Color? = nil,
        overline: Color? = nil,
        supporting: Color? = nil,
        leading: Color? = nil,
        trailing: Color? = nil,
        selected: Palette = Palette(),
        disabled: Palette = Palette(),
        dragged: Palette = Palette()
    ) {
        resting = Palette(
            container: container, headline: headline, overline: overline,
            supporting: supporting, leading: leading, trailing: trailing
        )
        self.selected = selected
        self.disabled = disabled
        self.dragged = dragged
    }
}

/// What an item looks like as far as its colours go. Hover, focus and press are the state layer's.
struct ExpressiveListItemColorState: Equatable {
    var isEnabled = true
    var isSelected = false
    var isDragged = false
}

extension ExpressiveListItemColors {
    /// Every part's colour in `state`. Disabled wins over dragged and dragged over selected, so a
    /// selected item that is disabled no longer shows that it is selected.
    func resolved(_ state: ExpressiveListItemColorState, in theme: ExpressiveColors) -> ResolvedPalette {
        guard state.isEnabled else {
            let content = theme.onSurface.opacity(ExpressiveStateOpacity.disabledContent)
            return ResolvedPalette(disabled, container: theme.surface, headline: content, others: content)
        }
        if state.isDragged {
            // `ReorderListTokens`.
            return ResolvedPalette(
                dragged, container: theme.tertiaryContainer,
                headline: theme.onTertiaryContainer, others: theme.onTertiaryContainer
            )
        }
        if state.isSelected {
            return ResolvedPalette(
                selected, container: theme.secondaryContainer,
                headline: theme.onSecondaryContainer, others: theme.onSecondaryContainer
            )
        }
        return ResolvedPalette(
            resting, container: theme.surface, headline: theme.onSurface, others: theme.onSurfaceVariant
        )
    }

    struct ResolvedPalette: Equatable {
        let container, headline, overline, supporting, leading, trailing: Color

        init(_ palette: Palette, container: Color, headline: Color, others: Color) {
            self.container = palette.container ?? container
            self.headline = palette.headline ?? headline
            overline = palette.overline ?? others
            supporting = palette.supporting ?? others
            leading = palette.leading ?? others
            trailing = palette.trailing ?? others
        }
    }
}

// MARK: - Shapes

/// The shapes an ``ExpressiveListItem`` morphs between. Compose's `ListItemShapes`. Whatever is left
/// nil comes from the theme's corner scale.
///
/// Rows of a segmented list say where they are, and get the corners of that place. In an
/// ``ExpressiveSegmentedList`` nobody has to; in a `List` or a `LazyVStack` it is up to the row:
///
/// ```swift
/// ExpressiveListItem("Wi-Fi", isOn: $wifi)
///     .expressiveListItemShapes(.segmented(index: index, count: count))
/// ```
public struct ExpressiveListItemShapes: Equatable {
    /// `ItemContainerExpressiveShape`, extra small.
    public var resting: ExpressiveCornerShape?
    /// `ItemSelectedContainerExpressiveShape`, large.
    public var selected: ExpressiveCornerShape?
    /// `ItemPressedContainerExpressiveShape`, large.
    public var pressed: ExpressiveCornerShape?
    /// `ItemFocusedContainerExpressiveShape`, large.
    public var focused: ExpressiveCornerShape?
    /// `ItemHoveredContainerExpressiveShape`, medium.
    public var hovered: ExpressiveCornerShape?
    /// `ReorderListTokens.ItemShape`, large.
    public var dragged: ExpressiveCornerShape?

    var segment: ExpressiveListSegment?

    public init(
        resting: ExpressiveCornerShape? = nil,
        selected: ExpressiveCornerShape? = nil,
        pressed: ExpressiveCornerShape? = nil,
        focused: ExpressiveCornerShape? = nil,
        hovered: ExpressiveCornerShape? = nil,
        dragged: ExpressiveCornerShape? = nil
    ) {
        self.resting = resting
        self.selected = selected
        self.pressed = pressed
        self.focused = focused
        self.hovered = hovered
        self.dragged = dragged
    }

    /// The shapes of row `index` out of `count` in a segmented list: the list's own large corners at
    /// its two ends, and `shapes` everywhere else. Compose's `ListItemDefaults.segmentedShapes`.
    public static func segmented(
        index: Int, count: Int, shapes: ExpressiveListItemShapes = ExpressiveListItemShapes()
    ) -> ExpressiveListItemShapes {
        var shapes = shapes
        shapes.segment = ExpressiveListSegment(index: index, count: count)
        return shapes
    }
}

/// Which ends of a segmented list a row is at.
struct ExpressiveListSegment: Equatable {
    var isFirst: Bool
    var isLast: Bool

    init(isFirst: Bool, isLast: Bool) {
        self.isFirst = isFirst
        self.isLast = isLast
    }

    init(index: Int, count: Int) {
        self.init(isFirst: index == 0 || count == 1, isLast: index == count - 1 || count == 1)
    }
}

/// Every state that changes an item's shape.
struct ExpressiveListItemShapeState: Equatable {
    var isPressed = false
    var isDragged = false
    var isSelected = false
    var isFocused = false
    var isHovered = false
}

extension ExpressiveListItemShapes {
    /// The shape for `state`, in the order `shapeForInteraction` asks.
    func resolved(
        _ state: ExpressiveListItemShapeState,
        corners: ExpressiveCornerScale,
        segment inherited: ExpressiveListSegment?
    ) -> ExpressiveCornerShape {
        let large = ExpressiveCornerShape(corners.large)
        if state.isPressed { return pressed ?? large }
        if state.isDragged { return dragged ?? large }
        if state.isSelected { return selected ?? large }
        if state.isFocused { return focused ?? large }
        if state.isHovered { return hovered ?? ExpressiveCornerShape(corners.medium) }

        var shape = resting ?? ExpressiveCornerShape(corners.extraSmall)
        let segment = segment ?? inherited
        if segment?.isFirst == true {
            shape.topLeading = corners.large
            shape.topTrailing = corners.large
        }
        if segment?.isLast == true {
            shape.bottomLeading = corners.large
            shape.bottomTrailing = corners.large
        }
        return shape
    }
}

// MARK: - Layout

/// How an ``ExpressiveListItem`` spaces and lines up what is in it.
///
/// ``expressive`` is what Compose's `ListItem` does today. ``baseline`` is what it did before, and
/// what its deprecated `headlineContent` overload still does: 16pt between the slots rather than 12,
/// square corners, and three-line items aligned to the top whatever their height.
public struct ExpressiveListItemLayout: Equatable {
    /// `ListItemDefaults.ContentPadding`: 16 at the sides, 10 above and below. ``baseline`` ignores
    /// what is above and below here, because it takes 8 there, or 12 on three lines.
    public var contentPadding: EdgeInsets
    /// `.top`, `.center` or `.bottom` for everything in the item. Nil is
    /// `ListItemDefaults.verticalAlignment()`: centred in a short item, at the top of a tall one.
    public var verticalAlignment: VerticalAlignment?

    var isBaseline = false

    public init(
        contentPadding: EdgeInsets = EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16),
        verticalAlignment: VerticalAlignment? = nil
    ) {
        self.contentPadding = contentPadding
        self.verticalAlignment = verticalAlignment
    }

    /// How much room a control in one of the slots at the ends has to take up, when anywhere else it
    /// would be `minimum`. The padding on either side of the slot counts towards it, so a switch does
    /// not make a row of one line higher. `LeadingDecorator` and `TrailingDecorator`.
    func minimumInteractiveSize(_ minimum: CGFloat, beside padding: CGFloat) -> CGFloat {
        isBaseline ? minimum : max(minimum - padding - 12, 0)
    }

    /// The space between two rows of a segmented list. `ListItemDefaults.SegmentedGap`.
    public static let segmentedGap: CGFloat = 2

    public static let expressive = ExpressiveListItemLayout()
    public static let baseline: ExpressiveListItemLayout = {
        var layout = ExpressiveListItemLayout()
        layout.isBaseline = true
        return layout
    }()
}

// MARK: - The environment

private struct ColorsKey: EnvironmentKey { static let defaultValue = ExpressiveListItemColors() }
private struct ShapesKey: EnvironmentKey { static let defaultValue = ExpressiveListItemShapes() }
private struct LayoutKey: EnvironmentKey { static let defaultValue = ExpressiveListItemLayout.expressive }
private struct ElevationKey: EnvironmentKey {
    static let defaultValue: (resting: ExpressiveElevation, dragged: ExpressiveElevation) = (.level0, .level4)
}
private struct LongPressKey: EnvironmentKey { static let defaultValue: ExpressiveListItemLongPress? = nil }

struct ExpressiveListItemLongPress {
    let label: LocalizedStringKey
    let action: () -> Void
}

extension EnvironmentValues {
    var expressiveListItemColors: ExpressiveListItemColors {
        get { self[ColorsKey.self] }
        set { self[ColorsKey.self] = newValue }
    }

    var expressiveListItemShapes: ExpressiveListItemShapes {
        get { self[ShapesKey.self] }
        set { self[ShapesKey.self] = newValue }
    }

    var expressiveListItemLayout: ExpressiveListItemLayout {
        get { self[LayoutKey.self] }
        set { self[LayoutKey.self] = newValue }
    }

    var expressiveListItemElevation: (resting: ExpressiveElevation, dragged: ExpressiveElevation) {
        get { self[ElevationKey.self] }
        set { self[ElevationKey.self] = newValue }
    }

    var expressiveListItemLongPress: ExpressiveListItemLongPress? {
        get { self[LongPressKey.self] }
        set { self[LongPressKey.self] = newValue }
    }
}

public extension View {
    /// Colours every ``ExpressiveListItem`` beneath this view, or this one.
    func expressiveListItemColors(_ colors: ExpressiveListItemColors) -> some View {
        environment(\.expressiveListItemColors, colors)
    }

    /// Shapes every ``ExpressiveListItem`` beneath this view, or this one.
    func expressiveListItemShapes(_ shapes: ExpressiveListItemShapes) -> some View {
        environment(\.expressiveListItemShapes, shapes)
    }

    /// Spaces and lines up the contents of every ``ExpressiveListItem`` beneath this view, or of this
    /// one.
    func expressiveListItemLayout(_ layout: ExpressiveListItemLayout) -> some View {
        environment(\.expressiveListItemLayout, layout)
    }

    /// Raises every ``ExpressiveListItem`` beneath this view, or this one. Compose's
    /// `ListItemElevation`: nothing at rest, and level 4 while the item is dragged.
    func expressiveListItemElevation(
        _ resting: ExpressiveElevation = .level0, dragged: ExpressiveElevation = .level4
    ) -> some View {
        environment(\.expressiveListItemElevation, (resting, dragged))
    }

    /// What holding down an ``ExpressiveListItem`` does. Compose's `onLongClick`. The tap is not
    /// reported as well.
    ///
    /// Only an item that can be pressed can be held. It is a modifier and not one more closure of the
    /// item's, because a closure with nothing in front of it could then be either.
    ///
    /// - Parameter label: What it does, for VoiceOver, which offers it among the item's actions.
    func expressiveListItemLongPress(
        _ label: LocalizedStringKey = "Long press", perform action: @escaping () -> Void
    ) -> some View {
        environment(\.expressiveListItemLongPress, ExpressiveListItemLongPress(label: label, action: action))
    }
}
