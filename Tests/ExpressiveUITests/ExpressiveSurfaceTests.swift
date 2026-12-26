import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveSurfaceTests: XCTestCase {
    // MARK: Interactions

    func testTheLatestInteractionStillGoingOnWins() {
        var interactions = ExpressiveInteractions()
        XCTAssertNil(interactions.latest)
        interactions.set(.hover, true)
        interactions.set(.press, true)
        XCTAssertEqual(interactions.latest, .press)
        interactions.set(.press, false)
        XCTAssertEqual(interactions.latest, .hover)
        interactions.set(.hover, false)
        XCTAssertNil(interactions.latest)
    }

    /// Ending one that is not the latest leaves the latest alone, and what it was before too.
    func testAnEarlierInteractionCanEndFirst() {
        var interactions = ExpressiveInteractions()
        interactions.set(.focus, true)
        interactions.set(.drag, true)
        interactions.set(.focus, false)
        XCTAssertEqual(interactions.latest, .drag)
        XCTAssertEqual(interactions.previous, .focus)
        interactions.set(.drag, false)
        XCTAssertNil(interactions.latest)
        XCTAssertEqual(interactions.previous, .drag)
    }

    func testRepeatingAnInteractionDoesNotCountTwice() {
        var interactions = ExpressiveInteractions()
        interactions.set(.press, true)
        interactions.set(.press, true)
        interactions.set(.press, false)
        XCTAssertNil(interactions.latest)
        interactions.set(.press, false)
        XCTAssertEqual(interactions.previous, .press)
    }

    // MARK: Elevation

    func testAStateLeftOutStandsAsHighAsRest() {
        let elevation = ExpressiveStateElevation(.level1, dragged: .level4)
        for interaction in [ExpressiveInteraction.press, .focus, .hover, nil] {
            XCTAssertEqual(elevation.level(for: interaction, isEnabled: true), .level1)
        }
        XCTAssertEqual(elevation.level(for: .drag, isEnabled: true), .level4)
        XCTAssertEqual(elevation.level(for: .drag, isEnabled: false), .level1)
    }

    /// 120ms into any state, 150 back out, 120 out of a hover, and a snap when nothing was going on
    /// or the component is disabled.
    func testElevationIsTimedAsComposeTimesIt() {
        var interactions = ExpressiveInteractions()
        XCTAssertNil(interactions.elevationAnimation(isEnabled: true))

        let outgoing = ExpressiveEasing(0.4, 0, 0.6, 1)
        for (interaction, back) in [(ExpressiveInteraction.press, 0.15), (.focus, 0.15), (.drag, 0.15), (.hover, 0.12)] {
            interactions.set(interaction, true)
            XCTAssertEqual(
                interactions.elevationAnimation(isEnabled: true), ExpressiveEasing.legacy.animation(duration: 0.12)
            )
            interactions.set(interaction, false)
            XCTAssertEqual(interactions.elevationAnimation(isEnabled: true), outgoing.animation(duration: back))
        }
        XCTAssertNil(interactions.elevationAnimation(isEnabled: false))
    }

    // MARK: Drawing

    /// A surface with no fill shows the page through its middle, and still casts the shadow of the
    /// state it is in around itself.
    @MainActor
    func testAClearSurfaceCastsAHollowShadow() throws {
        let clear = ExpressiveSurfacePaint(container: [.clear], content: .black)
        let raised = try Shot(clear.drawn(at: .level4))
        XCTAssertEqual(raised.darkness(x: 60, y: 60), 0)
        XCTAssertGreaterThan(raised.darkness(x: 60, y: 82), 10)

        let flat = try Shot(clear.drawn(at: .level0))
        XCTAssertEqual(flat.darkness(x: 60, y: 60), 0)
        XCTAssertEqual(flat.darkness(x: 60, y: 82), 0)
    }

    /// The colours are a stack, so a translucent role lands on the opaque one under it and not on
    /// the page.
    @MainActor
    func testPaintIsLaidOneOverAnother() throws {
        let paint = ExpressiveSurfacePaint(container: [.black, .white.opacity(0.5)], content: .black)
        let drawn = try Shot(paint.drawn(at: .level0))
        XCTAssertEqual(Double(drawn.darkness(x: 60, y: 60)), 127, accuracy: 3)
    }

    // MARK: Tonal elevation

    /// What Android draws, read from a phone: levels 0 to 5 in the baseline themes.
    func testSurfaceIsTintedByItsHeight() {
        let levels: [ExpressiveElevation] = [.level0, .level1, .level2, .level3, .level4, .level5]
        let android: [ColorScheme: [UInt32]] = [
            .light: [0xFEF7FF, 0xF6EEFA, 0xF2E9F8, 0xEEE5F5, 0xECE3F4, 0xE9E0F3],
            .dark: [0x141218, 0x1E1B24, 0x23202B, 0x282430, 0x2A2633, 0x2E2938],
        ]
        for (scheme, expected) in android {
            for (level, colour) in zip(levels, expected) {
                assertEqual(ExpressiveColors.baseline(for: scheme).surfaceColor(at: level).sRGB, colour)
            }
        }
        let colors = ExpressiveColors.baseline(for: .light)
        XCTAssertEqual(colors.surfaceColor(at: 6), colors.surfaceColor(at: .level3))
        XCTAssertEqual(colors.surfaceColor(at: -1), colors.surface)
        XCTAssertEqual(colors.surfaceColor(at: .nan), colors.surface)
        XCTAssertEqual(colors.surfaceColor(at: .infinity).sRGB, colors.surfaceTint.sRGB)
    }

    func testOnlySurfaceIsTinted() {
        let colors = ExpressiveColors.baseline(for: .light)
        XCTAssertEqual(colors.tinted(colors.surface, at: 6), colors.surfaceColor(at: 6))
        XCTAssertEqual(colors.tinted(colors.surfaceContainer, at: 6), colors.surfaceContainer)
        XCTAssertEqual(colors.tinted(colors.surface, at: nil), colors.surface)
    }

    /// `LocalAbsoluteTonalElevation`: 1, 2 and 3dp here, and the card has none of its own.
    @MainActor
    func testHeightsAddUp() throws {
        let colors = ExpressiveColors.baseline(for: .light)
        func drawn(_ page: some View) throws -> Shot {
            try Shot(page.environment(\.expressiveColors, colors))
        }
        let shot = try drawn(
            ExpressiveSurface(tonalElevation: .level1) {
                ExpressiveSurface(tonalElevation: .level1) {
                    ExpressiveCard(.outlined) { Color.clear.frame(width: 40, height: 40) }.padding(10)
                }
                .padding(10)
            }
        )
        XCTAssertEqual(shot.colour(x: 5, y: 40), colors.surfaceColor(at: 1).sRGB)
        XCTAssertEqual(shot.colour(x: 15, y: 40), colors.surfaceColor(at: 2).sRGB)
        XCTAssertEqual(shot.colour(x: 40, y: 40), colors.surfaceColor(at: 2).sRGB)

        let off = try drawn(
            ExpressiveSurface(tonalElevation: .level3) { Color.clear.frame(width: 40, height: 40) }
                .environment(\.expressiveTonalElevation, nil)
        )
        XCTAssertEqual(off.colour(x: 20, y: 20), colors.surface.sRGB)
    }

    /// Compose's rails, scaffolds and bottom app bars are a `Surface`, and tinted when that is what they are
    /// painted in.
    @MainActor
    func testContainersAreTintedByWhatTheyStandOn() throws {
        let colors = ExpressiveColors.baseline(for: .light)
        func drawn(_ container: some View) throws -> UInt32 {
            try Shot(
                ExpressiveSurface(tonalElevation: .level3) { container.frame(width: 80, height: 80) }
                    .environment(\.expressiveColors, colors)
            )
            .colour(x: 40, y: 40)
        }
        let tinted = colors.surfaceColor(at: .level3).sRGB
        XCTAssertEqual(
            try drawn(Color.clear.expressiveNavigationSurface(colors.surface, contentColor: nil, edges: [])), tinted
        )
        XCTAssertEqual(try drawn(ExpressiveScaffold(containerColor: colors.surface) { _ in Color.clear }), tinted)
        XCTAssertEqual(try drawn(ExpressiveBottomAppBar(containerColor: colors.surface) { Color.clear }), tinted)
    }

    private func assertEqual(_ a: UInt32, _ b: UInt32, file: StaticString = #filePath, line: UInt = #line) {
        for shift in [16, 8, 0] as [UInt32] {
            let difference = Int(a >> shift & 0xFF) - Int(b >> shift & 0xFF)
            XCTAssertLessThanOrEqual(abs(difference), 1, String(format: "%06X is not %06X", a, b), file: file, line: line)
        }
    }

    // MARK: The public surface

    @MainActor
    func testASurfaceIsFilledOutlinedAndClippedToItsShape() throws {
        let red = Color(.sRGB, red: 1, green: 0, blue: 0), blue = Color(.sRGB, red: 0, green: 0, blue: 1)
        let shot = try Shot(
            ExpressiveSurface(color: red, shape: Circle(), outline: blue, outlineWidth: 4) {
                Color.clear.frame(width: 60, height: 60)
                // More than there is room for, in the corner that is cut off.
                Color.black.frame(width: 8, height: 8)
            }
            .background(Color.white)
        )
        XCTAssertEqual(shot.colour(x: 2, y: 2), 0xFFFFFF)
        XCTAssertEqual(shot.colour(x: 2, y: 30), 0x0000FF)
        XCTAssertEqual(shot.colour(x: 5, y: 30), 0xFF0000)
        XCTAssertEqual(shot.colour(x: 30, y: 30), 0xFF0000)
    }

    /// The leading corner is on the right of a right-to-left page. On iOS `AnyShape` forgets that, on the Mac
    /// it does not.
    @MainActor
    func testAShapeTurnsRoundWithThePage() throws {
        func corners(_ direction: LayoutDirection) throws -> (left: UInt32, right: UInt32) {
            let shot = try Shot(
                ExpressiveSurface(color: .black, shape: ExpressiveCornerShape(topLeading: 30, bottomTrailing: 0)) {
                    Color.clear.frame(width: 60, height: 60)
                }
                .background(Color.white)
                .environment(\.layoutDirection, direction)
            )
            return (shot.colour(x: 2, y: 2), shot.colour(x: 57, y: 2))
        }
        XCTAssertEqual(try corners(.leftToRight).left, 0xFFFFFF)
        XCTAssertEqual(try corners(.leftToRight).right, 0x000000)
        XCTAssertEqual(try corners(.rightToLeft).left, 0x000000)
        XCTAssertEqual(try corners(.rightToLeft).right, 0xFFFFFF)
    }

    /// A shape that is changed in an animation of the caller's moves on the way there.
    @MainActor
    func testAShapeOfAnyKindAnimates() {
        var shape = ExpressiveAnyShape(ExpressiveCornerShape(0))
        let round = ExpressiveAnyShape(ExpressiveCornerShape(20))
        let rect = CGRect(x: 0, y: 0, width: 40, height: 40)
        var difference = round.animatableData
        difference -= shape.animatableData
        difference.scale(by: 0.5)
        shape.animatableData += difference
        XCTAssertEqual(shape.path(in: rect).boundingRect, rect)
        XCTAssertFalse(shape.path(in: rect).contains(CGPoint(x: 1, y: 1)))
        XCTAssertTrue(shape.path(in: rect).contains(CGPoint(x: 4, y: 4)))
    }

    /// `contentColorFor`, or whatever is around it when the container is no role of the theme.
    @MainActor
    func testTheContentsColourFollowsFromTheContainers() throws {
        let colors = ExpressiveColors.baseline(for: .light)
        func content(on color: Color?, saying given: Color? = nil) throws -> UInt32 {
            try Shot(
                ExpressiveSurface(color: color, contentColor: given) { Rectangle().frame(width: 40, height: 40) }
                    .environment(\.expressiveColors, colors)
                    .expressiveContentColor(colors.error)
            ).colour(x: 20, y: 20)
        }
        XCTAssertEqual(try content(on: nil), colors.onSurface.sRGB)
        XCTAssertEqual(try content(on: colors.primary), colors.onPrimary.sRGB)
        XCTAssertEqual(try content(on: Color(.sRGB, red: 0, green: 1, blue: 0)), colors.error.sRGB)
        XCTAssertEqual(try content(on: colors.primary, saying: colors.tertiary), colors.tertiary.sRGB)
    }

    /// Compose changes no colour of a disabled surface. What it looks like is the caller's to say.
    @MainActor
    func testADisabledSurfaceLooksTheSame() throws {
        func surface(isDisabled: Bool) throws -> Shot {
            try Shot(
                ExpressiveSurface(shape: Circle(), shadowElevation: .level2, action: {}) {
                    Rectangle().frame(width: 20, height: 20).padding(20)
                }
                .disabled(isDisabled).padding(10).background(Color.white)
            )
        }
        XCTAssertEqual(try surface(isDisabled: true).difference(from: surface(isDisabled: false)), 0)
    }
}

