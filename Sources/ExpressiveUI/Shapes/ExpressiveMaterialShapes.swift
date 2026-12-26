import CoreGraphics
import Foundation

/// Material 3 Expressive's thirty-five shapes — `androidx.compose.material3.MaterialShapes`.
///
/// Each is an ``ExpressiveRoundedPolygon``, and so a SwiftUI `Shape`:
///
/// ```swift
/// Image("album")
///     .resizable()
///     .aspectRatio(1, contentMode: .fill)
///     .frame(width: 56, height: 56)
///     .clipShape(ExpressiveMaterialShapes.cookie9Sided)
/// ```
///
/// Every shape is normalised — moved and scaled into the unit square, centred in whichever
/// direction has room over — so swapping one for another never changes the size of what is drawn,
/// and so a shape fills the frame it is given rather than keeping its own aspect. A square frame is
/// almost always what you want.
///
/// ## Where the numbers come from
///
/// These are not traced from the reference images. `MaterialShapes` describes each shape exactly —
/// a handful of vertices with per-corner radii and smoothing, repeated around the centre, or a star
/// of so many points at so deep an inner radius — and those are the figures used here, fed through
/// the same corner solver Android uses. What comes out is the shape Google specifies, down to the
/// thousandth, rather than an impression of it.
public enum ExpressiveMaterialShapes {
    // MARK: - Round

    /// A circle.
    public static let circle = ExpressiveRoundedPolygon
        .circle(sides: 10)
        .normalized()

    /// An oval: a circle squashed to just under two thirds, lying at 45°.
    public static let oval = ExpressiveRoundedPolygon
        .circle()
        .scaled(x: 1, y: 0.64)
        .rotated(byDegrees: -45)
        .normalized()

    /// A pill.
    ///
    /// Not a capsule — Material's pill is a soft blob built from three mirrored points, a little
    /// wider one way than the other.
    public static let pill = custom(
        [
            (0.961, 0.039, 0.426, 0),
            (1.001, 0.428, 0, 0),
            (1.000, 0.609, 1.000, 0)
        ],
        reps: 2,
        mirroring: true
    )

    /// A bun: two rounded lobes side by side.
    public static let bun = custom(
        [
            (0.796, 0.500, 0, 0),
            (0.853, 0.518, 1, 0),
            (0.992, 0.631, 1, 0),
            (0.968, 1.000, 1, 0)
        ],
        reps: 2,
        mirroring: true
    )

    // MARK: - Angular

    /// A rounded square.
    public static let square = ExpressiveRoundedPolygon
        .rectangle(width: 1, height: 1, rounding: ExpressiveCornerRounding(radius: 0.3))
        .normalized()

    /// A slanted square, its corners sheared and smoothed unevenly so it leans.
    public static let slanted = custom(
        [
            (0.926, 0.970, 0.189, 0.811),
            (-0.021, 0.967, 0.187, 0.057)
        ],
        reps: 2
    )

    /// A rounded triangle, standing on its base.
    public static let triangle = ExpressiveRoundedPolygon
        .regular(sides: 3, rounding: ExpressiveCornerRounding(radius: 0.2))
        .rotated(byDegrees: -90)
        .normalized()

    /// A diamond.
    public static let diamond = custom(
        [
            (0.500, 1.096, 0.151, 0.524),
            (0.040, 0.500, 0.159, 0)
        ],
        reps: 2
    )

    /// A puffy diamond: a diamond with its sides bowed out.
    public static let puffyDiamond = custom(
        [
            (0.870, 0.130, 0.146, 0),
            (0.818, 0.357, 0, 0),
            (1.000, 0.332, 0.853, 0)
        ],
        reps: 4,
        mirroring: true
    )

    /// A pentagon.
    public static let pentagon = custom(
        [
            (0.500, -0.009, 0.172, 0),
            (1.030, 0.365, 0.164, 0),
            (0.828, 0.970, 0.169, 0)
        ],
        reps: 1,
        mirroring: true
    )

    /// A gem: a pentagon with a broad, heavily smoothed crown.
    public static let gem = custom(
        [
            (0.499, 1.023, 0.241, 0.778),
            (-0.005, 0.792, 0.208, 0),
            (0.073, 0.258, 0.228, 0),
            (0.433, -0.000, 0.491, 0)
        ],
        reps: 1,
        mirroring: true
    )

    // MARK: - Partial

