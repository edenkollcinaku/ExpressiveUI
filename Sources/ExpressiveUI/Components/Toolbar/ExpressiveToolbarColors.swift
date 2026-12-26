import SwiftUI

/// Which of Material's two sets of colours a toolbar paints with. Neither is the light or the dark
/// one: each works in both.
public enum ExpressiveToolbarVariant: Sendable, Hashable, CaseIterable {
    /// `surfaceContainer`, like the rest of the page's furniture. The default. Compose's
    /// `standardFloatingToolbarColors()`.
    case standard
    /// `primaryContainer`, for a screen the toolbar is the point of. `vibrantFloatingToolbarColors()`.
    case vibrant
}

/// Replacements for a toolbar's colours. What is left nil comes from its variant. Compose's
/// `FloatingToolbarColors`.
///
/// ```swift
/// ExpressiveFloatingToolbar(colors: .init(container: colors.secondaryContainer)) { … }
/// ```
public struct ExpressiveToolbarColors: Equatable, Sendable {
    public var container: Color?
    /// Text and icons. Nil is what goes with `container` if that is one of the scheme's roles, and the
    /// variant's own if it is not.
    public var content: Color?
    /// The FAB beside a floating toolbar. Its content goes with it in the same way.
    public var fabContainer: Color?
    public var fabContent: Color?

    public init(
        container: Color? = nil,
        content: Color? = nil,
        fabContainer: Color? = nil,
        fabContent: Color? = nil
    ) {
        self.container = container
        self.content = content
        self.fabContainer = fabContainer
        self.fabContent = fabContent
    }
}

/// The four colours a toolbar ends up with.
struct ExpressiveToolbarPalette: Equatable {
    let container: Color
    let content: Color
    let fab: ExpressiveFABColor

    init(
        _ variant: ExpressiveToolbarVariant,
        overriding colors: ExpressiveToolbarColors = ExpressiveToolbarColors(),
        in theme: ExpressiveColors
    ) {
        // `defaultFloatingToolbarStandardColors` and `defaultFloatingToolbarVibrantColors`. The docked
        // bar's own are the standard ones, and Compose's samples make it vibrant with the others.
        let isVibrant = variant == .vibrant
        container = colors.container ?? (isVibrant ? theme.primaryContainer : theme.surfaceContainer)
        content = colors.content ?? theme.contentColor(for: container)
            ?? (isVibrant ? theme.onPrimaryContainer : theme.onSurface)
        let fabContainer = colors.fabContainer ?? (isVibrant ? theme.tertiaryContainer : theme.primaryContainer)
        fab = ExpressiveFABColor(
            container: fabContainer,
            content: colors.fabContent ?? theme.contentColor(for: fabContainer)
                ?? (isVibrant ? theme.onTertiaryContainer : theme.onPrimaryContainer)
        )
    }
}