private extension ExpressiveSurfacePaint {
    /// 100 by 40, from 10 to 110 across and 40 to 80 down, on a white page.
    @MainActor
    func drawn(at level: ExpressiveElevation) -> some View {
        Color.clear
            .frame(width: 100, height: 40)
            .expressiveSurface(
                ExpressiveCornerShape(8), paint: self, elevation: ExpressiveStateElevation(level), isPressed: nil
            )
            .frame(width: 120, height: 120)
            .background(Color.white)
    }
}

#if os(macOS)
/// Surfaces under a mouse, and as VoiceOver finds them.
@MainActor
final class ExpressiveSurfaceLiveTests: XCTestCase {
    private final class Taps: ObservableObject {
        @Published var isOn = false
        var surface = 0
        var page = 0
    }

    private func click(x: CGFloat, y: CGFloat, in window: NSWindow) {
        let height = window.contentView?.bounds.height ?? 0
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            window.sendEvent(
                NSEvent.mouseEvent(
                    with: type, location: CGPoint(x: x, y: height - y), modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 0, clickCount: 1, pressure: 1
                )!
            )
            settle(0.05)
        }
    }

    /// `minimumInteractiveComponentSize`, and only on the ones with something to press.
    func testOneThatCanBePressedTakesUp48() {
        let frames = layOut(in: CGSize(width: 200, height: 300)) { log in
            VStack(spacing: 0) {
                ExpressiveSurface { Color.clear.frame(width: 20, height: 24) }.logFrame("still", to: log)
                ExpressiveSurface(action: {}) { Color.clear.frame(width: 20, height: 24) }.logFrame("action", to: log)
                ExpressiveSurface(isSelected: true, action: {}) { Color.clear.frame(width: 20, height: 24) }
                    .logFrame("selected", to: log)
                ExpressiveSurface(isOn: .constant(true)) { Color.clear.frame(width: 20, height: 24) }
                    .logFrame("on", to: log)
            }
        }
        XCTAssertEqual(frames["still"].size, CGSize(width: 20, height: 24))
        for name in ["action", "selected", "on"] {
            XCTAssertEqual(frames[name].size, CGSize(width: 48, height: 48), name)
        }
    }

    /// Compose gives a surface that does nothing an empty `pointerInput`, so that what it covers is not
    /// pressed through it. Not even where there is nothing to see.
    func testASurfaceKeepsTouchesFromWhatItCovers() {
        for color in [Color.black, .clear] {
            let taps = Taps()
            let window = offscreenWindow(
                ZStack {
                    Button { taps.page += 1 } label: { Color.white.frame(width: 200, height: 200) }.buttonStyle(.plain)
                    ExpressiveSurface(color: color) { Color.clear.frame(width: 100, height: 100) }
                },
                size: CGSize(width: 200, height: 200)
            )
            defer { window.close() }
            click(x: 100, y: 100, in: window)
            XCTAssertEqual(taps.page, 0)
            click(x: 20, y: 20, in: window)
            XCTAssertEqual(taps.page, 1)
        }
    }

    private struct Surfaces: View {
        @ObservedObject var taps: Taps
        var body: some View {
            VStack(spacing: 0) {
                ExpressiveSurface(action: { taps.surface += 1 }) { Text(verbatim: "Tap").frame(width: 100, height: 50) }
                ExpressiveSurface(action: { taps.surface += 10 }) { Text(verbatim: "Off").frame(width: 100, height: 50) }
                    .disabled(true)
                ExpressiveSurface(isSelected: true, action: { taps.surface += 100 }) {
                    Text(verbatim: "Selected").frame(width: 100, height: 50)
                }
                ExpressiveSurface(isOn: $taps.isOn) { Text(verbatim: "Switch").frame(width: 100, height: 50) }
            }
        }
    }

    func testEachKindAnswersATap() {
        let taps = Taps()
        let window = offscreenWindow(Surfaces(taps: taps), size: CGSize(width: 100, height: 200))
        defer { window.close() }
        click(x: 50, y: 25, in: window)
        XCTAssertEqual(taps.surface, 1)
        click(x: 50, y: 75, in: window)
        XCTAssertEqual(taps.surface, 1)
        click(x: 50, y: 125, in: window)
        XCTAssertEqual(taps.surface, 101)
        click(x: 50, y: 175, in: window)
        XCTAssertTrue(taps.isOn)
        click(x: 50, y: 175, in: window)
        XCTAssertFalse(taps.isOn)
    }

    private func words(in content: some View) -> [String] {
        let window = offscreenWindow(content, size: CGSize(width: 402, height: 400))
        defer { window.close() }
        return accessibleWords(in: window)
    }

    /// `isContainer`: one surface after the other, where VoiceOver would go across the two.
    func testASurfaceIsReadToTheEnd() {
        func column(_ words: String...) -> some View {
            ExpressiveSurface { VStack(spacing: 40) { ForEach(words, id: \.self) { Text(verbatim: $0) } } }
        }
        XCTAssertEqual(words(in: HStack { column("1", "2"); column("3", "4") }), ["1", "2", "3", "4"])
    }

    /// SwiftUI leaves the text of a container out of the name of the button it is in.
    func testAButtonIsAlsoCalledWhatTheSurfacesInItSay() {
        let content = HStack {
            Text(verbatim: "Lisbon")
            ExpressiveSurface { Text(verbatim: "New") }
            ExpressiveCard { Text(verbatim: "Sunny") }
        }
        let name = "Lisbon, New, Sunny"
        XCTAssertEqual(words(in: ExpressiveSurface(action: {}) { content }), [name])
        XCTAssertEqual(words(in: ExpressiveCard(action: {}) { content }), [name])
        XCTAssertEqual(words(in: ExpressiveSurface(isOn: .constant(true)) { content }).first, name)
        XCTAssertEqual(words(in: ExpressiveListItem(action: {}) { content }), [name])
        XCTAssertEqual(words(in: ExpressiveListItem { content }), [name])
    }

    func testEachKindIsWhatItIsToVoiceOver() throws {
        let taps = Taps()
        let elements = spokenElements(in: Surfaces(taps: taps).frame(width: 100, height: 200))
        func element(_ name: String) throws -> SpokenElement { try XCTUnwrap(elements.first { $0.label == name }, name) }
        XCTAssertEqual(try element("Tap").role, .button)
        XCTAssertTrue(try element("Tap").isEnabled)
        XCTAssertFalse(try element("Off").isEnabled)
        XCTAssertTrue(try element("Selected").isSelected)
        XCTAssertFalse(try element("Tap").isSelected)
        XCTAssertEqual(try element("Switch").role, .checkBox)
        XCTAssertEqual(elements.filter { $0.label == "Switch" }.count, 1)
    }
}
#endif

