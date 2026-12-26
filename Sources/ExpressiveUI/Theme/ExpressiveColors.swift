import SwiftUI

/// The colour roles ExpressiveUI's components read.
///
/// This is Material 3's whole scheme, role for role, as Compose's `ColorScheme` has it. Every role
/// added after the first release has a baseline value, so a consumer's existing
/// `ExpressiveColors(...)` call keeps compiling.
///
/// Supply your own by mapping your app's palette onto it once, near the root. Starting from the
/// baseline for the scheme in effect is the shortest way to a complete set, because a role you do
/// not touch is then right in the dark as well:
///
/// ```swift
/// var colors = ExpressiveColors.baseline(for: colorScheme)
/// colors.primary = brand
/// colors.onPrimary = .white
/// return ContentView().expressiveColors(colors)
/// ```
///
/// Components resolve the scheme through `@Environment(\.colorScheme)`, so pass the set for the
/// scheme in effect — `ExpressiveColors.baseline(for:)` is the shape to copy.
public struct ExpressiveColors: Equatable, Sendable {
    /// The accent an active control fills itself with.
    public var primary: Color
    /// What is legible drawn *on* `primary`. Not necessarily white: Material picks it by luminance,
    /// so a bright seed wants near-black content here.
    public var onPrimary: Color
    /// The quiet accent surface: a FAB menu's items, and anything else that has to read as the
    /// accent without competing with the control that is actually the accent.
    public var primaryContainer: Color
    /// What is legible drawn on `primaryContainer` — and, on a control that has no container of its
    /// own, the accent itself: the switch's check glyph.
    public var onPrimaryContainer: Color
    /// The step between `surfaceContainer` and `surfaceContainerHighest`. Material gives it to a
    /// container that has to read as raised off the page without being a control of its own — the
    /// search bar, whose level of elevation is spent on this token rather than on a shadow.
    public var surfaceContainerHigh: Color
    /// The tinted-elevated surface. An inactive switch track.
    public var surfaceContainerHighest: Color
    /// Borders and inactive control parts that still need to read as a control.
    public var outline: Color
    /// The surface an unselected button in a group sits on: a step up from the page, and quiet
    /// enough that a selected sibling filled with `primary` is obviously the selected one.
    public var surfaceContainer: Color
    /// Text and icons on `surfaceContainer` — the secondary content tone, not full-strength
    /// `onSurface`.
    public var onSurfaceVariant: Color
    /// Full-strength content on the page. Used here mostly at 10%, which is what a disabled
    /// container is made of.
    public var onSurface: Color
    /// The surface an elevated button floats on.
    public var surfaceContainerLow: Color
    /// The tonal accent: a filled tonal button's container.
    public var secondaryContainer: Color
    /// What is legible on `secondaryContainer`.
    public var onSecondaryContainer: Color
    /// The quieter border — an outlined button's edge, where `outline` would be too loud.
    public var outlineVariant: Color
    /// The third accent. Material reserves it for selection *inside* a surface that is already
    /// accented — a chosen menu item, where `primary` would fight the control that opened the menu.
    public var tertiaryContainer: Color
    /// What is legible on `tertiaryContainer`.
    public var onTertiaryContainer: Color
    /// The inverted surface: dark in a light scheme and light in a dark one. Material gives it to
    /// the things that have to read as *not* part of the page they cover — the snackbar's container.
    public var inverseSurface: Color
    /// What is legible drawn on `inverseSurface`.
    public var inverseOnSurface: Color
    /// The accent as it survives inversion. `primary` on an inverted surface is the light scheme's
    /// purple on near-black, which fails contrast; this is the accent picked for that background,
    /// and it is what a snackbar's action label is painted with.
    public var inversePrimary: Color
    /// The second accent, for the things that should read as related to the primary action without
    /// being it. A focus ring is drawn in it.
    public var secondary: Color
    /// What is legible drawn on `secondary`.
    public var onSecondary: Color
    /// The third accent at full strength — a contrasting one, for balance.
    public var tertiary: Color
    /// What is legible drawn on `tertiary`.
    public var onTertiary: Color
    /// Something is wrong: a text field that failed validation, a badge that wants attention.
    public var error: Color
    /// What is legible drawn on `error`.
    public var onError: Color
    /// The quiet error surface.
    public var errorContainer: Color
    /// What is legible drawn on `errorContainer`.
    public var onErrorContainer: Color
    /// The page behind everything. The same tone as `surface` in the baseline schemes.
    public var background: Color
    /// What is legible drawn on `background`.
    public var onBackground: Color
    /// The page a component sits on, and the container of an app bar that has nothing under it.
    public var surface: Color
    /// The older tinted surface. Material kept it, and moved most components to the containers.
    public var surfaceVariant: Color
    /// What tonal elevation tints a surface with. The accent, unless you say otherwise.
    public var surfaceTint: Color
    /// The surface that stays bright in both schemes.
    public var surfaceBright: Color
    /// The surface that stays dim in both schemes.
    public var surfaceDim: Color
    /// The step below `surfaceContainerLow`, for a container that has to recede.
    public var surfaceContainerLowest: Color
    /// What covers the page behind a modal surface. Black in both schemes; the opacity is the
    /// component's, 32% for most of them.
    public var scrim: Color
    /// An accent container that keeps its tone when the scheme changes.
    public var primaryFixed: Color
    /// A stronger `primaryFixed`.
    public var primaryFixedDim: Color
    /// What is legible drawn on `primaryFixed` and `primaryFixedDim`.
    public var onPrimaryFixed: Color
    /// Lower-emphasis content on the primary fixed roles.
    public var onPrimaryFixedVariant: Color
    /// A secondary container that keeps its tone when the scheme changes.
    public var secondaryFixed: Color
    /// A stronger `secondaryFixed`.
    public var secondaryFixedDim: Color
    /// What is legible drawn on `secondaryFixed` and `secondaryFixedDim`.
    public var onSecondaryFixed: Color
    /// Lower-emphasis content on the secondary fixed roles.
    public var onSecondaryFixedVariant: Color
    /// A tertiary container that keeps its tone when the scheme changes.
    public var tertiaryFixed: Color
    /// A stronger `tertiaryFixed`.
    public var tertiaryFixedDim: Color
    /// What is legible drawn on `tertiaryFixed` and `tertiaryFixedDim`.
    public var onTertiaryFixed: Color
    /// Lower-emphasis content on the tertiary fixed roles.
    public var onTertiaryFixedVariant: Color