    /// An arch: flat along the bottom, a half-round over the top.
    public static let arch = ExpressiveRoundedPolygon
        .regular(
            sides: 4,
            perVertexRounding: [
                ExpressiveCornerRounding(radius: 1),
                ExpressiveCornerRounding(radius: 1),
                ExpressiveCornerRounding(radius: 0.2),
                ExpressiveCornerRounding(radius: 0.2)
            ]
        )
        .rotated(byDegrees: -135)
        .normalized()

    /// A semi-circle: a wide rectangle with one end rounded off entirely.
    public static let semiCircle = ExpressiveRoundedPolygon
        .rectangle(
            width: 1.6,
            height: 1,
            perVertexRounding: [
                ExpressiveCornerRounding(radius: 0.2),
                ExpressiveCornerRounding(radius: 0.2),
                ExpressiveCornerRounding(radius: 1),
                ExpressiveCornerRounding(radius: 1)
            ]
        )
        .normalized()

    /// A fan: a square with one corner opened into a quarter-round.
    public static let fan = custom(
        [
            (1.004, 1.000, 0.148, 0.417),
            (0.000, 1.000, 0.151, 0),
            (0.000, -0.003, 0.148, 0),
            (0.978, 0.020, 0.803, 0)
        ],
        reps: 1
    )

    /// A clam shell.
    public static let clamShell = custom(
        [
            (0.171, 0.841, 0.159, 0),
            (-0.020, 0.500, 0.140, 0),
            (0.170, 0.159, 0.159, 0)
        ],
        reps: 2
    )

    // MARK: - Pointed

    /// An arrow.
    public static let arrow = custom(
        [
            (0.500, 0.892, 0.313, 0),
            (-0.216, 1.050, 0.207, 0),
            (0.499, -0.160, 0.215, 1.000),
            (1.225, 1.060, 0.211, 0)
        ],
        reps: 1
    )

    /// A heart.
    public static let heart = custom(
        [
            (0.500, 0.268, 0.016, 0),
            (0.792, -0.066, 0.958, 0),
            (1.064, 0.276, 1.000, 0),
            (0.501, 0.946, 0.129, 0)
        ],
        reps: 1,
        mirroring: true
    )

    /// A ghost-ish shape: round over the top, scalloped along the bottom.
    public static let ghostish = custom(
        [
            (0.500, 0.000, 1.000, 0),
            (1.000, 0.000, 1.000, 0),
            (1.000, 1.140, 0.254, 0.106),
            (0.575, 0.906, 0.253, 0)
        ],
        reps: 1,
        mirroring: true
    )

    // MARK: - Sun and cookie

    /// A sunny shape: eight shallow points.
    public static let sunny = ExpressiveRoundedPolygon
        .star(pointsPerRadius: 8, innerRadius: 0.8, rounding: ExpressiveCornerRounding(radius: 0.15))
        .normalized()

    /// A very-sunny shape: sixteen sharper points.
    public static let verySunny = custom(
        [
            (0.500, 1.080, 0.085, 0),
            (0.358, 0.843, 0.085, 0)
        ],
        reps: 8
    )

    /// A 4-sided cookie.
    public static let cookie4Sided = custom(
        [
            (1.237, 1.236, 0.258, 0),
            (0.500, 0.918, 0.233, 0)
        ],
        reps: 4
    )

    /// A 6-sided cookie.
    public static let cookie6Sided = custom(
        [
            (0.723, 0.884, 0.394, 0),
            (0.500, 1.099, 0.398, 0)
        ],
        reps: 6
    )

    /// A 7-sided cookie.
    public static let cookie7Sided = ExpressiveRoundedPolygon
        .star(pointsPerRadius: 7, innerRadius: 0.75, rounding: ExpressiveCornerRounding(radius: 0.5))
        .rotated(byDegrees: -90)
        .normalized()

    /// A 9-sided cookie.
    public static let cookie9Sided = ExpressiveRoundedPolygon
        .star(pointsPerRadius: 9, innerRadius: 0.8, rounding: ExpressiveCornerRounding(radius: 0.5))
        .rotated(byDegrees: -90)
        .normalized()

    /// A 12-sided cookie.
    public static let cookie12Sided = ExpressiveRoundedPolygon
        .star(pointsPerRadius: 12, innerRadius: 0.8, rounding: ExpressiveCornerRounding(radius: 0.5))
        .rotated(byDegrees: -90)
        .normalized()

    // MARK: - Burst