/// A view as pixels, at 3x, measured in points.
@MainActor
struct Shot {
    private let pixels: [UInt8]
    let width: Int
    let height: Int

    init<V: View>(_ view: V) throws {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 3
        let image = try XCTUnwrap(renderer.cgImage)
        width = image.width
        height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let context = try XCTUnwrap(
            CGContext(
                data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        )
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        self.pixels = pixels
    }

    /// 0xRRGGBB at a point.
    func colour(x: CGFloat, y: CGFloat) -> UInt32 {
        let index = (Int(y * 3 + 1) * width + Int(x * 3 + 1)) * 4
        return UInt32(pixels[index]) << 16 | UInt32(pixels[index + 1]) << 8 | UInt32(pixels[index + 2])
    }

    func darkness(x: CGFloat, y: CGFloat) -> Int { 255 - Int(colour(x: x, y: y) & 0xFF) }

    /// How unlike another picture of the same size this is, from 0 to 1.
    func difference(from other: Shot) -> Double {
        guard pixels.count == other.pixels.count else { return 1 }
        let sum = zip(pixels, other.pixels).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
        return Double(sum) / Double(pixels.count) / 255
    }

    /// The first and last point down or across the shot where `isInk` holds, in points.
    func extent(alongX: Bool, _ isInk: (UInt32) -> Bool) -> (CGFloat, CGFloat)? {
        var found: (Int, Int)?
        for y in 0..<height {
            for x in 0..<width {
                let index = (y * width + x) * 4
                let value = UInt32(pixels[index]) << 16 | UInt32(pixels[index + 1]) << 8 | UInt32(pixels[index + 2])
                guard isInk(value) else { continue }
                let position = alongX ? x : y
                found = found.map { (min($0.0, position), max($0.1, position + 1)) } ?? (position, position + 1)
            }
        }
        return found.map { (CGFloat($0.0) / 3, CGFloat($0.1) / 3) }
    }
}
