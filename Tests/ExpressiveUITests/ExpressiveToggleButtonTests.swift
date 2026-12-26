import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveToggleButtonTests: XCTestCase {
    typealias Variant = ExpressiveToggleButtonStyle.Variant

    private let theme = ExpressiveColors.baselineLight

    private func palette(
        _ variant: Variant, on: Bool, enabled: Bool = true,
        _ colors: ExpressiveToggleButtonColors = ExpressiveToggleButtonColors()
    ) -> ExpressiveButtonPalette {
        variant.palette(in: theme, isEnabled: enabled, isOn: on, overriding: colors)
    }

    func testEachVariantHasItsPairOfColours() {
        XCTAssertEqual(
            palette(.filled, on: false),
            ExpressiveButtonPalette(container: theme.surfaceContainer, content: theme.onSurfaceVariant)
        )
        XCTAssertEqual(
            palette(.elevated, on: false),
            ExpressiveButtonPalette(container: theme.surfaceContainerLow, content: theme.primary)
        )
        XCTAssertEqual(
            palette(.tonal, on: true),
            ExpressiveButtonPalette(container: theme.secondary, content: theme.onSecondary)
        )
        for variant in [Variant.filled, .elevated] {
            XCTAssertEqual(
                palette(variant, on: true), ExpressiveButtonPalette(container: theme.primary, content: theme.onPrimary)
            )
        }
    }

    /// `OutlinedToggleButtonDefaults.border` is null while the button is on.
    func testTheOutlineIsOnlyThereWhileOff() {
        XCTAssertEqual(
            palette(.outlined, on: false),
            ExpressiveButtonPalette(container: .clear, content: theme.onSurfaceVariant, border: theme.outlineVariant)
        )
        XCTAssertEqual(
            palette(.outlined, on: true),
            ExpressiveButtonPalette(container: theme.inverseSurface, content: theme.inverseOnSurface)
        )
        XCTAssertNotNil(palette(.outlined, on: false, enabled: false).border)
        XCTAssertNil(palette(.outlined, on: true, enabled: false).border)
        XCTAssertNil(palette(.outlined, on: true, ExpressiveToggleButtonColors(border: .red)).border)
    }

    /// The disabled colour alone is enough to give any disabled button a border. A toggle has it while off.
    func testABorderForTheDisabledStateIsEnoughByItself() {
        let colors = ExpressiveToggleButtonColors(disabledBorder: .red)
        let icon = ExpressiveIconButtonStyle.Variant.filled
        for isOn in [false, true] {
            XCTAssertNil(palette(.filled, on: isOn, colors).border)
            XCTAssertEqual(palette(.filled, on: isOn, enabled: false, colors).border, isOn ? nil : .red)
            let toggle = icon.togglePalette(
                in: theme, surrounding: .orange, isEnabled: false, isOn: isOn, overriding: colors
            )
            XCTAssertEqual(toggle.border, isOn ? nil : .red)
        }
        let button = ExpressiveButtonColors(disabledBorder: .red)
        XCTAssertEqual(
            ExpressiveButtonStyle.Variant.filled.palette(in: theme, isEnabled: false, overriding: button).border, .red
        )
        XCTAssertEqual(
            icon.palette(in: theme, surrounding: .orange, isEnabled: false, overriding: button).border, .red
        )
    }

    /// Disabled, only the shape is left to tell on from off.
    func testADisabledToggleLooksTheSameOnAndOff() {
        for variant in [Variant.filled, .elevated, .tonal] {
            XCTAssertEqual(palette(variant, on: true, enabled: false), palette(variant, on: false, enabled: false))
        }
    }

    func testOverridesAreForOffOrOnAndNotBoth() {
        let colors = ExpressiveToggleButtonColors(container: .red, checkedContent: .green)
        XCTAssertEqual(palette(.filled, on: false, colors).container, .red)
        XCTAssertEqual(palette(.filled, on: false, colors).content, theme.onSurfaceVariant)
        XCTAssertEqual(palette(.filled, on: true, colors).container, theme.primary)
        XCTAssertEqual(palette(.filled, on: true, colors).content, .green)
    }

    /// Turning it on changes the shape and the colours and must not move what is beside it.
    func testBeingOnDoesNotChangeTheSize() {
        for size in ExpressiveToggleButtonStyle.Size.allCases {
            let sizes = [false, true].map { isOn in
                laidOut(
                    Toggle(isOn: .constant(isOn)) { Label("Mute", systemImage: "speaker") }
                        .toggleStyle(.expressiveButton(.outlined, size: size))
                )
            }
            XCTAssertEqual(sizes[0], sizes[1])
            XCTAssertEqual(sizes[0].height, max(size.height, 48))
        }
    }

    /// Compose gives it no `MinWidth`, only the 48 every target gets.
    func testAShortLabelMakesANarrowButton() {
        XCTAssertEqual(laidOut(Toggle("I", isOn: .constant(false)).toggleStyle(.expressiveButton)).width, 48)
    }

    #if os(macOS)
    /// A button lets go over half a second on a phone, and an app may animate the change as well. The
    /// label is there at once all the same, as it is in Compose, whether or not its colour changes.
    func testTheLabelDoesNotFadeWhenTheButtonIsTurnedOn() {
        for colors in [ExpressiveToggleButtonColors(), .init(content: .black, checkedContent: .black)] {
            let model = Model()
            var animations: [Animation?] = []
            let host = NSHostingView(rootView: Follow(model: model, colors: colors) { animations.append($0) })
            host.frame.size = CGSize(width: 200, height: 80)
            host.layoutSubtreeIfNeeded()

            animations = []
            withAnimation(.linear(duration: 1)) { model.isOn = true }
            host.layoutSubtreeIfNeeded()
            XCTAssertFalse(animations.isEmpty)
            XCTAssertTrue(animations.allSatisfy { $0 == nil }, "\(animations)")
        }
    }

    /// Wherever it is on the page, a label has all the width it asked for. A fraction less of it and the
    /// button is drawn narrower, around an ellipsis.
    func testAButtonIsAsWideWhereverItIs() throws {
        for size in ExpressiveToggleButtonStyle.Size.allCases {
            for icon in [nil, "heart"] {
                let buttons = ["Filled", "Like", "Tonal", "Outlined"].map { label in
                    Toggle(isOn: .constant(true)) {
                        if let icon { Label(label, systemImage: icon) } else { Text(label) }
                    }
                    .toggleStyle(.expressiveButton(.filled, size: size))
                }
                let alone = buttons.map { laidOut($0).width }
                for width in stride(from: alone.reduce(40, +), to: alone.reduce(44, +), by: 0.25) {
                    let row = HStack(spacing: 12) { ForEach(0..<4) { buttons[$0] } }
                    let drawn = try buttonWidths(in: row.frame(width: width, height: 150))
                    XCTAssertEqual(drawn.count, 4)
                    for (drawn, alone) in zip(drawn, alone) {
                        XCTAssertEqual(drawn, alone, accuracy: 0.7, "\(size) in \(width)")
                    }
                }
            }
        }
    }

    /// How wide each button in a row is drawn, along the row's middle.
    private func buttonWidths(in row: some View) throws -> [CGFloat] {
        let renderer = ImageRenderer(content: row)
        renderer.scale = 3
        let image = NSBitmapImageRep(cgImage: try XCTUnwrap(renderer.cgImage))
        let isDrawn = (0..<image.pixelsWide).map { x in
            (image.colorAt(x: x, y: image.pixelsHigh / 2)?.alphaComponent ?? 0) > 0.5
        }
        return isDrawn.split(separator: false).map { CGFloat($0.count) / 3 }
    }

    private final class Model: ObservableObject {
        @Published var isOn = false
    }

    private struct Follow: View {
        @ObservedObject var model: Model
        let colors: ExpressiveToggleButtonColors
        let animation: (Animation?) -> Void

        var body: some View {
            Toggle(isOn: $model.isOn) {
                Text(model.isOn ? "Following" : "Follow").transaction { animation($0.animation) }
            }
            .toggleStyle(.expressiveButton(.outlined, colors: colors))
        }
    }
    #endif
}