    /// The roles added after the first release carry defaults, so call sites written before they
    /// existed keep compiling. Those defaults are the baseline *light* values, which are wrong in
    /// the dark — pass the set for the scheme in effect, as `baseline(for:)` does.
    ///
    /// The roles that default to nil are the same rule written shorter: nil is the baseline light
    /// value, except `surfaceTint`, which is whatever `primary` is.
    public init(
        primary: Color,
        onPrimary: Color,
        onPrimaryContainer: Color,
        surfaceContainerHighest: Color,
        outline: Color,
        // Spelled out rather than written as `Color(hex: 0xEADDFF)`, which the compiler rejects in a
        // public default: the hex initialiser is internal.
        primaryContainer: Color = Color(.sRGB, red: 234 / 255, green: 221 / 255, blue: 255 / 255, opacity: 1),
        surfaceContainer: Color = Color(.sRGB, red: 243 / 255, green: 237 / 255, blue: 247 / 255, opacity: 1),
        onSurfaceVariant: Color = Color(.sRGB, red: 73 / 255, green: 69 / 255, blue: 79 / 255, opacity: 1),
        onSurface: Color = Color(.sRGB, red: 29 / 255, green: 27 / 255, blue: 32 / 255, opacity: 1),
        surfaceContainerLow: Color = Color(.sRGB, red: 247 / 255, green: 242 / 255, blue: 250 / 255, opacity: 1),
        secondaryContainer: Color = Color(.sRGB, red: 232 / 255, green: 222 / 255, blue: 248 / 255, opacity: 1),
        onSecondaryContainer: Color = Color(.sRGB, red: 29 / 255, green: 25 / 255, blue: 43 / 255, opacity: 1),
        outlineVariant: Color = Color(.sRGB, red: 202 / 255, green: 196 / 255, blue: 208 / 255, opacity: 1),
        tertiaryContainer: Color = Color(.sRGB, red: 255 / 255, green: 216 / 255, blue: 228 / 255, opacity: 1),
        onTertiaryContainer: Color = Color(.sRGB, red: 49 / 255, green: 17 / 255, blue: 29 / 255, opacity: 1),
        inverseSurface: Color = Color(.sRGB, red: 50 / 255, green: 47 / 255, blue: 53 / 255, opacity: 1),
        inverseOnSurface: Color = Color(.sRGB, red: 245 / 255, green: 239 / 255, blue: 247 / 255, opacity: 1),
        inversePrimary: Color = Color(.sRGB, red: 208 / 255, green: 188 / 255, blue: 255 / 255, opacity: 1),
        surfaceContainerHigh: Color = Color(.sRGB, red: 236 / 255, green: 230 / 255, blue: 240 / 255, opacity: 1),
        secondary: Color? = nil,
        onSecondary: Color? = nil,
        tertiary: Color? = nil,
        onTertiary: Color? = nil,
        error: Color? = nil,
        onError: Color? = nil,
        errorContainer: Color? = nil,
        onErrorContainer: Color? = nil,
        background: Color? = nil,
        onBackground: Color? = nil,
        surface: Color? = nil,
        surfaceVariant: Color? = nil,
        surfaceTint: Color? = nil,
        surfaceBright: Color? = nil,
        surfaceDim: Color? = nil,
        surfaceContainerLowest: Color? = nil,
        scrim: Color? = nil,
        primaryFixed: Color? = nil,
        primaryFixedDim: Color? = nil,
        onPrimaryFixed: Color? = nil,
        onPrimaryFixedVariant: Color? = nil,
        secondaryFixed: Color? = nil,
        secondaryFixedDim: Color? = nil,
        onSecondaryFixed: Color? = nil,
        onSecondaryFixedVariant: Color? = nil,
        tertiaryFixed: Color? = nil,
        tertiaryFixedDim: Color? = nil,
        onTertiaryFixed: Color? = nil,
        onTertiaryFixedVariant: Color? = nil
    ) {
        self.primary = primary
        self.onPrimary = onPrimary
        self.primaryContainer = primaryContainer
        self.surfaceContainer = surfaceContainer
        self.onSurfaceVariant = onSurfaceVariant
        self.onSurface = onSurface
        self.surfaceContainerLow = surfaceContainerLow
        self.secondaryContainer = secondaryContainer
        self.onSecondaryContainer = onSecondaryContainer
        self.outlineVariant = outlineVariant
        self.tertiaryContainer = tertiaryContainer
        self.onTertiaryContainer = onTertiaryContainer
        self.inverseSurface = inverseSurface
        self.inverseOnSurface = inverseOnSurface
        self.inversePrimary = inversePrimary
        self.surfaceContainerHigh = surfaceContainerHigh
        self.onPrimaryContainer = onPrimaryContainer
        self.surfaceContainerHighest = surfaceContainerHighest
        self.outline = outline
        self.secondary = secondary ?? Color(hex: 0x625B71)
        self.onSecondary = onSecondary ?? .white
        self.tertiary = tertiary ?? Color(hex: 0x7D5260)
        self.onTertiary = onTertiary ?? .white
        self.error = error ?? Color(hex: 0xB3261E)
        self.onError = onError ?? .white
        self.errorContainer = errorContainer ?? Color(hex: 0xF9DEDC)
        self.onErrorContainer = onErrorContainer ?? Color(hex: 0x410E0B)
        self.background = background ?? Color(hex: 0xFEF7FF)
        self.onBackground = onBackground ?? Color(hex: 0x1D1B20)
        self.surface = surface ?? Color(hex: 0xFEF7FF)
        self.surfaceVariant = surfaceVariant ?? Color(hex: 0xE7E0EC)
        self.surfaceTint = surfaceTint ?? primary
        self.surfaceBright = surfaceBright ?? Color(hex: 0xFEF7FF)
        self.surfaceDim = surfaceDim ?? Color(hex: 0xDED8E1)
        self.surfaceContainerLowest = surfaceContainerLowest ?? .white
        self.scrim = scrim ?? .black
        self.primaryFixed = primaryFixed ?? Color(hex: 0xEADDFF)
        self.primaryFixedDim = primaryFixedDim ?? Color(hex: 0xD0BCFF)
        self.onPrimaryFixed = onPrimaryFixed ?? Color(hex: 0x21005D)
        self.onPrimaryFixedVariant = onPrimaryFixedVariant ?? Color(hex: 0x4F378B)
        self.secondaryFixed = secondaryFixed ?? Color(hex: 0xE8DEF8)
        self.secondaryFixedDim = secondaryFixedDim ?? Color(hex: 0xCCC2DC)
        self.onSecondaryFixed = onSecondaryFixed ?? Color(hex: 0x1D192B)
        self.onSecondaryFixedVariant = onSecondaryFixedVariant ?? Color(hex: 0x4A4458)
        self.tertiaryFixed = tertiaryFixed ?? Color(hex: 0xFFD8E4)
        self.tertiaryFixedDim = tertiaryFixedDim ?? Color(hex: 0xEFB8C8)
        self.onTertiaryFixed = onTertiaryFixed ?? Color(hex: 0x31111D)
        self.onTertiaryFixedVariant = onTertiaryFixedVariant ?? Color(hex: 0x633B48)
    }
}