    /// A burst: twelve sharp spikes.
    public static let burst = custom(
        [
            (0.500, -0.006, 0.006, 0),
            (0.592, 0.158, 0.006, 0)
        ],
        reps: 12
    )

    /// A soft burst: ten rounded lobes.
    public static let softBurst = custom(
        [
            (0.193, 0.277, 0.053, 0),
            (0.176, 0.055, 0.053, 0)
        ],
        reps: 10
    )

    /// A boom: fifteen fine spikes.
    public static let boom = custom(
        [
            (0.457, 0.296, 0.007, 0),
            (0.500, -0.051, 0.007, 0)
        ],
        reps: 15
    )

    /// A soft boom: thirty-two shallow scallops.
    public static let softBoom = custom(
        [
            (0.733, 0.454, 0, 0),
            (0.839, 0.437, 0.532, 0),
            (0.949, 0.449, 0.439, 1.000),
            (0.998, 0.478, 0.174, 0)
        ],
        reps: 16,
        mirroring: true
    )

    // MARK: - Flower and clover

    /// A flower: sixteen petals.
    public static let flower = custom(
        [
            (0.370, 0.187, 0, 0),
            (0.416, 0.049, 0.381, 0),
            (0.479, 0.001, 0.095, 0)
        ],
        reps: 8,
        mirroring: true
    )

    /// A puffy shape: a wide cloud, squashed to three quarters of its height.
    public static let puffy = custom(
        [
            (0.500, 0.053, 0, 0),
            (0.545, -0.040, 0.405, 0),
            (0.670, -0.035, 0.426, 0),
            (0.717, 0.066, 0.574, 0),
            (0.722, 0.128, 0, 0),
            (0.777, 0.002, 0.360, 0),
            (0.914, 0.149, 0.660, 0),
            (0.926, 0.289, 0.660, 0),
            (0.881, 0.346, 0, 0),
            (0.940, 0.344, 0.126, 0),
            (1.003, 0.437, 0.255, 0)
        ],
        reps: 2,
        mirroring: true,
        normalise: false
    )
    .scaled(x: 1, y: 0.742)
    .normalized()

    /// A 4-leaf clover.
    public static let clover4Leaf = custom(
        [
            (0.500, 0.074, 0, 0),
            (0.725, -0.099, 0.476, 0)
        ],
        reps: 4,
        mirroring: true
    )

    /// An 8-leaf clover.
    public static let clover8Leaf = custom(
        [
            (0.500, 0.036, 0, 0),
            (0.758, -0.101, 0.209, 0)
        ],
        reps: 8
    )

    // MARK: - Pixel

    /// A pixel circle: a circle drawn in steps.
    public static let pixelCircle = custom(
        [
            (0.500, 0.000, 0, 0),
            (0.704, 0.000, 0, 0),
            (0.704, 0.065, 0, 0),
            (0.843, 0.065, 0, 0),
            (0.843, 0.148, 0, 0),
            (0.926, 0.148, 0, 0),
            (0.926, 0.296, 0, 0),
            (1.000, 0.296, 0, 0)
        ],
        reps: 2,
        mirroring: true
    )

    /// A pixel triangle: a triangle drawn in steps.
    public static let pixelTriangle = custom(
        [
            (0.110, 0.500, 0, 0),
            (0.113, 0.000, 0, 0),
            (0.287, 0.000, 0, 0),
            (0.287, 0.087, 0, 0),
            (0.421, 0.087, 0, 0),
            (0.421, 0.170, 0, 0),
            (0.560, 0.170, 0, 0),
            (0.560, 0.265, 0, 0),
            (0.674, 0.265, 0, 0),
            (0.675, 0.344, 0, 0),
            (0.789, 0.344, 0, 0),
            (0.789, 0.439, 0, 0),
            (0.888, 0.439, 0, 0)
        ],
        reps: 1,
        mirroring: true
    )

    // MARK: - The set

    /// Every shape, in the order Material's own reference image lays them out.
    public static let all: [ExpressiveRoundedPolygon] = named.map(\.shape)

