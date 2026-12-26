import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveButtonTests: XCTestCase {
    typealias Size = ExpressiveButtonStyle.Size
    typealias Variant = ExpressiveButtonStyle.Variant

    private let theme = ExpressiveColors.baselineLight
    private let corners = ExpressiveCornerScale()

    // MARK: - Shapes

    /// `ButtonDefaults.shapesFor`: a pill at rest, and the size's own corner while it is held.
    func testARoundButtonSquaresUpWhilePressed() {
        for (size, pressed) in zip(Size.allCases, [8, 8, 12, 16, 16] as [CGFloat]) {
            let resting = ExpressiveButtonShape.round.corners(for: size, isPressed: false, in: corners)
            XCTAssertEqual(radius(of: resting, at: size), size.height / 2)
            let held = ExpressiveButtonShape.round.corners(for: size, isPressed: true, in: corners)
            XCTAssertEqual(radius(of: held, at: size), pressed)
        }
    }

    func testASquareButtonIsSquarerStillWhilePressed() {
        for (size, square) in zip(Size.allCases, [12, 12, 16, 28, 28] as [CGFloat]) {
            let resting = ExpressiveButtonShape.square.corners(for: size, isPressed: false, in: corners)
            XCTAssertEqual(radius(of: resting, at: size), square)
            let held = ExpressiveButtonShape.square.corners(for: size, isPressed: true, in: corners)
            XCTAssertLessThan(radius(of: held, at: size), square)
        }
    }

    /// `toggleableShapes`: being on is a change of shape as well as of colour, and a press wins.
    func testAToggleChangesToTheOtherShape() {
        func radius(_ shape: ExpressiveButtonShape, on: Bool, pressed: Bool = false) -> CGFloat {
            self.radius(of: shape.corners(for: .medium, isPressed: pressed, isOn: on, in: corners), at: .medium)
        }
        XCTAssertEqual(radius(.round, on: false), 28)
        XCTAssertEqual(radius(.round, on: true), 16)
        XCTAssertEqual(radius(.square, on: false), 16)
        XCTAssertEqual(radius(.square, on: true), 28)
        XCTAssertEqual(radius(.round, on: true, pressed: true), 12)
        XCTAssertEqual(radius(.square, on: true, pressed: true), 12)
    }

    /// Six lines of label, which the largest text sizes can make of a few words, stay inside a round button.
    func testARoundButtonStaysAroundItsLabel() {
        for size in ExpressiveButtonStyle.Size.allCases {
            let shape = ExpressiveButtonShape.round.corners(for: size, isPressed: false, in: corners)
            XCTAssertEqual(shape.radii(in: CGSize(width: 600, height: size.height)).topLeading, size.height / 2)
            let tall = shape.path(in: CGRect(x: 0, y: 0, width: 600, height: size.height * 6))
            // Half a point in, because `contains` takes an arc for a few straight lines.
            let label = CGPoint(x: size.contentPadding.leading + 0.5, y: size.contentPadding.top + 0.5)
            XCTAssertTrue(tall.contains(label), "\(size)")
        }
    }

    func testCustomCornersFallBackToTheSizes() {
        let mine = ExpressiveCornerShape(leading: .full, trailing: 4)
        let shape = ExpressiveButtonShape.custom(mine)
        XCTAssertEqual(shape.corners(for: .small, isPressed: false, in: corners), mine)
        XCTAssertEqual(shape.corners(for: .small, isPressed: true, in: corners), ExpressiveCornerShape(8))
        XCTAssertEqual(shape.corners(for: .small, isPressed: false, isOn: true, in: corners), ExpressiveCornerShape(12))
        let still = ExpressiveButtonShape.custom(mine, pressed: mine, checked: mine)
        for (isPressed, isOn) in [(true, false), (false, true), (true, true)] {
            XCTAssertEqual(still.corners(for: .small, isPressed: isPressed, isOn: isOn, in: corners), mine)
        }
    }

    /// The corners are roles, so a theme with other ones reaches the buttons.
    func testTheCornersComeFromTheTheme() {
        let shape = ExpressiveButtonShape.round
            .corners(for: .small, isPressed: true, in: ExpressiveCornerScale(small: 3))
        XCTAssertEqual(radius(of: shape, at: .small), 3)
    }

    // MARK: - Colours

    func testOnlyAnOutlinedButtonHasABorder() {
        for variant in [Variant.filled, .elevated, .tonal, .text] {
            for isEnabled in [true, false] {
                XCTAssertNil(variant.palette(in: theme, isEnabled: isEnabled).border)
            }
        }
        XCTAssertEqual(Variant.outlined.palette(in: theme, isEnabled: true).border, theme.outlineVariant)
        XCTAssertEqual(Variant.outlined.palette(in: theme, isEnabled: false).border, theme.outlineVariant.opacity(0.1))
    }

    /// `FilledTonalButtonTokens` kept the older disabled pair when the others were redrawn.
    func testADisabledTonalButtonIsDarkerThanTheOthers() {
        XCTAssertEqual(
            Variant.tonal.palette(in: theme, isEnabled: false),
            ExpressiveButtonPalette(container: theme.onSurface.opacity(0.12), content: theme.onSurface.opacity(0.38))
        )
        for variant in [Variant.filled, .elevated] {
            XCTAssertEqual(
                variant.palette(in: theme, isEnabled: false),
                ExpressiveButtonPalette(
                    container: theme.onSurface.opacity(0.1), content: theme.onSurfaceVariant.opacity(0.38)
                )
            )
        }
    }

    func testAnOverrideReplacesItsOwnStateOnly() {
        let colors = ExpressiveButtonColors(container: .red, content: .white, disabledContainer: .gray)
        let on = Variant.filled.palette(in: theme, isEnabled: true, overriding: colors)
        XCTAssertEqual(on, ExpressiveButtonPalette(container: .red, content: .white))
        let off = Variant.filled.palette(in: theme, isEnabled: false, overriding: colors)
        XCTAssertEqual(off.container, .gray)
        XCTAssertEqual(off.content, theme.onSurfaceVariant.opacity(0.38))
    }

    func testABorderColourGivesAnyButtonABorder() {
        let colors = ExpressiveButtonColors(border: .red)
        XCTAssertEqual(Variant.filled.palette(in: theme, isEnabled: true, overriding: colors).border, .red)
        XCTAssertEqual(
            Variant.filled.palette(in: theme, isEnabled: false, overriding: colors).border, Color.red.opacity(0.1)
        )
    }

    // MARK: - Elevation

    /// `ButtonElevation`: a finger down puts a hovered button back where it rests, and lifting it under
    /// a resting pointer raises it again.
    func testThePointerRaisesAButtonAndAPressLowersIt() throws {
        for (variant, resting, hovered) in [
            (Variant.filled, ExpressiveElevation.level0, ExpressiveElevation.level1),
            (.tonal, .level0, .level1),
            (.elevated, .level1, .level2),
        ] {
            let elevation = try XCTUnwrap(variant.elevation)
            var interactions = ExpressiveInteractions()
            var level: ExpressiveElevation { elevation.level(for: interactions.latest, isEnabled: true) }
            XCTAssertEqual(level, resting)
            interactions.set(.focus, true)
            XCTAssertEqual(level, resting)
            interactions.set(.hover, true)
            XCTAssertEqual(level, hovered)
            XCTAssertEqual(elevation.level(for: interactions.latest, isEnabled: false), .level0)
            interactions.set(.press, true)
            XCTAssertEqual(level, resting)
            interactions.set(.press, false)
            XCTAssertEqual(level, hovered)
        }
        XCTAssertNil(Variant.outlined.elevation)
        XCTAssertNil(Variant.text.elevation)
    }

    /// The toggle buttons read the same tokens.
    func testAToggleStandsAsHighAsItsButton() {
        XCTAssertEqual(ExpressiveToggleButtonStyle.Variant.filled.elevation, Variant.filled.elevation)
        XCTAssertEqual(ExpressiveToggleButtonStyle.Variant.tonal.elevation, Variant.tonal.elevation)
        XCTAssertEqual(ExpressiveToggleButtonStyle.Variant.elevated.elevation, Variant.elevated.elevation)
        XCTAssertNil(ExpressiveToggleButtonStyle.Variant.outlined.elevation)
    }

    // MARK: - Size

    /// The container's height is a floor, and below 48 the button keeps the room around it that
    /// `minimumInteractiveComponentSize` reserves.
    func testEachSizeIsAsTallAsItsToken() {
        for (size, height) in zip(Size.allCases, [48, 48, 56, 96, 136] as [CGFloat]) {
            let plain = laidOut(Button("Save") {}.buttonStyle(.expressive(.filled, size: size)))
            XCTAssertEqual(plain.height, height, "\(size)")
            let icon = laidOut(Button("Save", systemImage: "pencil") {}.buttonStyle(.expressive(.filled, size: size)))
            XCTAssertEqual(icon.height, height, "\(size) with an icon")
        }
    }

    /// The icon's box and the gap after it are the size's, whatever symbol is in the box.
    func testAnIconAddsItsBoxAndItsGap() {
        for (size, extra) in zip(Size.allCases, [24, 28, 32, 44, 56] as [CGFloat]) {
            let style = ExpressiveButtonStyle(.filled, size: size)
            let plain = laidOut(Button("Save changes") {}.buttonStyle(style)).width
            for symbol in ["pencil", "arrow.left.and.right"] {
                let icon = laidOut(Button("Save changes", systemImage: symbol) {}.buttonStyle(style)).width
                XCTAssertEqual(icon - plain, extra, accuracy: 0.01, "\(size), \(symbol)")
            }
        }
    }

    /// `ButtonDefaults.MinWidth`.
    func testAShortLabelStillMakesAButton() {
        XCTAssertEqual(laidOut(Button("I") {}.buttonStyle(.expressive)).width, 58)
    }

    func testALongLabelWrapsAndTheButtonGrows() {
        let label = "Remove every download from this phone and from the account"
        let button = Button(label) {}.buttonStyle(.expressive).frame(width: 160)
        // Three lines of `labelLarge` at 20 each, and 10 above and below.
        XCTAssertGreaterThanOrEqual(laidOut(button).height, 80)
    }

    /// A stack offers its children less than they need before it settles, and one that answered with
    /// less than it draws would be laid out under its neighbour.
    func testAButtonNeverSaysItIsSmallerThanItIs() {
        let offered = ProposedViewSize(width: 50, height: 30)
        XCTAssertEqual(
            laidOut(Button("I") {}.buttonStyle(.expressive), offered: offered),
            CGSize(width: 58, height: 48)
        )
    }

    func testPaddingCanBeReplaced() {
        let narrow = EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
        let standard = laidOut(Button("Cancel subscription") {}.buttonStyle(.expressive(.text))).width
        let text = laidOut(Button("Cancel subscription") {}.buttonStyle(.expressive(.text, contentPadding: narrow))).width
        XCTAssertEqual(standard - text, 8, accuracy: 0.01)
    }

    // MARK: - Moving

    #if os(macOS)
    /// A button often moves itself: its action opens something above it, inside `withAnimation`, in the
    /// same update as the finger lifts. It goes there with the layout and not ahead of it.
    func testLettingGoDoesNotTakeAButtonAheadOfTheLayout() throws {
        let model = Model()
        let host = NSHostingView(rootView: Opener(model: model))
        let window = NSWindow(
            contentRect: CGRect(x: -4000, y: -4000, width: 100, height: 300),
            styleMask: .borderless, backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.orderBack(nil)
        defer { window.close() }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))

        withAnimation(.linear(duration: 60)) { model.isOpen = true }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
        let image = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: image)
        let scale = CGFloat(image.pixelsHigh) / host.bounds.height
        let top = try XCTUnwrap((0..<image.pixelsHigh).first { y in
            (image.colorAt(x: image.pixelsWide / 2, y: y)?.alphaComponent ?? 0) > 0.5
        })
        XCTAssertLessThan(CGFloat(top) / scale, 20)
    }

    private final class Model: ObservableObject {
        @Published var isOpen = false
    }

    /// A button that is held until the space above it opens.
    private struct Opener: View {
        @ObservedObject var model: Model

        var body: some View {
            VStack(spacing: 0) {
                Color.clear.frame(height: model.isOpen ? 200 : 0)
                ExpressiveButtonLabel(size: .small, padding: nil, minWidth: 58) { Text("More") }
                    .modifier(
                        ExpressiveButtonContainer(
                            shape: ExpressiveCornerShape(model.isOpen ? .full : 8),
                            palette: ExpressiveButtonPalette(container: .black, content: .black),
                            borderWidth: 1, isPressed: !model.isOpen, morph: \.defaultEffects
                        )
                    )
                Spacer(minLength: 0)
            }
            .frame(width: 100, height: 300)
        }
    }
    #endif

    private func radius(of shape: ExpressiveCornerShape, at size: Size) -> CGFloat {
        shape.radii(in: CGSize(width: size.height * 2, height: size.height)).topLeading
    }
}

/// The size a view takes when it is offered this much.
@MainActor
func laidOut(_ view: some View, offered: ProposedViewSize = .unspecified) -> CGSize {
    var size = CGSize.zero
    let renderer = ImageRenderer(content: view)
    renderer.proposedSize = offered
    renderer.render { drawn, _ in size = drawn }
    return size
}
