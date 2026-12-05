import SwiftUI

/// One destination in an ``ExpressiveNavigationBar``.
///
/// The icon is an SF Symbol name so a call site needs no asset catalogue, and the label is a
/// `LocalizedStringKey`, which means a literal here is looked up in the app's `Localizable.strings`
/// for free.
///
/// Material draws the selected destination's icon filled and the rest outlined. SF Symbols has the
/// same pair under a `.fill` suffix, but not for every symbol, so the filled one is passed rather
/// than guessed: `selectedSystemImage` is used while this destination is the current one, and when
/// it is left out the same glyph serves both states.
public struct ExpressiveNavigationBarItem<Value: Hashable>: Identifiable {
    public var id: Value { value }
    /// What `selection` is set to when this destination is chosen.
    public var value: Value
    /// The icon shown while this destination is not the current one — Material's outlined variant.
    public var systemImage: String
    /// The icon shown while it is. Leave it out to keep `systemImage` in both states.
    public var selectedSystemImage: String?
    /// Nil gives the no-label layout, where the indicator is a circle around the icon rather than a
    /// pill under it. Material allows it, and asks that you then label the icon for a screen reader
    /// with `accessibilityLabel`.
    public var label: LocalizedStringKey?
    /// Spoken in place of `label`. Required in practice only for an item with no label at all.
    public var accessibilityLabel: LocalizedStringKey?
    public var isEnabled: Bool

    public init(
        value: Value,
        systemImage: String,
        selectedSystemImage: String? = nil,
        label: LocalizedStringKey? = nil,
        accessibilityLabel: LocalizedStringKey? = nil,
        isEnabled: Bool = true
    ) {
        self.value = value
        self.systemImage = systemImage
        self.selectedSystemImage = selectedSystemImage
        self.label = label
        self.accessibilityLabel = accessibilityLabel
        self.isEnabled = isEnabled
    }
}

