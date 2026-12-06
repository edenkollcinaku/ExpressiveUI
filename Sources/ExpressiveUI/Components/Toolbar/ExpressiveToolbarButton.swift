import SwiftUI

// MARK: - Variant

/// Which of Material's two toolbar colour sets a floating toolbar paints with.
///
/// Compose ships them as `FloatingToolbarDefaults.standardFloatingToolbarColors()` and
/// `vibrantFloatingToolbarColors()`. They are not light and dark — each works in either scheme —
/// they are quiet and loud: standard sits on `surfaceContainer` like the rest of the page's
/// chrome, and vibrant takes `primaryContainer`, which makes the toolbar the accent on screen.
///
/// Pick vibrant when the toolbar is the point of the screen — an editor, a camera, a player — and
/// standard when it is one of several things competing for the eye.
public enum ExpressiveToolbarVariant: Sendable, Hashable {
    /// `standardFloatingToolbarColors()`, and the default.
    case standard
    /// `vibrantFloatingToolbarColors()`.
    case vibrant
}

/// The six colours a toolbar paints with, resolved from a variant and the scheme in effect.
///
/// Compose carries these as `FloatingToolbarColors`. The two selected roles are not on that type —
/// they come from `StandardToolbarTokens` / `VibrantToolbarTokens`, which name a full button state
/// set the colours class has not caught up with yet.
struct ExpressiveToolbarPalette {
    var container: Color
    var content: Color
    var selectedContainer: Color
    var selectedContent: Color
    var fabContainer: Color
    var fabContent: Color
    /// `DisabledIconColor` is `onSurface` in both token sets, at Material's 38% for a disabled
    /// control's content. Not `content` faded: a disabled vibrant button goes grey rather than
    /// staying a washed-out accent.
    var disabledContent: Color

    init(_ variant: ExpressiveToolbarVariant, colors: ExpressiveColors) {
        switch variant {
        case .standard:
            // `StandardToolbarTokens.ContainerColor` and `.IconColor`.
            //
            // Compose does not actually render `onSurfaceVariant` here: it derives the content
            // colour with `contentColorFor(surfaceContainer)`, which is `onSurface`, under a TODO
            // that says to read the toolbar tokens instead. The token is the specification and the
            // `contentColorFor` call is the stopgap, so this follows the token — which is also the
            // tone every other icon-on-a-container in this library uses, and the one the navigation
            // bar's unselected icons already carry.
            container = colors.surfaceContainer
            content = colors.onSurfaceVariant
            // `SelectedButtonContainerColor` / `SelectedIconColor`.
            selectedContainer = colors.secondaryContainer
            selectedContent = colors.onSecondaryContainer
            fabContainer = colors.primaryContainer
            fabContent = colors.onPrimaryContainer
        case .vibrant:
            // `VibrantToolbarTokens.ContainerColor` / `.IconColor`. Here the token and
            // `contentColorFor(primaryContainer)` agree, so there is nothing to choose between.
            container = colors.primaryContainer
            content = colors.onPrimaryContainer
            // Vibrant inverts the selection: the toolbar is already the accent, so a chosen button
            // steps *back* to `surfaceContainer` to stand out against it. Standard does the
            // opposite. Same idea either way — selection is the contrast, not a particular hue.
            selectedContainer = colors.surfaceContainer
            selectedContent = colors.onSurface
            fabContainer = colors.tertiaryContainer
            fabContent = colors.onTertiaryContainer
        }
        disabledContent = colors.onSurface.opacity(0.38)
    }
}

/// Carries the variant down to the buttons, so content written as a view builder is coloured by the
/// toolbar it was handed to rather than by a parameter the call site has to repeat per button.
private struct ExpressiveToolbarVariantKey: EnvironmentKey {
    static let defaultValue: ExpressiveToolbarVariant = .standard
}

extension EnvironmentValues {
    var expressiveToolbarVariant: ExpressiveToolbarVariant {
        get { self[ExpressiveToolbarVariantKey.self] }
        set { self[ExpressiveToolbarVariantKey.self] = newValue }
    }
}

// MARK: - Item

/// One action in a toolbar.
///
/// Toolbar buttons are icon-only, so `label` is never drawn — it is what VoiceOver reads, and it is
/// required rather than optional for exactly that reason. Both toolbars take an array of these as
/// their simple form; pass views instead when an action needs to be something other than a button.
///
/// An item is a description of a button, not a piece of data, and a toolbar's actions do not move
/// around: which one this is *is* its position in the list. So there is no `id` here and the
/// toolbars key on the index, which keeps SwiftUI animating the buttons it already had rather than
/// replacing them every time a `body` rebuilds the array.
public struct ExpressiveToolbarItem {
    public var systemImage: String
    /// Spoken, not drawn.
    public var label: LocalizedStringKey
    /// Draws the selected container behind the icon. For an action that is on or off — a bold
    /// button in an editor, a filter that is applied — rather than one that just happens.
    public var isSelected: Bool
    public var isEnabled: Bool
    public var action: () -> Void