public extension ExpressiveColors {
    /// Material 3's baseline scheme — the purple one the spec ships when no seed colour is given.
    /// It exists so a component is correct with zero setup, not because it is the look you want.
    static func baseline(for scheme: ColorScheme) -> ExpressiveColors {
        scheme == .dark ? .baselineDark : .baselineLight
    }

    static let baselineLight = ExpressiveColors(
        primary: Color(hex: 0x6750A4),
        onPrimary: .white,
        onPrimaryContainer: Color(hex: 0x21005D),
        surfaceContainerHighest: Color(hex: 0xE6E0E9),
        outline: Color(hex: 0x79747E),
        primaryContainer: Color(hex: 0xEADDFF),
        surfaceContainer: Color(hex: 0xF3EDF7),
        onSurfaceVariant: Color(hex: 0x49454F),
        onSurface: Color(hex: 0x1D1B20),
        surfaceContainerLow: Color(hex: 0xF7F2FA),
        secondaryContainer: Color(hex: 0xE8DEF8),
        onSecondaryContainer: Color(hex: 0x1D192B),
        outlineVariant: Color(hex: 0xCAC4D0),
        tertiaryContainer: Color(hex: 0xFFD8E4),
        onTertiaryContainer: Color(hex: 0x31111D),
        inverseSurface: Color(hex: 0x322F35),
        inverseOnSurface: Color(hex: 0xF5EFF7),
        inversePrimary: Color(hex: 0xD0BCFF),
        surfaceContainerHigh: Color(hex: 0xECE6F0),
        secondary: Color(hex: 0x625B71),
        onSecondary: .white,
        tertiary: Color(hex: 0x7D5260),
        onTertiary: .white,
        error: Color(hex: 0xB3261E),
        onError: .white,
        errorContainer: Color(hex: 0xF9DEDC),
        onErrorContainer: Color(hex: 0x410E0B),
        background: Color(hex: 0xFEF7FF),
        onBackground: Color(hex: 0x1D1B20),
        surface: Color(hex: 0xFEF7FF),
        surfaceVariant: Color(hex: 0xE7E0EC),
        surfaceBright: Color(hex: 0xFEF7FF),
        surfaceDim: Color(hex: 0xDED8E1),
        surfaceContainerLowest: .white,
        scrim: .black,
        primaryFixed: Color(hex: 0xEADDFF),
        primaryFixedDim: Color(hex: 0xD0BCFF),
        onPrimaryFixed: Color(hex: 0x21005D),
        onPrimaryFixedVariant: Color(hex: 0x4F378B),
        secondaryFixed: Color(hex: 0xE8DEF8),
        secondaryFixedDim: Color(hex: 0xCCC2DC),
        onSecondaryFixed: Color(hex: 0x1D192B),
        onSecondaryFixedVariant: Color(hex: 0x4A4458),
        tertiaryFixed: Color(hex: 0xFFD8E4),
        tertiaryFixedDim: Color(hex: 0xEFB8C8),
        onTertiaryFixed: Color(hex: 0x31111D),
        onTertiaryFixedVariant: Color(hex: 0x633B48)
    )

