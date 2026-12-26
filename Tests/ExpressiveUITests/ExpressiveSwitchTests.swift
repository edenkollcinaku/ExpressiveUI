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

    // MARK: What is in the thumb

    #if os(macOS)
    /// How wide the thumb of an off switch is, going by its colour along the middle of the switch.
    @MainActor
    private func thumb(_ style: ExpressiveSwitchStyle, isOn: Bool = false) throws -> CGFloat {
        let toggle = Toggle(isOn: .constant(isOn)) { EmptyView() }.fixedSize().toggleStyle(style)
        let renderer = ImageRenderer(content: toggle.environment(\.colorScheme, .light))
        renderer.scale = 4
        let picture = NSBitmapImageRep(cgImage: try XCTUnwrap(renderer.cgImage))
        let red = (0..<picture.pixelsWide).filter { x in
            // Beside the content, which is 12 at the most.
            let colour = picture.colorAt(x: x, y: picture.pixelsHigh / 2)
            return (colour?.redComponent ?? 0) - (colour?.greenComponent ?? 0) > 0.5
        }
        return CGFloat((red.last ?? 0) - (red.first ?? 0) + 1) / 4
    }

    /// A view with nothing in it.
    private struct Sometimes: View {
        let isThere: Bool
        var body: some View { if isThere { Color.blue.frame(width: 4, height: 4) } }
    }

    private static let red = ExpressiveSwitchColors(uncheckedThumb: Color(red: 1, green: 0, blue: 0))

    /// `ThumbNode` measures what is in the thumb, and what is not there measures nothing.
    @MainActor
    func testContentThatTurnsOutEmptyIsNone() throws {
        for isThere in [false, true] {
            let size: CGFloat = isThere ? 24 : 16
            let icon = Color.blue.frame(width: 4, height: 4)
            XCTAssertEqual(try thumb(.expressive(colors: Self.red) { icon } unchecked: { if isThere { icon } }), size, accuracy: 0.5)
            XCTAssertEqual(try thumb(.expressive(colors: Self.red) { icon } unchecked: { Sometimes(isThere: isThere) }), size, accuracy: 0.5)
            XCTAssertEqual(
                try thumb(ExpressiveSwitchStyle(colors: Self.red) { icon } unchecked: { if isThere { icon } else { EmptyView() } }),
                size, accuracy: 0.5
            )
        }
        XCTAssertEqual(try thumb(.expressive(colors: Self.red) { Text("A") }), 16, accuracy: 0.5)
        XCTAssertEqual(try thumb(.expressive(uncheckedSystemImage: "xmark", colors: Self.red)), 24, accuracy: 0.5)
    }

    /// The thumb springs when its content comes or goes, as it does when the switch is flipped.
    @MainActor
    func testTheThumbSpringsAsItsContentComesAndGoes() throws {
        final class Model: ObservableObject {
            @Published var hasIcon = false
            @Published var isOn = false
        }
        struct Host: View {
            @ObservedObject var model: Model

            var body: some View {
                Toggle(isOn: $model.isOn) { EmptyView() }
                    .toggleStyle(.expressive(colors: .init(
                        checkedThumb: Color(red: 1, green: 0, blue: 0), uncheckedThumb: Color(red: 1, green: 0, blue: 0)
                    )) { EmptyView() } unchecked: { if model.hasIcon { Color.clear } })
                    .fixedSize()
                    .environment(\.colorScheme, .light)
                    .expressiveMotion(.slow)
            }
        }
        let model = Model()
        let window = offscreenWindow(Host(model: model), size: CGSize(width: 100, height: 100))
        defer { window.close() }
        /// Where the thumb begins and ends.
        func thumb() throws -> (CGFloat, CGFloat) {
            let points = try stride(from: CGFloat(24), to: 76, by: 0.5).filter { x in
                let colour = try colour(at: CGRect(x: x, y: 50, width: 0, height: 0), in: window)
                return colour.redComponent - colour.greenComponent > 0.5
            }
            return (try XCTUnwrap(points.first) - 24, try XCTUnwrap(points.last) - 24)
        }
        XCTAssertEqual(try thumb().1 - thumb().0, 16, accuracy: 1)
        model.hasIcon = true
        settle(0.5)
        XCTAssertEqual(try thumb().1 - thumb().0, 18, accuracy: 1.5, "it did not spring")
        model.isOn = true
        settle(0.5)
        XCTAssertGreaterThan(try thumb().0, 6)
        XCTAssertLessThan(try thumb().0, 20, "it is at the other end already")
    }
    #endif

    /// Every way to fill the thumb behind the leading dot.
    @MainActor
    func testTheCallSitesCompile() {
        let isThere = false
        let toggle = Toggle("Reminders", isOn: .constant(true))
        _ = toggle.toggleStyle(.expressive { if isThere { Text("A") } })
        _ = toggle.toggleStyle(.expressive { if isThere { Text("A") } } unchecked: { if isThere { Text("B") } })
        _ = toggle.toggleStyle(.expressive { Text("A") } unchecked: { if isThere { Text("B") } })
        _ = toggle.toggleStyle(.expressive(isInteractive: false) { if isThere { Text("A") } } unchecked: { Text("B") })
        _ = toggle.toggleStyle(.expressive { if isThere { Text("A") } else { Image(systemName: "moon") } })
        _ = toggle.toggleStyle(.expressive {
            Text("A")
            switch isThere {
            case true: Text("B")
            case false: EmptyView()
            }
        })
        _ = toggle.toggleStyle(ExpressiveSwitchStyle { if isThere { Text("A") } } unchecked: { if isThere { Text("B") } })
    }
}
