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