    /// The light scheme `MaterialExpressiveTheme` uses: the baseline, with the content on the four
    /// containers lifted from tone 10 to tone 30, so it reads as the accent rather than as black.
    static let expressiveLight: ExpressiveColors = {
        var colors = baselineLight
        colors.onPrimaryContainer = Color(hex: 0x4F378B)
        colors.onSecondaryContainer = Color(hex: 0x4A4458)
        colors.onTertiaryContainer = Color(hex: 0x633B48)
        colors.onErrorContainer = Color(hex: 0x8C1D18)
        return colors
    }()

    static let baselineDark = ExpressiveColors(
        primary: Color(hex: 0xD0BCFF),
        onPrimary: Color(hex: 0x381E72),
        onPrimaryContainer: Color(hex: 0xEADDFF),
        surfaceContainerHighest: Color(hex: 0x36343B),
        outline: Color(hex: 0x938F99),
        primaryContainer: Color(hex: 0x4F378B),
        surfaceContainer: Color(hex: 0x211F26),
        onSurfaceVariant: Color(hex: 0xCAC4D0),
        onSurface: Color(hex: 0xE6E0E9),
        surfaceContainerLow: Color(hex: 0x1D1B20),
        secondaryContainer: Color(hex: 0x4A4458),
        onSecondaryContainer: Color(hex: 0xE8DEF8),
        outlineVariant: Color(hex: 0x49454F),
        tertiaryContainer: Color(hex: 0x633B48),
        onTertiaryContainer: Color(hex: 0xFFD8E4),
        // Inverted, so the dark scheme's inverse surface is the light scheme's surface and back.
        inverseSurface: Color(hex: 0xE6E0E9),
        inverseOnSurface: Color(hex: 0x322F35),
        inversePrimary: Color(hex: 0x6750A4),
        surfaceContainerHigh: Color(hex: 0x2B2930),
        secondary: Color(hex: 0xCCC2DC),
        onSecondary: Color(hex: 0x332D41),
        tertiary: Color(hex: 0xEFB8C8),
        onTertiary: Color(hex: 0x492532),
        error: Color(hex: 0xF2B8B5),
        onError: Color(hex: 0x601410),
        errorContainer: Color(hex: 0x8C1D18),
        onErrorContainer: Color(hex: 0xF9DEDC),
        background: Color(hex: 0x141218),
        onBackground: Color(hex: 0xE6E0E9),
        surface: Color(hex: 0x141218),
        surfaceVariant: Color(hex: 0x49454F),
        surfaceBright: Color(hex: 0x3B383E),
        surfaceDim: Color(hex: 0x141218),
        surfaceContainerLowest: Color(hex: 0x0F0D13),
        scrim: .black,
        primaryFixed: Color(hex: 0xEADDFF),
        primaryFixedDim: Color(hex: 0xD0BCFF),
        onPrimaryFixed: Color(hex: 0x21005D),
        onPrimaryFixedVariant: Color(hex: 0x4F378B),
        secondaryFixed: Color(hex: 0xE8DEF8),
        secondaryFixedDim: Color(hex: 0xCCC2DC),
        onSecondaryFixed: Color(hex: 0x1D192B),
        onSecondaryFixedVariant: Color(hex: 0x4A4458),
        tertiaryFixed: Color(hex: 0xFFD8E4),
        tertiaryFixedDim: Color(hex: 0xEFB8C8),
        onTertiaryFixed: Color(hex: 0x31111D),
        onTertiaryFixedVariant: Color(hex: 0x633B48)
    )