    /// Every shape with the name Material gives it, for galleries and pickers.
    public static let named: [(name: String, shape: ExpressiveRoundedPolygon)] = [
        ("Circle", circle), ("Square", square), ("Slanted", slanted), ("Arch", arch),
        ("Semicircle", semiCircle), ("Oval", oval), ("Pill", pill),
        ("Triangle", triangle), ("Arrow", arrow), ("Fan", fan), ("Diamond", diamond),
        ("Clamshell", clamShell), ("Pentagon", pentagon), ("Gem", gem),
        ("Sunny", sunny), ("Very sunny", verySunny), ("4-sided cookie", cookie4Sided),
        ("6-sided cookie", cookie6Sided), ("7-sided cookie", cookie7Sided),
        ("9-sided cookie", cookie9Sided), ("12-sided cookie", cookie12Sided),
        ("4-leaf clover", clover4Leaf), ("8-leaf clover", clover8Leaf),
        ("Burst", burst), ("Soft burst", softBurst), ("Boom", boom), ("Soft boom", softBoom),
        ("Flower", flower),
        ("Puffy", puffy), ("Puffy diamond", puffyDiamond), ("Ghost-ish", ghostish),
        ("Pixel circle", pixelCircle), ("Pixel triangle", pixelTriangle), ("Bun", bun),
        ("Heart", heart)
    ]
}

// MARK: - Building a shape from Material's figures

extension ExpressiveMaterialShapes {
    /// One vertex as `MaterialShapes` publishes it: a position, a corner radius, and a smoothing.
    typealias Figure = (x: Float, y: Float, radius: Double, smoothing: Double)

    /// `MaterialShapes.customPolygon` — the figures repeated around the centre, then rounded.
    ///
    /// - Parameters:
    ///   - figures: the vertices of one repeat.
    ///   - reps: how many times they go around.
    ///   - mirroring: alternate the direction of each repeat, so a run of points reads forwards,
    ///     then backwards, then forwards. This is what lets three points describe a five-sided
    ///     pentagon: two of its corners are the first two read back the other way.
    ///   - normalise: leave this off when the shape is transformed afterwards — normalising has to
    ///     be the last thing done, or the transform moves the shape back out of the unit square.
    static func custom(
        _ figures: [Figure],
        reps: Int,
        mirroring: Bool = false,
        normalise: Bool = true
    ) -> ExpressiveRoundedPolygon {
        let centre = ShapePoint(0.5, 0.5)
        let repeated = repeating(figures, reps: reps, centre: centre, mirroring: mirroring)
        let polygon = ExpressiveRoundedPolygon(
            points: repeated.map(\.point),
            perVertexRounding: repeated.map(\.rounding),
            centre: centre
        )
        return normalise ? polygon.normalized() : polygon
    }

    /// `MaterialShapes.doRepeat`.
    private static func repeating(
        _ figures: [Figure],
        reps: Int,
        centre: ShapePoint,
        mirroring: Bool
    ) -> [(point: ShapePoint, rounding: ExpressiveCornerRounding)] {
        func rounding(_ figure: Figure) -> ExpressiveCornerRounding {
            ExpressiveCornerRounding(radius: figure.radius, smoothing: figure.smoothing)
        }

        guard !figures.isEmpty else { return [] }

        guard mirroring else {
            return (0..<(figures.count * reps)).map { index in
                let figure = figures[index % figures.count]
                let degrees = Float(index / figures.count) * 360 / Float(reps)
                let turn = Double(degrees / 360 * 2 * shapePi)
                return (
                    ShapePoint(figure.x, figure.y).rotated(byRadians: turn, around: centre),
                    rounding(figure)
                )
            }
        }

        // Mirrored repeats are built in polar form, because a mirror about a section's edge is a
        // sign flip on the angle rather than a reflection that would have to be composed.
        let angles = figures.map { (ShapePoint($0.x, $0.y) - centre).angleDegrees }
        let distances = figures.map { (ShapePoint($0.x, $0.y) - centre).length }
        let actualReps = reps * 2
        let sectionAngle = 360 / Float(actualReps)

        var result: [(point: ShapePoint, rounding: ExpressiveCornerRounding)] = []
        for rep in 0..<actualReps {
            let forwards = rep % 2 == 0
            for index in figures.indices {
                let i = forwards ? index : figures.count - 1 - index
                // The point a reversed repeat ends on is the one the next repeat starts on, so it
                // is dropped rather than emitted twice.
                guard i > 0 || forwards else { continue }
                let degrees = sectionAngle * Float(rep)
                    + (forwards ? angles[i] : sectionAngle - angles[i] + 2 * angles[0])
                let radians = degrees / 360 * 2 * shapePi
                result.append((
                    ShapePoint.radial(radius: distances[i], radians: radians) + centre,
                    rounding(figures[i])
                ))
            }
        }
        return result
    }
}
