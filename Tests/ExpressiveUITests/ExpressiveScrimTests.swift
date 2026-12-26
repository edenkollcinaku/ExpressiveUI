import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveScrimTests: XCTestCase {
    @MainActor
    private func colour(_ scrim: ExpressiveScrim) throws -> UInt32 {
        try Shot(
            scrim.frame(width: 40, height: 40).background(Color.white)
                .environment(\.expressiveColors, .baseline(for: .light))
        ).colour(x: 20, y: 20)
    }

    /// `ScrimTokens.ContainerOpacity` is 0.32.
    @MainActor
    func testItIsScrimAt32Percent() throws {
        XCTAssertEqual(Double(try colour(ExpressiveScrim()) & 0xFF), 255 * 0.68, accuracy: 1)
        XCTAssertEqual(try colour(ExpressiveScrim(isVisible: true)), try colour(ExpressiveScrim()))
        XCTAssertEqual(try colour(ExpressiveScrim(isVisible: false)), 0xFFFFFF)
        XCTAssertEqual(try colour(ExpressiveScrim(color: Color(.sRGB, red: 1, green: 0, blue: 0))), 0xFF0000)
    }

    /// `coerceIn(0f, 1f)`. A spring goes past both ends.
    @MainActor
    func testItIsNoDarkerThanItsColourAndNoLighterThanNothing() throws {
        XCTAssertEqual(try colour(ExpressiveScrim(opacity: 1.4)), try colour(ExpressiveScrim()))
        for opacity in [-0.2, 0, Double.nan] {
            XCTAssertEqual(try colour(ExpressiveScrim(opacity: opacity)), 0xFFFFFF)
        }
        XCTAssertEqual(Double(try colour(ExpressiveScrim(opacity: 0.5)) & 0xFF), 255 * 0.84, accuracy: 1)
    }
}

#if os(macOS)
@MainActor
final class ExpressiveScrimLiveTests: XCTestCase {
    private final class Taps {
        var scrim = 0
        var page = 0
    }

    private func click(y: CGFloat = 100, _ scrim: (Taps) -> ExpressiveScrim) -> Taps {
        let taps = Taps()
        let window = offscreenWindow(
            ZStack {
                Button { taps.page += 1 } label: { Color.white }.buttonStyle(.plain)
                scrim(taps)
            }
            .safeAreaInset(edge: .top, spacing: 0) { Color.clear.frame(height: 40).allowsHitTesting(false) },
            size: CGSize(width: 200, height: 200)
        )
        defer { window.close() }
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            window.sendEvent(
                NSEvent.mouseEvent(
                    with: type, location: CGPoint(x: 100, y: 200 - y), modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 0, clickCount: 1, pressure: 1
                )!
            )
            settle(0.05)
        }
        return taps
    }

    func testATapOnItIsItsOwn() {
        let taps = click { taps in ExpressiveScrim("Close", isVisible: true) { taps.scrim += 1 } }
        XCTAssertEqual(taps.scrim, 1)
        XCTAssertEqual(taps.page, 0)
    }

    /// The scrim is dark there too, and Compose's fills the window.
    func testATapInTheSafeAreaIsOnItAsWell() {
        XCTAssertEqual(click(y: 15) { taps in ExpressiveScrim("Close", isVisible: true) { taps.scrim += 1 } }.scrim, 1)
    }

    func testVoiceOverFindsItInTheSafeAreaAsWell() {
        let found = spokenElements(
            in: ExpressiveScrim("Close", isVisible: true) {}
                .safeAreaInset(edge: .top, spacing: 0) { Color.clear.frame(height: 40) }
        )
        XCTAssertEqual(found.first?.size, CGSize(width: 402, height: 874))
    }

    /// `onClick` is `{}` unless it is said to be something else.
    func testOneThatIsToldNothingKeepsTouchesFromThePage() {
        XCTAssertEqual(click { _ in ExpressiveScrim(isVisible: true) }.page, 0)
        XCTAssertEqual(click { _ in ExpressiveScrim() }.page, 0)
    }

    /// Compose adds no `pointerInput` when `onClick` is null.
    func testWithoutAnActionItLetsTouchesThrough() {
        XCTAssertEqual(click { _ in ExpressiveScrim("Close", isVisible: true, action: nil) }.page, 1)
        let hidden = click { taps in ExpressiveScrim("Close", isVisible: false) { taps.scrim += 1 } }
        XCTAssertEqual(hidden.scrim, 0)
        XCTAssertEqual(hidden.page, 1)
    }

    func testVoiceOverPressesItByName() {
        let taps = Taps()
        XCTAssertTrue(pressWithVoiceOver("Close", in: ExpressiveScrim("Close", isVisible: true) { taps.scrim += 1 }))
        XCTAssertEqual(taps.scrim, 1)
    }

    /// And finds it after everything else, wherever it is drawn. `traversalIndex`.
    func testVoiceOverFindsItLast() {
        let found = spokenElements(
            in: ZStack {
                Button("Inside") {}
                ExpressiveScrim("Close", isVisible: true) {}
            }
        )
        XCTAssertEqual(found.compactMap(\.label), ["Inside", "Close"])
    }

    func testVoiceOverDoesNotFindOneThatDoesNothingOrHasNoName() {
        XCTAssertTrue(spokenElements(in: ExpressiveScrim("Close", isVisible: true, action: nil)).isEmpty)
        XCTAssertTrue(spokenElements(in: ExpressiveScrim("Close", isVisible: false) {}).isEmpty)
        XCTAssertTrue(spokenElements(in: ExpressiveScrim(isVisible: true) {}).isEmpty)
    }
}
#endif
