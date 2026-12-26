import SwiftUI

#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

public extension ExpressiveColors {
    /// A whole scheme made from one colour, as Android makes one from a wallpaper.
    ///
    /// ```swift
    /// ContentView()
    ///     .expressiveColors(ExpressiveColors(seed: brand, scheme: colorScheme))
    /// ```
    ///
    /// The seed gives its hue and nothing else. `primary` is that hue at the tone that is legible,
    /// which is seldom the seed itself, and every other role is a tone from the same handful of
    /// palettes. That is why any seed at all comes out readable, in the light and in the dark. Set
    /// `primary` afterwards if the brand's exact colour has to appear.
    ///
    /// These are the palettes Android calls *tonal spot*, its default, in the version from Android 12
    /// to 15, mapped onto roles by the same table as Compose's `dynamicLightColorScheme`. The error
    /// roles are not touched: red means the same thing whatever the brand is.
    init(seed: Color, scheme: ColorScheme) {
        self = ExpressiveTonalSpot(seed: ExpressiveHCT(rgb: seed.sRGB)).colors(for: scheme)
    }
}

/// One hue at one chroma, from which every tone can be drawn. `TonalPalette`.
struct ExpressiveTonalPalette: Equatable {
    let hue: Double
    let chroma: Double

    func rgb(_ tone: Double) -> UInt32 { ExpressiveHCT(hue: hue, chroma: chroma, tone: tone).rgb }
    func callAsFunction(_ tone: Double) -> Color { Color(hex: rgb(tone)) }
}

/// The five palettes a scheme is made of, and the tones each role takes from them.
struct ExpressiveTonalSpot: Equatable {
    let primary: ExpressiveTonalPalette
    let secondary: ExpressiveTonalPalette
    let tertiary: ExpressiveTonalPalette
    let neutral: ExpressiveTonalPalette
    let neutralVariant: ExpressiveTonalPalette

    init(seed: ExpressiveHCT) {
        primary = .init(hue: seed.hue, chroma: 36)
        secondary = .init(hue: seed.hue, chroma: 16)
        tertiary = .init(hue: (seed.hue + 60).truncatingRemainder(dividingBy: 360), chroma: 24)
        neutral = .init(hue: seed.hue, chroma: 6)
        neutralVariant = .init(hue: seed.hue, chroma: 8)
    }

    func colors(for scheme: ColorScheme) -> ExpressiveColors {
        let isDark = scheme == .dark
        var colors = ExpressiveColors.baseline(for: scheme)
        func tone(_ palette: ExpressiveTonalPalette, _ light: Double, _ dark: Double) -> Color {
            palette(isDark ? dark : light)
        }

        colors.primary = tone(primary, 40, 80)
        colors.onPrimary = tone(primary, 100, 20)
        colors.primaryContainer = tone(primary, 90, 30)
        colors.onPrimaryContainer = tone(primary, 10, 90)
        colors.inversePrimary = tone(primary, 80, 40)
        colors.surfaceTint = colors.primary

        colors.secondary = tone(secondary, 40, 80)
        colors.onSecondary = tone(secondary, 100, 20)
        colors.secondaryContainer = tone(secondary, 90, 30)
        colors.onSecondaryContainer = tone(secondary, 10, 90)

        colors.tertiary = tone(tertiary, 40, 80)
        colors.onTertiary = tone(tertiary, 100, 20)
        colors.tertiaryContainer = tone(tertiary, 90, 30)
        colors.onTertiaryContainer = tone(tertiary, 10, 90)

        colors.surface = tone(neutral, 98, 6)
        colors.onSurface = tone(neutral, 10, 90)
        colors.background = colors.surface
        colors.onBackground = colors.onSurface
        colors.inverseSurface = tone(neutral, 20, 90)
        colors.inverseOnSurface = tone(neutral, 95, 20)
        colors.surfaceBright = tone(neutral, 98, 24)
        colors.surfaceDim = tone(neutral, 87, 6)
        colors.surfaceContainerLowest = tone(neutral, 100, 4)
        colors.surfaceContainerLow = tone(neutral, 96, 10)
        colors.surfaceContainer = tone(neutral, 94, 12)
        colors.surfaceContainerHigh = tone(neutral, 92, 17)
        colors.surfaceContainerHighest = tone(neutral, 90, 22)

        colors.surfaceVariant = tone(neutralVariant, 90, 30)
        colors.onSurfaceVariant = tone(neutralVariant, 30, 80)
        colors.outline = tone(neutralVariant, 50, 60)
        colors.outlineVariant = tone(neutralVariant, 80, 30)

        // The fixed roles are the ones that do not change between light and dark.
        colors.primaryFixed = primary(90)
        colors.primaryFixedDim = primary(80)
        colors.onPrimaryFixed = primary(10)
        colors.onPrimaryFixedVariant = primary(30)
        colors.secondaryFixed = secondary(90)
        colors.secondaryFixedDim = secondary(80)
        colors.onSecondaryFixed = secondary(10)
        colors.onSecondaryFixedVariant = secondary(30)
        colors.tertiaryFixed = tertiary(90)
        colors.tertiaryFixedDim = tertiary(80)
        colors.onTertiaryFixed = tertiary(10)
        colors.onTertiaryFixedVariant = tertiary(30)
        return colors
    }
}

extension Color {
    /// This colour as sRGB, 0xRRGGBB, whatever space it was made in. One outside sRGB is clamped.
    var sRGB: UInt32 {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0
        #if canImport(UIKit)
        UIColor(self).getRed(&red, green: &green, blue: &blue, alpha: nil)
        #else
        NSColor(self).usingColorSpace(.sRGB)?.getRed(&red, green: &green, blue: &blue, alpha: nil)
        #endif
        func byte(_ component: CGFloat) -> UInt32 { UInt32((min(max(component, 0), 1) * 255).rounded()) }
        return byte(red) << 16 | byte(green) << 8 | byte(blue)
    }
}