    public init(
        systemImage: String,
        label: LocalizedStringKey,
        isSelected: Bool = false,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) {
        self.systemImage = systemImage
        self.label = label
        self.isSelected = isSelected
        self.isEnabled = isEnabled
        self.action = action
    }
}

// MARK: - Button

/// One icon button sized and coloured for a toolbar.
///
/// Both toolbars build these from their `items`. Use it directly inside a toolbar's view-builder
/// content, where it picks up the variant from the toolbar around it:
///
/// ```swift
/// ExpressiveFloatingToolbar(expanded: expanded) {
///     ExpressiveToolbarButton(systemImage: "bold", label: "Bold", isSelected: isBold) { toggleBold() }
///     Divider().frame(height: 24)
///     ExpressiveToolbarButton(systemImage: "textformat", label: "Format") { showFormat() }
/// }
/// ```
///
/// The container is 48pt — the minimum touch target both toolbars' content padding is documented
/// against — around a 24pt icon, and it is painted only while the button is selected. That is not a
/// shortcut: `StandardToolbarTokens.ButtonContainerColor` is `surfaceContainer`, the same token as
/// the toolbar it sits in, and the vibrant set repeats the trick with `primaryContainer`. An
/// unselected toolbar button has a container; it is just the colour of what is behind it.
public struct ExpressiveToolbarButton: View {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.expressiveToolbarVariant) private var variant
    @Environment(\.isEnabled) private var isEnabled

    private let systemImage: String
    private let label: LocalizedStringKey
    private let isSelected: Bool
    /// An item's own `isEnabled`. Separate from the environment's, so a disabled item inside an
    /// enabled toolbar and an enabled item inside a disabled one both come out disabled.
    private let isItemEnabled: Bool
    private let action: () -> Void

    public init(
        systemImage: String,
        label: LocalizedStringKey,
        isSelected: Bool = false,
        action: @escaping () -> Void
    ) {
        self.systemImage = systemImage
        self.label = label
        self.isSelected = isSelected
        self.isItemEnabled = true
        self.action = action
    }

    init(item: ExpressiveToolbarItem) {
        self.systemImage = item.systemImage
        self.label = item.label
        self.isSelected = item.isSelected
        self.isItemEnabled = item.isEnabled
        self.action = item.action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                // A symbol's point size is its cap height, not the box it draws in, so 24pt of
                // token becomes a ~19pt glyph inside a 24pt frame. Same conversion the navigation
                // bar's icons use.
                .font(.system(size: ExpressiveToolbarMetrics.iconSize * 0.8))
                .frame(
                    width: ExpressiveToolbarMetrics.iconSize,
                    height: ExpressiveToolbarMetrics.iconSize
                )
        }
        .buttonStyle(Style(
            isSelected: isSelected,
            palette: ExpressiveToolbarPalette(variant, colors: colors),
            // A style cannot read `isEnabled`, so the effective value is worked out here and handed
            // over: disabled by the item or by the toolbar around it comes to the same thing.
            isEnabled: isEnabled && isItemEnabled
        ))
        .disabled(!isItemEnabled)
        .accessibilityLabel(Text(label))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    /// A `ButtonStyle` rather than a gesture, so the press comes from the same place SwiftUI gets it
    /// for every other button — including one that starts here and slides off.
    private struct Style: ButtonStyle {
        let isSelected: Bool
        let palette: ExpressiveToolbarPalette
        let isEnabled: Bool

        private let size = ExpressiveToolbarMetrics.buttonSize

        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .foregroundStyle(iconColor)
                .frame(width: size, height: size)
                .background {
                    // Corner full at rest, and the pressed corner while held — the shape morph
                    // Expressive gives every button, at the same 8pt `pressedCorner`
                    // `ExpressiveButtonStyle` uses at its small size, which is the size this
                    // container sits closest to. The toolbar token file names no button shape of
                    // its own.
                    RoundedRectangle(
                        cornerRadius: configuration.isPressed ? 8 : size / 2,
                        style: .continuous
                    )
                    .fill(palette.selectedContainer)
                    // Selection is a colour change and gets the effects spring; the press is a
                    // shape change and gets the spatial one.
                    .opacity(isSelected ? 1 : 0)
                    .animation(ExpressiveMotion.fastEffects, value: isSelected)
                }
                .animation(ExpressiveMotion.fastSpatial, value: configuration.isPressed)
                .contentShape(Rectangle())
        }

        private var iconColor: Color {
            guard isEnabled else { return palette.disabledContent }
            return isSelected ? palette.selectedContent : palette.content
        }
    }
}
