import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveThemeTests: XCTestCase {
    // MARK: - Motion

    /// `ExpressiveMotionTokens` and `StandardMotionTokens`.
    func testTheTwoSchemesCarryTheirTokens() {
        func pair(_ spring: ExpressiveSpring) -> [Double] { [spring.dampingRatio, spring.stiffness] }
        let expressive = ExpressiveMotionScheme.expressive
        XCTAssertEqual(pair(expressive.defaultSpatialSpring), [0.8, 380])
        XCTAssertEqual(pair(expressive.fastSpatialSpring), [0.6, 800])
        XCTAssertEqual(pair(expressive.slowSpatialSpring), [0.8, 200])
        let standard = ExpressiveMotionScheme.standard
        XCTAssertEqual(pair(standard.defaultSpatialSpring), [0.9, 700])
        XCTAssertEqual(pair(standard.fastSpatialSpring), [0.9, 1400])
        XCTAssertEqual(pair(standard.slowSpatialSpring), [0.9, 300])
        for scheme in [expressive, standard] {
            XCTAssertEqual(pair(scheme.defaultEffectsSpring), [1, 1600])
            XCTAssertEqual(pair(scheme.fastEffectsSpring), [1, 3800])
            XCTAssertEqual(pair(scheme.slowEffectsSpring), [1, 800])
        }
    }

    /// For a unit mass the period is `2π / √stiffness`, which is the number SwiftUI calls response.
    func testStiffnessConvertsToResponse() {
        XCTAssertEqual(ExpressiveSpring(dampingRatio: 0.6, stiffness: 800).response, 0.2221, accuracy: 0.0001)
        XCTAssertEqual(ExpressiveSpring(dampingRatio: 0.9, stiffness: 1400).response, 0.1679, accuracy: 0.0001)
    }

    func testTheEnvironmentIsExpressiveUntilToldOtherwise() {
        var values = EnvironmentValues()
        XCTAssertEqual(values.expressiveMotion, .expressive)
        values.expressiveMotion = .standard
        XCTAssertEqual(values.expressiveMotion, .standard)
    }

    // MARK: - Corners

    /// Halfway between a pill and a 12pt corner is half of each, whatever the size: the resolved
    /// radius interpolates exactly as Compose's does after resolving both.
    func testAPillAnimatesIntoAFixedCorner() {
        let full = ExpressiveCorner.full, fixed = ExpressiveCorner.points(12)
        var middle = full
        var delta = fixed.animatableData - full.animatableData
        delta.scale(by: 0.5)
        middle.animatableData = full.animatableData + delta
        for side: CGFloat in [32, 40, 96] {
            XCTAssertEqual(middle.radius(minimumSide: side), (side / 2 + 12) / 2, accuracy: 0.0001)
        }
    }

    func testAnOvershootingCornerNeverGoesNegative() {
        XCTAssertEqual(ExpressiveCorner.points(-3).radius(minimumSide: 40), 0)
    }

    /// Compose's `CornerBasedShape` scales two corners that would meet, against the shorter side.
    func testCornersThatWouldMeetAreScaledTogether() {
        let radii = ExpressiveCornerShape(leading: .points(40), trailing: .points(4)).radii(in: CGSize(width: 100, height: 40))
        XCTAssertEqual(radii.topLeading, 20)
        XCTAssertEqual(radii.bottomLeading, 20)
        XCTAssertEqual(radii.topTrailing, 4)
    }

    func testTheScaleIsMaterials() {
        let scale = ExpressiveCornerScale()
        XCTAssertEqual(
            [scale.extraSmall, scale.small, scale.medium, scale.large, scale.largeIncreased,
             scale.extraLarge, scale.extraLargeIncreased, scale.extraExtraLarge].map(\.points),
            [4, 8, 12, 16, 20, 28, 32, 48]
        )
    }

    /// Leading corners stay leading. `path(in:)` draws left to right, and the mirroring is
    /// SwiftUI's, so the check is on what comes out.
    func testLeadingCornersFollowTheLayoutDirection() throws {
        func corner(_ direction: LayoutDirection, x: Int) throws -> UInt8 {
            let view = ExpressiveCornerShape(leading: .full)
                .fill(.black)
                .frame(width: 40, height: 40)
                .background(Color.white)
                .environment(\.layoutDirection, direction)
            return try gray(of: view, x: x, y: 1)
        }
        XCTAssertGreaterThan(try corner(.leftToRight, x: 1), 200)
        XCTAssertLessThan(try corner(.leftToRight, x: 38), 50)
        XCTAssertLessThan(try corner(.rightToLeft, x: 1), 50)
        XCTAssertGreaterThan(try corner(.rightToLeft, x: 38), 200)
    }

    // MARK: - Typography

    /// One line of a role takes up the role's line height, which is what the paddings around it in
    /// every token file assume.
    func testALineIsAsTallAsItsRole() throws {
        let roles: [(KeyPath<ExpressiveTypography, ExpressiveTextStyle>, CGFloat)] = [
            (\.displayLarge, 64), (\.headlineSmall, 32), (\.titleMedium, 24),
            (\.bodyLarge, 24), (\.bodyMedium, 20), (\.labelLarge, 20), (\.labelSmall, 16),
        ]
        for (role, height) in roles {
            let size = try size(of: Text(verbatim: "Hxg").expressiveTextStyle(role))
            XCTAssertEqual(size.height, height, accuracy: 0.51, "\(role)")
        }
    }

    func testTwoLinesAreTwiceAsTall() throws {
        let size = try size(of: Text(verbatim: "one\ntwo").expressiveTextStyle(\.bodyMedium))
        XCTAssertEqual(size.height, 40, accuracy: 1)
    }

    func testABrandFontReachesTheBrandRolesOnly() {
        let scale = ExpressiveTypography().fontName("Plain", brand: "Brand")
        XCTAssertEqual(scale.titleLarge.fontName, "Brand")
        XCTAssertEqual(scale.displaySmallEmphasized.fontName, "Brand")
        XCTAssertEqual(scale.titleMedium.fontName, "Plain")
        XCTAssertEqual(scale.labelSmall.fontName, "Plain")
        XCTAssertEqual(ExpressiveTypography().fontName("Only").headlineLarge.fontName, "Only")
    }

    // MARK: - Colours

    func testContentColourIsTheContainersPair() {
        let colors = ExpressiveColors.baselineLight
        XCTAssertEqual(colors.contentColor(for: colors.primary), colors.onPrimary)
        XCTAssertEqual(colors.contentColor(for: colors.errorContainer), colors.onErrorContainer)
        XCTAssertEqual(colors.contentColor(for: colors.surfaceContainerHigh), colors.onSurface)
        XCTAssertNil(colors.contentColor(for: Color(hex: 0x123456)))
    }

    /// The fixed roles are the ones that do not change with the scheme.
    func testFixedRolesAreFixed() {
        let roles: [KeyPath<ExpressiveColors, Color>] = [
            \.primaryFixed, \.primaryFixedDim, \.onPrimaryFixed, \.onPrimaryFixedVariant,
            \.secondaryFixed, \.secondaryFixedDim, \.onSecondaryFixed, \.onSecondaryFixedVariant,
            \.tertiaryFixed, \.tertiaryFixedDim, \.onTertiaryFixed, \.onTertiaryFixedVariant, \.scrim,
        ]
        for role in roles {
            XCTAssertEqual(ExpressiveColors.baselineLight[keyPath: role], ExpressiveColors.baselineDark[keyPath: role])
        }
    }

    func testTheTintIsTheAccentUnlessGiven() {
        let colors = ExpressiveColors(
            primary: .green, onPrimary: .white, onPrimaryContainer: .black,
            surfaceContainerHighest: .gray, outline: .gray
        )
        XCTAssertEqual(colors.surfaceTint, .green)
        XCTAssertEqual(colors.error, ExpressiveColors.baselineLight.error)
    }

    // MARK: - Helpers

    private func size<V: View>(of view: V) throws -> CGSize {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 3
        let image = try XCTUnwrap(renderer.cgImage)
        return CGSize(width: CGFloat(image.width) / 3, height: CGFloat(image.height) / 3)
    }

    private func gray<V: View>(of view: V, x: Int, y: Int) throws -> UInt8 {
        let image = try XCTUnwrap(ImageRenderer(content: view).cgImage)
        var pixels = [UInt8](repeating: 0, count: image.width * image.height)
        let context = try XCTUnwrap(
            CGContext(
                data: &pixels, width: image.width, height: image.height, bitsPerComponent: 8,
                bytesPerRow: image.width, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0
            )
        )
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return pixels[y * image.width + x]
    }
}
