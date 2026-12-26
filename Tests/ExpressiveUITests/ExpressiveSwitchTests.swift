import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveSwitchTests: XCTestCase {
    private typealias Geometry = ExpressiveSwitchGeometry

    private func trailing(_ geometry: Geometry) -> CGFloat {
        Geometry.track.width - geometry.leading - geometry.size
    }

    // MARK: Geometry

    func testAnEmptyThumbIsSmallWhileOff() {
        let off = Geometry(isOn: false, isPressed: false, hasContent: false)
        XCTAssertEqual(off.size, 16)
        XCTAssertEqual(off.leading, 8)
    }

    /// The icon needs the room, so the thumb with one does not change size between the two states.
    func testAThumbWithAnIconIsAsLargeOffAsOn() {
        let off = Geometry(isOn: false, isPressed: false, hasContent: true)
        let on = Geometry(isOn: true, isPressed: false, hasContent: true)
        XCTAssertEqual(off.size, 24)
        XCTAssertEqual(off.size, on.size)
        XCTAssertEqual(off.leading, trailing(on), "the same gap at either end")
        XCTAssertEqual(on, Geometry(isOn: true, isPressed: false, hasContent: false))
    }

    /// Pressed, it touches the inside of the outline at the end it is resting at.
    func testAPressGrowsTheThumbToTheOutline() {
        for hasContent in [false, true] {
            let off = Geometry(isOn: false, isPressed: true, hasContent: hasContent)
            let on = Geometry(isOn: true, isPressed: true, hasContent: hasContent)
            XCTAssertEqual(off.size, 28)
            XCTAssertEqual(on.size, 28)
            XCTAssertEqual(off.leading, Geometry.outlineWidth)
            XCTAssertEqual(trailing(on), Geometry.outlineWidth)
        }
    }

    // MARK: Colours

    private let theme = ExpressiveColors.baselineLight

    private func tints(
        isOn: Bool, isEnabled: Bool, custom: ExpressiveSwitchColors = ExpressiveSwitchColors()
    ) -> ExpressiveSwitchTints {
        ExpressiveSwitchTints(isOn: isOn, isEnabled: isEnabled, custom: custom, theme: theme)
    }

    func testEnabledColoursAreTheTokens() {
        let on = tints(isOn: true, isEnabled: true)
        XCTAssertEqual(on.track.color, theme.primary)
        XCTAssertEqual(on.thumb.color, theme.onPrimary)
        XCTAssertEqual(on.icon.color, theme.onPrimaryContainer)
        XCTAssertEqual(on.border.color, .clear)

        let off = tints(isOn: false, isEnabled: true)
        XCTAssertEqual(off.track.color, theme.surfaceContainerHighest)
        XCTAssertEqual(off.thumb.color, theme.outline)
        XCTAssertEqual(off.border.color, theme.outline)
        XCTAssertEqual(off.icon.color, theme.surfaceContainerHighest)
    }

    /// Every translucent colour of a disabled switch is laid over `surface`, so that the thumb hides
    /// the track. The thumb while on is `surface` already.
    func testDisabledColoursAreOpaque() {
        for isOn in [true, false] {
            let disabled = tints(isOn: isOn, isEnabled: false)
            XCTAssertEqual(disabled.track.backing, theme.surface)
            XCTAssertEqual(disabled.icon.backing, theme.surface)
        }
        XCTAssertEqual(tints(isOn: false, isEnabled: false).thumb.backing, theme.surface)
        XCTAssertEqual(tints(isOn: true, isEnabled: false).thumb, .init(color: theme.surface))
        XCTAssertEqual(tints(isOn: false, isEnabled: false).track.color, theme.surfaceContainerHighest.opacity(0.12))
        XCTAssertEqual(tints(isOn: true, isEnabled: false).track.color, theme.onSurface.opacity(0.12))
    }

    /// A colour of your own is drawn as it is, and only in the state it was given for.
    func testAnOverrideReplacesOneColourOfOneState() {
        let custom = ExpressiveSwitchColors(checkedTrack: .green, disabledUncheckedThumb: .red)
        XCTAssertEqual(tints(isOn: true, isEnabled: true, custom: custom).track.color, .green)
        XCTAssertEqual(tints(isOn: false, isEnabled: false, custom: custom).thumb, .init(color: .red))
        XCTAssertEqual(tints(isOn: false, isEnabled: true, custom: custom), tints(isOn: false, isEnabled: true))
        XCTAssertEqual(tints(isOn: true, isEnabled: false, custom: custom), tints(isOn: true, isEnabled: false))
    }

    // MARK: Layout

    @MainActor
    private func size(_ view: some View, in width: CGFloat? = nil) -> CGSize? {
        let renderer = ImageRenderer(content: view)
        renderer.proposedSize = ProposedViewSize(width: width, height: nil)
        return renderer.cgImage.map { CGSize(width: $0.width, height: $0.height) }
    }

    @MainActor
    func testTheTouchTargetIsPartOfTheLayout() {
        let toggle = Toggle(isOn: .constant(true)) { EmptyView() }.fixedSize()
        XCTAssertEqual(size(toggle.toggleStyle(.expressive)), CGSize(width: 52, height: 48))
        XCTAssertEqual(size(toggle.toggleStyle(.expressive(isInteractive: false))), CGSize(width: 52, height: 32))
    }

    /// Not the spacer either: the platform's own is no wider than its switch then.
    @MainActor
    func testAHiddenLabelTakesNoRoom() throws {
        guard #available(iOS 18.0, macOS 15.0, *) else { throw XCTSkip("a style is not told before this") }
        let toggle = Toggle("Reminders", isOn: .constant(true))
        XCTAssertEqual(size(toggle.toggleStyle(.expressive), in: 300), CGSize(width: 300, height: 48))
        XCTAssertEqual(size(toggle.toggleStyle(.expressive).labelsHidden(), in: 300), CGSize(width: 52, height: 48))
        XCTAssertEqual(
            size(toggle.toggleStyle(.expressiveCheckbox).labelsHidden(), in: 300), CGSize(width: 48, height: 48)
        )
    }
}
