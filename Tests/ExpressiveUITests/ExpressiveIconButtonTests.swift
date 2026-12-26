import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveIconButtonTests: XCTestCase {
    typealias Size = ExpressiveIconButtonStyle.Size
    typealias Variant = ExpressiveIconButtonStyle.Variant

    private let theme = ExpressiveColors.baselineLight

    // MARK: - Size

    /// `IconButtonDefaults.smallContainerSize(widthOption)` and its siblings.
    func testTheThreeWidthsOfTheFiveSizes() {
        XCTAssertEqual(Size.allCases.map { $0.iconButtonWidth(.narrow) }, [28, 32, 48, 64, 104])
        XCTAssertEqual(Size.allCases.map { $0.iconButtonWidth(.uniform) }, [32, 40, 56, 96, 136])
        XCTAssertEqual(Size.allCases.map { $0.iconButtonWidth(.wide) }, [40, 52, 72, 128, 184])
    }

    func testAUniformButtonIsAsWideAsItIsTall() {
        for size in Size.allCases {
            XCTAssertEqual(size.iconButtonWidth(.uniform), size.height)
        }
    }

    /// A small button has 48 to itself both ways. A wide one only needs it vertically.
    func testASmallButtonKeepsRoomForAFinger() {
        func size(_ width: ExpressiveIconButtonStyle.Width, _ size: Size) -> CGSize {
            laidOut(
                Button("Add", systemImage: "plus") {}.buttonStyle(.expressiveIcon(.filled, size: size, width: width))
            )
        }
        XCTAssertEqual(size(.uniform, .extraSmall), CGSize(width: 48, height: 48))
        XCTAssertEqual(size(.wide, .small), CGSize(width: 52, height: 48))
        XCTAssertEqual(size(.narrow, .extraLarge), CGSize(width: 104, height: 136))
    }

    func testItNeverSaysItIsSmallerThanItIs() {
        XCTAssertEqual(
            laidOut(
                Button("Add", systemImage: "plus") {}.buttonStyle(.expressiveIcon(.filled, size: .large)),
                offered: ProposedViewSize(width: 60, height: 30)
            ),
            CGSize(width: 96, height: 96)
        )
    }

    /// Only the icon is drawn, so a title of any length changes nothing.
    func testTheTitleTakesNoRoom() {
        let short = laidOut(Button("Add", systemImage: "plus") {}.buttonStyle(.expressiveIcon))
        let long = laidOut(Button("Add everything to the list", systemImage: "plus") {}.buttonStyle(.expressiveIcon))
        XCTAssertEqual(short, long)
    }

    // MARK: - Colours

    private func palette(
        _ variant: Variant, enabled: Bool = true, _ colors: ExpressiveButtonColors = ExpressiveButtonColors()
    ) -> ExpressiveButtonPalette {
        variant.palette(in: theme, surrounding: .orange, isEnabled: enabled, overriding: colors)
    }

    private func toggle(
        _ variant: Variant, on: Bool, enabled: Bool = true,
        _ colors: ExpressiveToggleButtonColors = ExpressiveToggleButtonColors()
    ) -> ExpressiveButtonPalette {
        variant.togglePalette(in: theme, surrounding: .orange, isEnabled: enabled, isOn: on, overriding: colors)
    }

    /// `LocalContentColor`, which `iconButtonColors` and `outlinedIconButtonBorder` both read.
    func testAButtonWithoutAContainerTakesTheColourAroundIt() {
        XCTAssertEqual(palette(.standard), ExpressiveButtonPalette(container: .clear, content: .orange))
        XCTAssertEqual(palette(.outlined), ExpressiveButtonPalette(container: .clear, content: .orange, border: .orange))
        let faded = Color.orange.opacity(0.38)
        XCTAssertEqual(
            palette(.outlined, enabled: false),
            ExpressiveButtonPalette(container: .clear, content: faded, border: faded)
        )
        XCTAssertEqual(palette(.filled).content, theme.onPrimary)
    }

    func testTheColourAroundItIsThePagesUntilSomethingSaysOtherwise() {
        var values = EnvironmentValues()
        values.expressiveColors = theme
        XCTAssertEqual(values.expressiveContentColor, theme.onSurface)
        values.expressiveContentColor = .orange
        XCTAssertEqual(values.expressiveContentColor, .orange)
    }

    /// `contentColorFor(containerColor)`: say `error` and the icon is `onError` by itself.
    func testAContainerOfYourOwnBringsItsContentColour() {
        XCTAssertEqual(palette(.filled, ExpressiveButtonColors(container: theme.error)).content, theme.onError)
        XCTAssertEqual(palette(.filled, ExpressiveButtonColors(container: .mint)).content, .orange)
        XCTAssertEqual(palette(.filled, ExpressiveButtonColors(container: theme.error, content: .mint)).content, .mint)
        // Not on a button that has no container by default: `iconButtonColors` stays with the page's.
        for variant in [Variant.standard, .outlined] {
            XCTAssertEqual(palette(variant, ExpressiveButtonColors(container: theme.error)).content, .orange)
        }
    }

    /// Which of the toggles ask `contentColorFor`, off and on, is each one's own `Defaults` function.
    func testAToggleFollowsItsContainerWhereComposeDoes() {
        let colors = ExpressiveToggleButtonColors(container: theme.error, checkedContainer: theme.tertiary)
        XCTAssertEqual(toggle(.tonal, on: false, colors).content, theme.onError)
        for variant in [Variant.standard, .filled, .outlined] {
            XCTAssertEqual(toggle(variant, on: false, colors).content, theme.onSurfaceVariant)
        }
        XCTAssertEqual(toggle(.standard, on: true, colors).content, theme.primary)
        for variant in [Variant.filled, .tonal, .outlined] {
            XCTAssertEqual(toggle(variant, on: true, colors).content, theme.onTertiary)
        }
    }

    func testADisabledIconFadesTheColourItHad() {
        let colors = ExpressiveButtonColors(content: .mint)
        XCTAssertEqual(palette(.standard, enabled: false, colors).content, Color.mint.opacity(0.38))
        // One with a container goes to the theme's disabled pair instead.
        XCTAssertEqual(palette(.filled, enabled: false, colors).content, theme.onSurface.opacity(0.38))
    }

    func testAToggleIsVibrantByDefault() {
        XCTAssertEqual(toggle(.standard, on: false).content, theme.onSurfaceVariant)
        XCTAssertEqual(toggle(.standard, on: true), ExpressiveButtonPalette(container: .clear, content: theme.primary))
        XCTAssertEqual(
            toggle(.outlined, on: false),
            ExpressiveButtonPalette(container: .clear, content: theme.onSurfaceVariant, border: theme.outlineVariant)
        )
        XCTAssertEqual(
            toggle(.outlined, on: true),
            ExpressiveButtonPalette(container: theme.inverseSurface, content: theme.inverseOnSurface)
        )
    }

    func testADisabledOutlinedToggleHasNoContainerOnOrOff() {
        XCTAssertEqual(toggle(.outlined, on: true, enabled: false).container, .clear)
        XCTAssertNil(toggle(.outlined, on: true, enabled: false).border)
        XCTAssertEqual(toggle(.outlined, on: false, enabled: false).border, theme.outlineVariant.opacity(0.38))
        XCTAssertEqual(toggle(.filled, on: true, enabled: false).container, theme.onSurface.opacity(0.1))
    }
}
