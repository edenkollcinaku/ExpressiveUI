import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveDynamicColorsTests: XCTestCase {
    // MARK: The solver

    /// What an Android 17 phone made of its own wallpaper, read back with
    /// `cmd overlay lookup android android:color/system_accent1_10` through `_900`. Every tone has to
    /// come out to the last bit from a hue and a chroma alone.
    func testPalettesMatchAPhone() {
        let tones: [Double] = [99, 95, 90, 80, 70, 60, 50, 40, 30, 20, 10]
        let palettes: [(ExpressiveTonalPalette, [UInt32])] = [
            (.init(hue: 271, chroma: 32), [
                0xFEFBFF, 0xEEF0FF, 0xDAE2FF, 0xB5C5F9, 0x9AAADD, 0x7F8FC0, 0x6676A5, 0x4D5D8B, 0x354571, 0x1D2E59, 0x051944,
            ]),
            (.init(hue: 271, chroma: 16), [
                0xFEFBFF, 0xEEF0FF, 0xDDE2F9, 0xC0C6DD, 0xA5AAC1, 0x8B90A5, 0x71768B, 0x585E71, 0x414659, 0x2A3042, 0x151B2C,
            ]),
            (.init(hue: 311, chroma: 28), [
                0xFFFBFF, 0xFAECFF, 0xF0DBFF, 0xD7BDEC, 0xBBA2CF, 0x9F87B3, 0x856E98, 0x6B567E, 0x533E65, 0x3B284D, 0x251337,
            ]),
            (.init(hue: 271, chroma: 5), [
                0xFEFBFF, 0xF2F0F6, 0xE3E2E7, 0xC7C6CB, 0xABAAB0, 0x919095, 0x77777C, 0x5E5E63, 0x46464B, 0x2F3035, 0x1A1B20,
            ]),
        ]
        for (palette, ramp) in palettes {
            XCTAssertEqual(tones.map(palette.rgb), ramp, "\(palette)")
        }
    }

    func testReadsHueChromaAndTone() {
        let blue = ExpressiveHCT(rgb: 0x0000FF)
        XCTAssertEqual(blue.hue, 282.788, accuracy: 0.001)
        XCTAssertEqual(blue.chroma, 87.231, accuracy: 0.001)
        XCTAssertEqual(blue.tone, 32.303, accuracy: 0.001)
        let red = ExpressiveHCT(rgb: 0xFF0000)
        XCTAssertEqual(red.hue, 27.408, accuracy: 0.001)
        XCTAssertEqual(red.tone, 53.233, accuracy: 0.001)
    }

    /// The whole reason to work in tone: where a colour does not exist, it is the chroma that gives
    /// way. Asked for the impossible at every hue, the tone still comes out within a rounding.
    func testToneSurvivesAnImpossibleChroma() {
        for hue in stride(from: 0.0, to: 360, by: 15) {
            for tone in stride(from: 10.0, through: 90, by: 20) {
                let found = ExpressiveHCT(rgb: ExpressiveHCT(hue: hue, chroma: 200, tone: tone).rgb)
                XCTAssertEqual(found.tone, tone, accuracy: 0.6, "hue \(hue)")
            }
        }
    }

    func testColoursSurviveTheRoundTrip() {
        for rgb: UInt32 in [0x6750A4, 0x7D5260, 0x00FF00, 0xFFFF00, 0x123456, 0xFEF7FF, 0x808080, 0, 0xFFFFFF] {
            XCTAssertEqual(ExpressiveHCT(rgb: rgb).rgb, rgb, String(rgb, radix: 16))
        }
    }

    func testBlackAndWhiteAreTheEndsOfEveryPalette() {
        let palette = ExpressiveTonalPalette(hue: 120, chroma: 48)
        XCTAssertEqual(palette.rgb(0), 0)
        XCTAssertEqual(palette.rgb(100), 0xFFFFFF)
    }

    // MARK: The scheme

    func testASchemeFromBlue() {
        let light = ExpressiveColors(seed: Color(hex: 0x0000FF), scheme: .light)
        XCTAssertEqual(light.primary.sRGB, 0x555992)
        XCTAssertEqual(light.onPrimary.sRGB, 0xFFFFFF)
        XCTAssertEqual(light.primaryContainer.sRGB, 0xE0E0FF)
        XCTAssertEqual(light.secondary.sRGB, 0x5C5D72)
        XCTAssertEqual(light.tertiary.sRGB, 0x78536B)
        XCTAssertEqual(light.surface.sRGB, 0xFBF8FF)

        let dark = ExpressiveColors(seed: Color(hex: 0x0000FF), scheme: .dark)
        XCTAssertEqual(dark.primary.sRGB, 0xBEC2FF)
        XCTAssertEqual(dark.surface.sRGB, 0x131318)
        XCTAssertEqual(dark.primaryFixed, light.primaryFixed)
    }

    /// Text on a filled button, on a container and on the page, at WCAG's 4.5 to 1, for any seed.
    func testEverySeedIsReadable() {
        func contrast(_ a: Color, _ b: Color) -> Double {
            func luminance(_ color: Color) -> Double {
                let tone = ExpressiveHCT(rgb: color.sRGB).tone
                return tone > 8 ? pow((tone + 16) / 116, 3) : tone / 903.3
            }
            let (x, y) = (luminance(a), luminance(b))
            return (max(x, y) + 0.05) / (min(x, y) + 0.05)
        }
        for seed: UInt32 in [0xFFFF00, 0x000000, 0xFFFFFF, 0xFF0000, 0x00FF88, 0x3366CC, 0x808080] {
            for scheme in [ColorScheme.light, .dark] {
                let colors = ExpressiveColors(seed: Color(hex: seed), scheme: scheme)
                let pairs = [
                    (colors.primary, colors.onPrimary), (colors.primaryContainer, colors.onPrimaryContainer),
                    (colors.secondary, colors.onSecondary), (colors.tertiaryContainer, colors.onTertiaryContainer),
                    (colors.surface, colors.onSurface), (colors.surfaceContainerHighest, colors.onSurfaceVariant),
                    (colors.inverseSurface, colors.inverseOnSurface),
                ]
                for (index, pair) in pairs.enumerated() {
                    XCTAssertGreaterThan(contrast(pair.0, pair.1), 4.5, "seed \(String(seed, radix: 16)) pair \(index)")
                }
            }
        }
    }

    func testTheErrorRolesAreLeftAlone() {
        let colors = ExpressiveColors(seed: .green, scheme: .light)
        XCTAssertEqual(colors.error, ExpressiveColors.baseline(for: .light).error)
    }

    func testAColourFromAnotherSpaceIsReadInSRGB() {
        XCTAssertEqual(Color(.displayP3, red: 1, green: 0, blue: 0).sRGB, 0xFF0000)
        XCTAssertEqual(Color.white.sRGB, 0xFFFFFF)
    }

    /// A scheme is made in the body of a view, so it has to cost next to nothing.
    func testASchemeIsCheap() {
        let start = Date()
        for seed in 0..<100 { _ = ExpressiveColors(seed: Color(hex: UInt32(seed) * 0x20202), scheme: .light) }
        XCTAssertLessThan(Date().timeIntervalSince(start) / 100, 0.004)
    }
}
