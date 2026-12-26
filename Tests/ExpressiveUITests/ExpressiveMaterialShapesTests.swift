import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveMaterialShapesTests: XCTestCase {
    // MARK: - The set

    func testThereAreThirtyFiveShapesAndTheyAreAllNamed() {
        XCTAssertEqual(ExpressiveMaterialShapes.all.count, 35)
        XCTAssertEqual(ExpressiveMaterialShapes.named.count, 35)
        XCTAssertEqual(Set(ExpressiveMaterialShapes.named.map(\.name)).count, 35)
    }

    /// Normalisation is what makes the shapes interchangeable: each fills the unit square in its
    /// longer direction and sits centred in the other, so a component can swap one for another
    /// without what it draws changing size.
    func testEveryShapeIsNormalised() {
        for (name, shape) in ExpressiveMaterialShapes.named {
            let bounds = shape.approximateBounds()
            XCTAssertGreaterThanOrEqual(bounds.minX, -0.0001, "\(name) reaches left of 0")
            XCTAssertGreaterThanOrEqual(bounds.minY, -0.0001, "\(name) reaches above 0")
            XCTAssertLessThanOrEqual(bounds.maxX, 1.0001, "\(name) reaches right of 1")
            XCTAssertLessThanOrEqual(bounds.maxY, 1.0001, "\(name) reaches below 1")

            let longest = Swift.max(bounds.maxX - bounds.minX, bounds.maxY - bounds.minY)
            XCTAssertEqual(longest, 1, accuracy: 0.0001, "\(name) does not fill the unit square")
        }
    }

    func testEveryShapeDrawsAClosedPathThatFillsItsFrame() {
        let rect = CGRect(x: 10, y: 20, width: 64, height: 64)
        for (name, shape) in ExpressiveMaterialShapes.named {
            let bounds = shape.path(in: rect).boundingRect
            XCTAssertFalse(bounds.isEmpty, "\(name) drew nothing")
            // The box around the control points is what Android centres, and all thirty-five land
            // on the pixels they land on there. The curves of a lopsided shape, such as the
            // arrow, sit up to a pixel or two to one side of it.
            let steered = [bounds.midX - rect.midX, bounds.midY - rect.midY].map(abs).max() ?? 0
            XCTAssertLessThan(steered, 1.6, "\(name) is off centre")
            let box = shape.cubics.filling(rect).controlBounds()
            XCTAssertEqual(Double(box.minX + box.maxX) / 2, rect.midX, accuracy: 0.001, "\(name) is off centre")
            XCTAssertEqual(Double(box.minY + box.maxY) / 2, rect.midY, accuracy: 0.001, "\(name) is off centre")
            // Normalisation works from the box around the control points, which is a little
            // wider than the box around the curves they steer — so a shape sits just inside its
            // frame rather than exactly on it. Android draws them the same way.
            XCTAssertLessThanOrEqual(bounds.width, rect.width + 0.001, "\(name) overflows its frame")
            XCTAssertLessThanOrEqual(bounds.height, rect.height + 0.001, "\(name) overflows its frame")
            XCTAssertGreaterThan(
                Swift.max(bounds.width, bounds.height), rect.width * 0.85,
                "\(name) does not fill its frame"
            )
        }
    }

    // MARK: - Shapes that should be what they are called

    /// A ten-sided polygon rounded until its edges close up is a circle to within a fraction of a
    /// percent — which is the whole trick of `RoundedPolygon.circle`.
    func testTheCircleIsRound() {
        let circle = ExpressiveRoundedPolygon.circle(sides: 10)
        for radius in sampledRadii(of: circle, samples: 180) {
            XCTAssertEqual(radius, 1, accuracy: 0.002)
        }
    }

    /// Material's pill is not a capsule: three mirrored points make a soft blob, a little longer
    /// one way than the other. The reference image shows the same thing.
    func testThePillIsASoftBlobRatherThanACapsule() {
        let radii = sampledRadii(of: ExpressiveMaterialShapes.pill, samples: 360)
        let spread = (radii.max() ?? 1) / (radii.min() ?? 1)
        XCTAssertGreaterThan(spread, 1.05)
        XCTAssertLessThan(spread, 1.5)
    }

    func testTheCookiesHaveTheNumberOfLobesTheyAreNamedFor() {
        let cookies: [(Int, ExpressiveRoundedPolygon)] = [
            (4, ExpressiveMaterialShapes.cookie4Sided),
            (6, ExpressiveMaterialShapes.cookie6Sided),
            (7, ExpressiveMaterialShapes.cookie7Sided),
            (9, ExpressiveMaterialShapes.cookie9Sided),
            (12, ExpressiveMaterialShapes.cookie12Sided)
        ]
        for (lobes, cookie) in cookies {
            XCTAssertEqual(peakCount(of: cookie), lobes, "a \(lobes)-sided cookie")
        }
    }

    func testTheSunnyShapesHaveEightPointsAndVerySunnyIsTheDeeperOne() {
        XCTAssertEqual(peakCount(of: ExpressiveMaterialShapes.sunny), 8)
        XCTAssertEqual(peakCount(of: ExpressiveMaterialShapes.verySunny), 8)

        func depth(_ shape: ExpressiveRoundedPolygon) -> Double {
            let radii = sampledRadii(of: shape, samples: 720)
            return (radii.min() ?? 0) / (radii.max() ?? 1)
        }
        XCTAssertLessThan(depth(ExpressiveMaterialShapes.verySunny), depth(ExpressiveMaterialShapes.sunny))
    }

    /// The shapes built by repeating a figure around the centre should come out with exactly that
    /// much rotational symmetry — which is the check that `doRepeat`, mirrored and not, is right.
    func testRepeatedShapesHaveTheSymmetryTheyWereBuiltWith() {
        // A mirrored repeat lays down two sections per period, so a shape built with `reps`
        // mirrored repeats is `reps`-fold symmetric, not `2 * reps`-fold.
        let cases: [(String, Int, ExpressiveRoundedPolygon)] = [
            ("4-leaf clover", 4, ExpressiveMaterialShapes.clover4Leaf),
            ("8-leaf clover", 8, ExpressiveMaterialShapes.clover8Leaf),
            ("burst", 12, ExpressiveMaterialShapes.burst),
            ("soft burst", 10, ExpressiveMaterialShapes.softBurst),
            ("boom", 15, ExpressiveMaterialShapes.boom),
            ("very sunny", 8, ExpressiveMaterialShapes.verySunny),
            ("flower", 8, ExpressiveMaterialShapes.flower),
            ("soft boom", 16, ExpressiveMaterialShapes.softBoom)
        ]
        for (name, fold, shape) in cases {
            let radii = sampledRadii(of: shape, samples: 720)
            let step = 720 / fold
            XCTAssertEqual(720 % fold, 0, "\(name): pick a sample count divisible by the fold")
            for index in radii.indices {
                XCTAssertEqual(
                    radii[index],
                    radii[(index + step) % radii.count],
                    accuracy: 0.01,
                    "\(name) is not \(fold)-fold symmetric"
                )
            }
        }
    }

    /// What a mirrored repeat actually guarantees is a line of reflection, not a rotation: these
    /// shapes read the same left to right.
    ///
    /// Material's pentagon is the reason to test it this way round. Its three published points are
    /// not quite a regular pentagon — the corners sit at 0.509, 0.547 and 0.573 from the centre —
    /// so it is mirror-symmetric without being five-fold symmetric, and a test that asked for the
    /// latter would be testing a tidier shape than the one Google specifies.
    func testMirroredShapesAreSymmetricLeftToRight() {
        let shapes: [(String, ExpressiveRoundedPolygon)] = [
            ("pentagon", ExpressiveMaterialShapes.pentagon),
            ("heart", ExpressiveMaterialShapes.heart),
            ("ghost-ish", ExpressiveMaterialShapes.ghostish),
            ("4-leaf clover", ExpressiveMaterialShapes.clover4Leaf),
            ("pixel circle", ExpressiveMaterialShapes.pixelCircle)
        ]
        let samples = 720
        for (name, shape) in shapes {
            let radii = sampledRadii(of: shape, samples: samples)
            for index in radii.indices {
                // Reflecting about the vertical takes the angle θ to 180° - θ.
                let mirrored = (samples / 2 - index + samples) % samples
                XCTAssertEqual(
                    radii[index], radii[mirrored],
                    accuracy: 0.01,
                    "\(name) is not symmetric left to right"
                )
            }
        }
    }

    // MARK: - The corner solver

    /// A square rounded by half its side is a circle. If the arc, its radius, or the way a corner
    /// shares an edge with its neighbour were wrong, this is where it would show.
    func testASquareRoundedToItsLimitIsACircle() {
        let square = ExpressiveRoundedPolygon.rectangle(
            width: 2,
            height: 2,
            rounding: ExpressiveCornerRounding(radius: 1)
        )
        for radius in sampledRadii(of: square, samples: 180) {
            XCTAssertEqual(radius, 1, accuracy: 0.003)
        }
    }

    /// Smoothing has to actually do something, and it has to do it without pushing the outline
    /// past the corner it is rounding.
    func testSmoothingChangesTheOutlineWithoutLeavingTheShape() {
        let plain = ExpressiveRoundedPolygon.rectangle(
            width: 2, height: 2,
            rounding: ExpressiveCornerRounding(radius: 0.5)
        )
        let smoothed = ExpressiveRoundedPolygon.rectangle(
            width: 2, height: 2,
            rounding: ExpressiveCornerRounding(radius: 0.5, smoothing: 1)
        )

        let plainRadii = sampledRadii(of: plain, samples: 360)
        let smoothedRadii = sampledRadii(of: smoothed, samples: 360)
        let difference = zip(plainRadii, smoothedRadii).map { abs($0 - $1) }.max() ?? 0
        XCTAssertGreaterThan(difference, 0.01, "smoothing made no difference")

        // A smoothed corner reaches further along the edges, so it cuts more off the diagonal —
        // but it may never bulge outside the square it belongs to.
        let bounds = smoothed.approximateBounds()
        XCTAssertLessThanOrEqual(bounds.maxX, 1.0001)
        XCTAssertLessThanOrEqual(bounds.maxY, 1.0001)
        XCTAssertGreaterThanOrEqual(bounds.minX, -1.0001)
        XCTAssertGreaterThanOrEqual(bounds.minY, -1.0001)
    }

    /// Sharp corners stay exactly where they were put.
    func testAnUnroundedPolygonKeepsItsVertices() {
        let triangle = ExpressiveRoundedPolygon(vertices: [
            CGPoint(x: 0, y: -1), CGPoint(x: 1, y: 1), CGPoint(x: -1, y: 1)
        ])
        let bounds = triangle.approximateBounds()
        XCTAssertEqual(bounds.minX, -1, accuracy: 0.0001)
        XCTAssertEqual(bounds.minY, -1, accuracy: 0.0001)
        XCTAssertEqual(bounds.maxX, 1, accuracy: 0.0001)
        XCTAssertEqual(bounds.maxY, 1, accuracy: 0.0001)
    }

    func testAStarReachesBothOfItsRadii() {
        let star = ExpressiveRoundedPolygon.star(pointsPerRadius: 5, innerRadius: 0.4)
        let radii = sampledRadii(of: star, samples: 720)
        XCTAssertEqual(radii.max() ?? 0, 1, accuracy: 0.005)
        XCTAssertEqual(radii.min() ?? 0, 0.4, accuracy: 0.005)
        XCTAssertEqual(peakCount(of: star), 5)
    }

    func testRotatingTurnsTheShapeAboutItsOwnCentre() {
        let shape = ExpressiveMaterialShapes.triangle
        let turned = shape.rotated(byDegrees: 120)
        XCTAssertEqual(turned.centre.x, shape.centre.x, accuracy: 0.0001)
        XCTAssertEqual(turned.centre.y, shape.centre.y, accuracy: 0.0001)

        // A triangle is unchanged by a third of a turn.
        let before = sampledRadii(of: shape, samples: 360)
        let after = sampledRadii(of: turned, samples: 360)
        for index in before.indices {
            XCTAssertEqual(before[index], after[index], accuracy: 0.01)
        }
    }

    // MARK: - Helpers

    /// The distance from the shape's centre to its outline, sampled evenly around it.
    ///
    /// Scaled so the furthest point is 1, which is how a shape's own radii compare against the
    /// ones it was built from — every factory here uses an outer radius of 1.
    ///
    /// Only meaningful for shapes a ray from the centre crosses once, which every shape sampled
    /// above is.
    private func sampledRadii(of polygon: ExpressiveRoundedPolygon, samples: Int) -> [Double] {
        let shape = ExpressiveMaterialShape.polygon(polygon)
        return (0..<samples).map { index in
            shape.radius(atAngle: 2 * .pi * Double(index) / Double(samples))
        }
    }

    /// How many times the outline reaches a local maximum going round — the number of lobes or
    /// points, for a shape that has them.
    private func peakCount(of polygon: ExpressiveRoundedPolygon) -> Int {
        let radii = sampledRadii(of: polygon, samples: 720)
        var peaks = 0
        for index in radii.indices {
            let before = radii[(index + radii.count - 1) % radii.count]
            let after = radii[(index + 1) % radii.count]
            if radii[index] > before, radii[index] >= after { peaks += 1 }
        }
        return peaks
    }
}
