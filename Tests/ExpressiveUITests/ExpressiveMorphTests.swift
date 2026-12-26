import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveMorphTests: XCTestCase {
    /// Where the curves of an outline begin.
    private func anchors(_ cubics: [ExpressiveCubic]) -> [CGPoint] { cubics.map(\.anchor0) }

    /// The outlines `androidx.graphics.shapes` 1.0.1 itself gives halfway through these two morphs,
    /// taken by running it.
    func testHalfwayOutlinesAreAndroids() {
        let cases: [(ExpressiveMorph, [(Double, Double)])] = [
            (
                ExpressiveMorph(from: ExpressiveMaterialShapes.pentagon, to: ExpressiveMaterialShapes.pill),
                [
                    (0.3621, 0.0770), (0.5637, 0.0378), (0.5965, 0.0454), (0.6313, 0.0567), (0.9485, 0.3011),
                    (0.9797, 0.3670), (0.9891, 0.4051), (0.9794, 0.5173), (0.8973, 0.6903), (0.8040, 0.8354),
                    (0.7772, 0.8752), (0.6132, 0.9728), (0.5045, 0.9786), (0.4578, 0.9763), (0.2456, 0.9418),
                    (0.1084, 0.8263), (0.0381, 0.6225), (0.0283, 0.5779), (0.0164, 0.4799), (0.0788, 0.3139),
                    (0.1462, 0.2531), (0.2992, 0.1253)
                ]
            ),
            (
                ExpressiveMorph(from: ExpressiveMaterialShapes.triangle, to: ExpressiveMaterialShapes.heart),
                [
                    (0.2240, 0.1530), (0.2269, 0.1487), (0.4795, 0.1281), (0.5321, 0.1883), (0.5672, 0.2362),
                    (0.5747, 0.2414), (0.6530, 0.2110), (0.8413, 0.2668), (0.8622, 0.4423), (0.7898, 0.7597),
                    (0.7259, 0.9005), (0.6691, 0.9336), (0.5000, 0.9336), (0.3309, 0.9336), (0.2740, 0.9004),
                    (0.2267, 0.7792), (0.1777, 0.3731)
                ]
            )
        ]
        for (morph, expected) in cases {
            let points = anchors(morph.cubics(at: 0.5))
            XCTAssertEqual(points.count, expected.count)
            for (point, (x, y)) in zip(points, expected) {
                XCTAssertEqual(point.x, x, accuracy: 0.0002)
                XCTAssertEqual(point.y, y, accuracy: 0.0002)
            }
        }
    }

    /// Every one of the thirty-five turns into every other: the outline is one closed line all the
    /// way, and each end of it is the shape it says.
    ///
    /// It is the path that is held to this and not the curves. Android's matching drops curves too
    /// short to measure, and in a few pairs that leaves a joint open by a hair in between; a path
    /// carries on from wherever the last curve ended, so nothing is seen of it on either.
    func testAnyShapeMorphsIntoAnyOther() {
        for (fromName, from) in ExpressiveMaterialShapes.named {
            for (toName, to) in ExpressiveMaterialShapes.named {
                let morph = ExpressiveMorph(from: from, to: to)
                for progress in [0, 0.4, 1] {
                    var starts = 0
                    var ends = 0
                    var last = CGPoint.zero
                    var first = CGPoint.zero
                    morph.path(at: progress).forEach { element in
                        switch element {
                        case .move(let point): starts += 1; first = point
                        case .curve(let point, _, _): last = point
                        case .closeSubpath: ends += 1
                        default: XCTFail("\(fromName) to \(toName) has something that is not a curve")
                        }
                    }
                    XCTAssertEqual(starts, 1, "\(fromName) to \(toName)")
                    XCTAssertEqual(ends, 1, "\(fromName) to \(toName)")
                    XCTAssertEqual(last.x, first.x, accuracy: 0.0001, "\(fromName) to \(toName)")
                    XCTAssertEqual(last.y, first.y, accuracy: 0.0001, "\(fromName) to \(toName)")
                }
                for (progress, shape) in [(0.0, from), (1.0, to)] {
                    let drawn = morph.path(at: progress).boundingRect
                    let own = shape.path().boundingRect
                    XCTAssertEqual(drawn.minX, own.minX, accuracy: 0.002, "\(fromName) to \(toName)")
                    XCTAssertEqual(drawn.maxX, own.maxX, accuracy: 0.002, "\(fromName) to \(toName)")
                    XCTAssertEqual(drawn.minY, own.minY, accuracy: 0.002, "\(fromName) to \(toName)")
                    XCTAssertEqual(drawn.maxY, own.maxY, accuracy: 0.002, "\(fromName) to \(toName)")
                }
            }
        }
    }

    func testAShapeMorphsIntoItselfWithoutMoving() {
        let shape = ExpressiveMaterialShapes.heart
        let morph = ExpressiveMorph(from: shape, to: shape)
        let start = anchors(morph.cubics(at: 0))
        for (point, still) in zip(anchors(morph.cubics(at: 0.5)), start) {
            XCTAssertEqual(point.x, still.x, accuracy: 0.0002)
            XCTAssertEqual(point.y, still.y, accuracy: 0.0002)
        }
    }

    /// A spring that overshoots carries the outline past the shape, and a progress that is no number
    /// draws the first one rather than nothing.
    func testProgressMayOvershootAndMayBeNoNumber() {
        let morph = ExpressiveMorph(from: ExpressiveMaterialShapes.circle, to: ExpressiveMaterialShapes.boom)
        XCTAssertNotEqual(morph.cubics(at: 1.1), morph.cubics(at: 1))
        XCTAssertEqual(morph.cubics(at: .nan), morph.cubics(at: 0))
        XCTAssertEqual(morph.cubics(at: .infinity), morph.cubics(at: 0))
    }

    /// Something with no size has nothing to match, and must not crash.
    func testAPolygonOfNoSizeMorphsIntoNothing() {
        let point = ExpressiveRoundedPolygon(vertices: [.zero, .zero, .zero])
        XCTAssertTrue(ExpressiveMorph(from: point, to: ExpressiveMaterialShapes.circle).cubics(at: 0.5).isEmpty)
        XCTAssertTrue(ExpressiveMorph(from: ExpressiveMaterialShapes.circle, to: point).path(at: 0.5).isEmpty)
    }

    func testTheShapeFillsItsFrameAndAnimatesItsProgress() {
        let morph = ExpressiveMorph(from: ExpressiveMaterialShapes.square, to: ExpressiveMaterialShapes.oval)
        var shape = morph.shape(progress: 0)
        XCTAssertEqual(shape.animatableData, 0)
        shape.animatableData = 0.5
        XCTAssertEqual(shape.progress, 0.5)

        let rect = CGRect(x: 20, y: 10, width: 60, height: 30)
        let bounds = shape.path(in: rect).boundingRect
        XCTAssertEqual(bounds.midX, rect.midX, accuracy: 0.5)
        XCTAssertEqual(bounds.midY, rect.midY, accuracy: 0.5)
        XCTAssertTrue(shape.path(in: .zero).isEmpty)
    }

    /// With a start angle the outline begins there, wherever the shape itself would have begun.
    func testAStartAngleTurnsTheOutlineUntilItBeginsThere() throws {
        let morph = ExpressiveMorph(from: ExpressiveMaterialShapes.circle, to: ExpressiveMaterialShapes.sunny)
        let outline = morph.outline(at: 0.7, startAngle: 270)
        let first = try XCTUnwrap(outline.first).anchor0
        XCTAssertEqual(first.x, 0.5, accuracy: 0.0005)
        XCTAssertLessThan(first.y, 0.5)

        let pentagon = ExpressiveMaterialShapes.pentagon
        let turned = pentagon.cubics.turned(toStartAt: 90, around: pentagon.centrePoint)
        let start = try XCTUnwrap(turned.first).anchor0
        XCTAssertEqual(start.x, pentagon.centre.x, accuracy: 0.0005)
        XCTAssertGreaterThan(start.y, pentagon.centre.y)

        // Zero is Compose's way of asking for the shape as it is.
        XCTAssertEqual(pentagon.cubics.turned(toStartAt: 0, around: pentagon.centrePoint), pentagon.cubics)
    }

    /// The first corner is entered halfway round its arc, as Android enters it, and segments of no
    /// length are gone.
    func testAnOutlineStartsInTheMiddleOfItsFirstCorner() throws {
        let square = ExpressiveRoundedPolygon.rectangle(rounding: ExpressiveCornerRounding(radius: 0.5))
        let first = try XCTUnwrap(square.cubics.first).anchor0
        XCTAssertEqual(first.x, first.y, accuracy: 0.0001, "the first corner is the one at 45 degrees")

        let sharp = ExpressiveRoundedPolygon.rectangle()
        XCTAssertEqual(sharp.cubics.count, 4)
        XCTAssertFalse(sharp.cubics.contains(where: \.isZeroLength))
    }

    /// The box that holds a shape however it is turned: the square needs its diagonal.
    func testMaxBoundsHoldATurnedShape() {
        let square = ExpressiveRoundedPolygon.rectangle(width: 2, height: 2)
        let bounds = square.maxBounds()
        XCTAssertEqual(bounds.maxX, 2.0.squareRoot(), accuracy: 0.0001)
        XCTAssertEqual(bounds.minY, -(2.0.squareRoot()), accuracy: 0.0001)

        let morph = ExpressiveMorph(from: square, to: .circle(radius: 3))
        XCTAssertEqual(morph.maxBounds().maxX, 3, accuracy: 0.01)
        XCTAssertGreaterThanOrEqual(morph.approximateBounds().maxX, 3)
    }
}