/// Material 3's navigation bar: the row of top-level destinations across the bottom of a screen,
/// with a pill that settles behind the current one.
///
/// ```swift
/// ExpressiveNavigationBar(selection: $tab, items: [
///     .init(value: .songs, systemImage: "house", selectedSystemImage: "house.fill", label: "Songs"),
///     .init(value: .artists, systemImage: "heart", selectedSystemImage: "heart.fill", label: "Artists"),
///     .init(value: .playlists, systemImage: "star", selectedSystemImage: "star.fill", label: "Playlists")
/// ])
/// ```
///
/// Material asks for three to five destinations. Two is a segmented control, and past five the bar
/// wants to become a drawer.
///
/// Place it as the bottom inset of the screen it belongs to, which leaves the content above it
/// scrolling under nothing:
///
/// ```swift
/// content
///     .safeAreaInset(edge: .bottom, spacing: 0) {
///         ExpressiveNavigationBar(selection: $tab, items: items)
///     }
/// ```
///
/// The bar is 80pt of destinations, and its container paints on past that into the bottom safe area
/// so the home indicator sits on the bar rather than on the page behind it. That is what Compose's
/// `windowInsets` parameter does there; here it is the bar's own doing and needs nothing at the call
/// site.
///
/// This is not a `TabView`. It draws the bar and reports the choice; which view that choice shows is
/// the call site's business, so it composes with `NavigationStack`, a `switch` on an enum, or
/// whatever routing the app already has.
public struct ExpressiveNavigationBar<Value: Hashable>: View {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.isEnabled) private var isEnabled

    /// `NavigationBarTokens.ContainerHeight`, and `IconSize`.
    private let containerHeight: CGFloat = 80
    private let iconSize: CGFloat = 24

    /// `NavigationBarTokens.ActiveIndicatorWidth` / `ActiveIndicatorHeight`.
    private let indicatorWidth: CGFloat = 64
    private let indicatorHeight: CGFloat = 32

    /// `NavigationBarIndicatorToLabelPadding`.
    private let indicatorToLabel: CGFloat = 4

    private let items: [ExpressiveNavigationBarItem<Value>]
    private let selection: Binding<Value>
    private let alwaysShowLabel: Bool

    /// - Parameters:
    ///   - selection: The destination currently shown.
    ///   - items: Three to five destinations.
    ///   - alwaysShowLabel: `false` keeps the label for the current destination only, which is
    ///     Compose's `alwaysShowLabel = false`. The icon then slides down to the middle of the bar
    ///     as its label leaves.
    public init(
        selection: Binding<Value>,
        items: [ExpressiveNavigationBarItem<Value>],
        alwaysShowLabel: Bool = true
    ) {
        self.selection = selection
        self.items = items
        self.alwaysShowLabel = alwaysShowLabel
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                destination(item)
            }
        }
        .frame(height: containerHeight)
        .frame(maxWidth: .infinity)
        // The fill is the only part that reaches into the safe area: the destinations stay in the
        // 80pt the bar measures, and the home indicator ends up on the container rather than on
        // whatever the page was painting underneath.
        .background {
            // `NavigationBarDefaults.Elevation` is `ElevationTokens.Level2`, and Android spends it
            // on a tonal overlay before it spends it on a shadow. `surfaceContainer` is that
            // overlay already baked into a token, so the bar is elevated by colour and casts
            // nothing: a shadow along the bottom edge of the screen has nothing to fall on.
            Rectangle()
                .fill(colors.surfaceContainer)
                .ignoresSafeArea(edges: .bottom)
        }
    }

    private func destination(_ item: ExpressiveNavigationBarItem<Value>) -> some View {
        let selected = selection.wrappedValue == item.value
        let enabled = isEnabled && item.isEnabled
        let showsLabel = item.label != nil && (alwaysShowLabel || selected)

        return Button {
            selection.wrappedValue = item.value
        } label: {
            VStack(spacing: showsLabel ? indicatorToLabel : 0) {
                icon(for: item, selected: selected, hasLabel: item.label != nil)
                if let label = item.label, showsLabel {
                    Text(label)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                        // `labelMedium` is tracked a little wider than SwiftUI's default at 12pt.
                        .tracking(0.5)
                        .foregroundStyle(labelColor(selected: selected, enabled: enabled))
                        .transition(.opacity)
                }
            }
            // Destinations share the bar equally, whatever their labels measure.
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .contentShape(Rectangle())
        // Spelled only when there is something to say: an item with neither a label nor a spoken
        // one keeps the label VoiceOver derives from the symbol itself, which beats an empty string.
        .modifier(SpokenLabel(label: item.accessibilityLabel ?? item.label))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .animation(ExpressiveMotion.fastSpatial, value: selected)
    }

    private func icon(
        for item: ExpressiveNavigationBarItem<Value>,
        selected: Bool,
        hasLabel: Bool
    ) -> some View {
        // Without a label the indicator is as tall as it is wide, so the pill closes into a circle
        // around the icon: `IndicatorVerticalPaddingNoLabel` is derived from the indicator's *width*
        // rather than its height, which is how Compose spells the same thing.
        let height = hasLabel ? indicatorHeight : indicatorWidth

        return Image(systemName: selected ? (item.selectedSystemImage ?? item.systemImage) : item.systemImage)
            .font(.system(size: iconSize * 0.8))
            .frame(width: iconSize, height: iconSize)
            .foregroundStyle(iconColor(selected: selected, enabled: isEnabled && item.isEnabled))
            .frame(width: indicatorWidth, height: height)
            .background {
                // Corner full at either size: a 64x32 pill under a labelled icon, a 64pt circle
                // around an unlabelled one.
                Capsule(style: .continuous)
                    .fill(colors.secondaryContainer)
                    // Compose fades the indicator in over a 100ms tween. Split across this
                    // library's two springs it is a fade on the effects one, which lands in about a
                    // tenth of a second, and a horizontal grow on the spatial one — the pill
                    // arrives from under the icon rather than over the destination beside it.
                    .opacity(selected ? 1 : 0)
                    .animation(ExpressiveMotion.fastEffects, value: selected)
                    .scaleEffect(x: selected ? 1 : 0.6, y: 1)
                    .animation(ExpressiveMotion.fastSpatial, value: selected)
            }
    }

    private func iconColor(selected: Bool, enabled: Bool) -> Color {
        // `DisabledIconColor` is `onSurfaceVariant` at 38%.
        guard enabled else { return colors.onSurfaceVariant.opacity(0.38) }
        return selected ? colors.onSecondaryContainer : colors.onSurfaceVariant
    }

    private func labelColor(selected: Bool, enabled: Bool) -> Color {
        guard enabled else { return colors.onSurfaceVariant.opacity(0.38) }
        // The selected label goes to full-strength `onSurface` while its icon goes to
        // `onSecondaryContainer`: the icon is sitting on the indicator and the label is not.
        return selected ? colors.onSurface : colors.onSurfaceVariant
    }
}

/// Applies an accessibility label only when one exists.
private struct SpokenLabel: ViewModifier {
    let label: LocalizedStringKey?

    func body(content: Content) -> some View {
        if let label {
            content.accessibilityLabel(Text(label))
        } else {
            content
        }
    }
}