    /// The role that is legible drawn on `container`, or nil if `container` is not a role of this
    /// scheme. Compose's `contentColorFor`, including its order: a scheme that gives two containers
    /// the same colour answers with the first one's pair.
    func contentColor(for container: Color) -> Color? {
        let pairs: [(Color, Color)] = [
            (primary, onPrimary), (secondary, onSecondary), (tertiary, onTertiary),
            (background, onBackground), (error, onError),
            (primaryContainer, onPrimaryContainer), (secondaryContainer, onSecondaryContainer),
            (tertiaryContainer, onTertiaryContainer), (errorContainer, onErrorContainer),
            (inverseSurface, inverseOnSurface), (surface, onSurface),
            (surfaceVariant, onSurfaceVariant), (surfaceBright, onSurface),
            (surfaceContainer, onSurface), (surfaceContainerHigh, onSurface),
            (surfaceContainerHighest, onSurface), (surfaceContainerLow, onSurface),
            (surfaceContainerLowest, onSurface), (surfaceDim, onSurface),
            (primaryFixed, onPrimaryFixed), (primaryFixedDim, onPrimaryFixed),
            (secondaryFixed, onSecondaryFixed), (secondaryFixedDim, onSecondaryFixed),
            (tertiaryFixed, onTertiaryFixed), (tertiaryFixedDim, onTertiaryFixed),
        ]
        return pairs.first { $0.0 == container }?.1
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}
