import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveCardTests: XCTestCase {
    private let theme = ExpressiveColors.baselineLight

    func testAnOverriddenContainerBringsItsOwnContentColour() {
        let role = ExpressiveCardVariant.filled.paint(
            ExpressiveCardColors(container: theme.primary), theme: theme, surrounding: .orange, isEnabled: true
        )
        XCTAssertEqual(role.content, theme.onPrimary)
        // Not a role, so there is nothing to look up. Compose falls back on `LocalContentColor`.
        let own = ExpressiveCardVariant.filled.paint(
            ExpressiveCardColors(container: .green), theme: theme, surrounding: .orange, isEnabled: true
        )
        XCTAssertEqual(own.content, .orange)
    }

    /// `disabledContentColor = contentColor.copy(DisabledAlpha)`, while the disabled container stays
    /// the theme's whatever the enabled one is.
    func testDisabledFollowsTheContentButNotTheContainer() {
        let paint = ExpressiveCardVariant.filled.paint(
            ExpressiveCardColors(container: theme.primary), theme: theme, surrounding: .orange, isEnabled: false
        )
        XCTAssertEqual(paint.content, theme.onPrimary.opacity(0.38))
        XCTAssertEqual(paint.container, [theme.surfaceContainerHighest, theme.surfaceVariant.opacity(0.38)])
    }

    func testOnlyTheOutlinedCardHasAnOutlineUntilOneIsAskedFor() {
        func outline(_ variant: ExpressiveCardVariant, _ colors: ExpressiveCardColors, _ isEnabled: Bool) -> [Color] {
            variant.paint(colors, theme: theme, surrounding: .orange, isEnabled: isEnabled).outline
        }
        XCTAssertEqual(outline(.outlined, .init(), true), [theme.outlineVariant])
        XCTAssertEqual(outline(.filled, .init(), true), [])
        XCTAssertEqual(outline(.elevated, .init(), false), [])
        XCTAssertEqual(outline(.filled, .init(outline: .red), true), [.red])
        XCTAssertEqual(outline(.filled, .init(outline: .red), false).count, 2)
    }

    /// What the phone draws, read off a screenshot of it.
    func testDisabledColoursAreTheOnesAPhoneShows() throws {
        func drawn(_ variant: ExpressiveCardVariant) throws -> Shot {
            try Shot(
                ExpressiveCard(variant, action: {}) { Color.clear.frame(width: 100, height: 60) }
                    .disabled(true)
                    .padding(10)
                    .background(theme.surface)
                    .environment(\.colorScheme, .light)
            )
        }
        XCTAssertEqual(try drawn(.filled).colour(x: 60, y: 40), 0xE6E0EA)
        XCTAssertEqual(try drawn(.elevated).colour(x: 60, y: 40), 0xFEF7FF)
        XCTAssertEqual(try drawn(.outlined).colour(x: 60, y: 40), 0xFEF7FF)
    }

    /// A card is as big as what is in it, except that one with an action takes up 48pt.
    func testSize() throws {
        func height(action: (() -> Void)?) throws -> CGFloat {
            let shot = try Shot(ExpressiveCard(action: action) { Color.clear.frame(width: 20, height: 20) })
            return CGFloat(shot.height) / 3
        }
        XCTAssertEqual(try height(action: nil), 20)
        XCTAssertEqual(try height(action: {}), 48)
    }

    /// A card taller than the room it is offered pushes its neighbours away, clickable or not.
    func testItDoesNotOverlapItsNeighboursWhenThereIsTooLittleRoom() throws {
        for action in [nil, {}] as [(() -> Void)?] {
            let stack = VStack(spacing: 0) {
                Color.black.frame(height: 10)
                ExpressiveCard(action: action) { Color.red.frame(width: 50, height: 96) }
                Color.black.frame(height: 10)
            }
            let shot = try Shot(stack.frame(width: 50, height: 60).padding(40).background(Color.white))
            let black = try XCTUnwrap(shot.extent(alongX: false) { $0 < 0x202020 })
            XCTAssertEqual(black.1 - black.0, 116)
        }
    }

    /// What is in a card is told the colour that is legible there, and not only painted with it: an
    /// icon button asks for it.
    func testControlsInACardLearnItsContentColour() throws {
        for isEnabled in [true, false] {
            let card = ExpressiveCard(colors: .init(container: .white, content: .black, disabledContainer: .white), action: {}) {
                ContentColourProbe().frame(width: 60, height: 60)
            }
            let shot = try Shot(card.disabled(!isEnabled))
            XCTAssertEqual(shot.darkness(x: 30, y: 30), isEnabled ? 255 : 97, accuracy: 1)
        }
    }

    func testContentIsStackedFromTheTopLeadingCorner() throws {
        let card = ExpressiveCard {
            Color.black.frame(width: 60, height: 20)
            Color.red.frame(width: 30, height: 20)
        }
        let shot = try Shot(card)
        XCTAssertEqual(shot.colour(x: 30, y: 10), 0x000000)
        XCTAssertNotEqual(shot.colour(x: 15, y: 30), 0x000000)
        XCTAssertNotEqual(shot.colour(x: 15, y: 30), shot.colour(x: 45, y: 30))
    }
}

private struct ContentColourProbe: View {
    @Environment(\.expressiveContentColor) private var color
    var body: some View { color }
}
