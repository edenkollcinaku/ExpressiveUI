import Foundation

// A Swift port of `Cam`, `Frame`, `CamUtils` and `HctSolver` from
// androidx.compose.material3.internal.colorUtil. Left out: every viewing condition but the default,
// and with it the binary search `Cam` falls back to for the others.

/// A colour as hue, chroma and tone.
///
/// Hue and chroma are CAM16's, the most accurate measures there are of either. Tone is L*, because
/// contrast is a difference in L*: two tones 40 apart are legible on each other whatever their hue,
/// which is what lets a whole scheme be made from a table of tones.
struct ExpressiveHCT: Equatable {
    /// In degrees, 0 to 360.
    var hue: Double
    var chroma: Double
    /// 0 is black and 100 is white.
    var tone: Double

    init(hue: Double, chroma: Double, tone: Double) {
        self.hue = hue
        self.chroma = chroma
        self.tone = tone
    }

    /// The nearest colour a screen can show, as 0xRRGGBB. The tone always survives: where the chroma
    /// asked for does not exist at this hue and tone, the highest one that does is used instead.
    var rgb: UInt32 {
        Solver.solve(hue: hue, chroma: chroma, tone: tone)
    }
}

extension ExpressiveHCT {
    init(rgb: UInt32) {
        let red = Solver.linearised(Double(rgb >> 16 & 0xFF))
        let green = Solver.linearised(Double(rgb >> 8 & 0xFF))
        let blue = Solver.linearised(Double(rgb & 0xFF))
        let response = Solver.response(toLinear: SIMD3(red, green, blue))

        let u = (20 * response.adapted.x + 20 * response.adapted.y + 21 * response.adapted.z) / 20
        let p2 = (40 * response.adapted.x + 20 * response.adapted.y + response.adapted.z) / 20
        let hue = Solver.normalised(response.hue * 180 / .pi)

        let frame = Solver.Frame.standard
        let lightness = 100 * pow(p2 * frame.nbb / frame.aw, frame.c * frame.z)
        let eccentricHue = hue < 20.14 ? hue + 360 : hue
        let eHue = 0.25 * (cos(eccentricHue * .pi / 180 + 2) + 3.8)
        let p1 = 50000 / 13 * eHue * frame.nc * frame.nbb
        let t = p1 * (response.a * response.a + response.b * response.b).squareRoot() / (u + 0.305)
        let alpha = pow(t, 0.9) * pow(1.64 - pow(0.29, frame.n), 0.73)

        self.hue = hue
        chroma = alpha * (lightness / 100).squareRoot()
        tone = Solver.tone(ofLuminance: 0.2126 * red + 0.7152 * green + 0.0722 * blue)
    }
}

/// `HctSolver`: finds the RGB colour with a given hue, chroma and tone by geometry rather than by
/// search.
private enum Solver {
    /// The conditions colours are taken to be looked at in: sRGB's white, in a room lit at 200 lux,
    /// on a mid-grey background. `Frame.Default`.
    struct Frame {
        let n, aw, nbb, c, nc, z: Double

        static let standard = Frame()

        private init() {
            let white = SIMD3(95.047, 100, 108.883)
            let adapting = 200 / Double.pi * Solver.luminance(ofTone: 50) / 100
            let cone = SIMD3(
                white.x * 0.401288 + white.y * 0.650173 + white.z * -0.051461,
                white.x * -0.250268 + white.y * 1.204414 + white.z * 0.045854,
                white.x * -0.002079 + white.y * 0.048952 + white.z * 0.953127
            )
            c = 0.69
            nc = 1
            let d = min(max(1 - 1 / 3.6 * exp((-adapting - 42) / 92), 0), 1)
            let discount = SIMD3(
                d * (100 / cone.x) + 1 - d, d * (100 / cone.y) + 1 - d, d * (100 / cone.z) + 1 - d
            )
            let k = 1 / (5 * adapting + 1)
            let k4 = k * k * k * k
            let fl = k4 * adapting + 0.1 * (1 - k4) * (1 - k4) * cbrt(5 * adapting)
            n = Solver.luminance(ofTone: 50) / white.y
            z = 1.48 + n.squareRoot()
            nbb = 0.725 / pow(n, 0.2)
            func adapted(_ component: Double) -> Double {
                let factor = pow(fl * component / 100, 0.42)
                return 400 * factor / (factor + 27.13)
            }
            aw = (2 * adapted(discount.x * cone.x) + adapted(discount.y * cone.y)
                + 0.05 * adapted(discount.z * cone.z)) * nbb
        }
    }

    // MARK: Tone and luminance

    static func luminance(ofTone tone: Double) -> Double {
        tone > 8 ? pow((tone + 16) / 116, 3) * 100 : tone / (24389.0 / 27) * 100
    }

    static func tone(ofLuminance luminance: Double) -> Double {
        let y = luminance / 100
        return y <= 216.0 / 24389 ? 24389.0 / 27 * y : 116 * cbrt(y) - 16
    }

    /// 0...255 to 0...100.
    static func linearised(_ component: Double) -> Double {
        let normalised = component / 255
        return (normalised <= 0.04045 ? normalised / 12.92 : pow((normalised + 0.055) / 1.055, 2.4)) * 100
    }

    /// 0...100 to 0...255, unrounded.
    static func delinearised(_ component: Double) -> Double {
        let normalised = component / 100
        return (normalised <= 0.0031308 ? normalised * 12.92 : 1.055 * pow(normalised, 1 / 2.4) - 0.055) * 255
    }

    static func rgb(_ linear: SIMD3<Double>) -> UInt32 {
        func byte(_ component: Double) -> UInt32 {
            UInt32(min(max(delinearised(component).rounded(), 0), 255))
        }
        return byte(linear.x) << 16 | byte(linear.y) << 8 | byte(linear.z)
    }

    static func normalised(_ degrees: Double) -> Double {
        let remainder = degrees.truncatingRemainder(dividingBy: 360)
        return remainder < 0 ? remainder + 360 : remainder
    }

    // MARK: Linear RGB to CAM16

    struct Response {
        let adapted: SIMD3<Double>
        /// Redness against greenness.
        let a: Double
        /// Yellowness against blueness.
        let b: Double
        /// In radians.
        var hue: Double { atan2(b, a) }
    }

    /// `SCALED_DISCOUNT_FROM_LINRGB` and the adaptation after it.
    static func response(toLinear rgb: SIMD3<Double>) -> Response {
        func adapt(_ component: Double) -> Double {
            let factor = pow(abs(component), 0.42)
            return (component < 0 ? -400 : 400) * factor / (factor + 27.13)
        }
        let adapted = SIMD3(
            adapt(rgb.x * 0.001200833568784504 + rgb.y * 0.002389694492170889 + rgb.z * 0.0002795742885861124),
            adapt(rgb.x * 0.0005891086651375999 + rgb.y * 0.0029785502573438758 + rgb.z * 0.0003270666104008398),
            adapt(rgb.x * 0.00010146692491640572 + rgb.y * 0.0005364214359186694 + rgb.z * 0.0032979401770712076)
        )
        return Response(
            adapted: adapted,
            a: (11 * adapted.x - 12 * adapted.y + adapted.z) / 11,
            b: (adapted.x + adapted.y - 2 * adapted.z) / 9
        )
    }

    static func hue(of rgb: SIMD3<Double>) -> Double { response(toLinear: rgb).hue }

    // MARK: Solving

    static func solve(hue: Double, chroma: Double, tone: Double) -> UInt32 {
        if chroma < 0.0001 || tone < 0.0001 || tone > 99.9999 {
            let grey = luminance(ofTone: min(max(tone, 0), 100))
            return rgb(SIMD3(repeating: grey))
        }
        let radians = normalised(hue) * .pi / 180
        let y = luminance(ofTone: tone)
        return exact(hue: radians, chroma: chroma, y: y) ?? mostChromatic(hue: radians, y: y)
    }

    /// `findResultByJ`: Newton's method on lightness. Nil when no such colour fits in sRGB.
    private static func exact(hue: Double, chroma: Double, y: Double) -> UInt32? {
        let frame = Frame.standard
        var j = y.squareRoot() * 11
        let inner = 1 / pow(1.64 - pow(0.29, frame.n), 0.73)
        let eHue = 0.25 * (cos(hue + 2) + 3.8)
        let p1 = eHue * (50000 / 13) * frame.nc * frame.nbb
        let sine = sin(hue), cosine = cos(hue)

        func unadapt(_ component: Double) -> Double {
            let size = abs(component)
            let base = max(0, 27.13 * size / (400 - size))
            return (component < 0 ? -1 : 1) * pow(base, 1 / 0.42)
        }

        for round in 0..<5 {
            let normalised = j / 100
            let alpha = j == 0 ? 0 : chroma / normalised.squareRoot()
            let t = pow(alpha * inner, 1 / 0.9)
            let p2 = frame.aw * pow(normalised, 1 / frame.c / frame.z) / frame.nbb
            let gamma = 23 * (p2 + 0.305) * t / (23 * p1 + 11 * t * cosine + 108 * t * sine)
            let a = gamma * cosine, b = gamma * sine
            let red = unadapt((460 * p2 + 451 * a + 288 * b) / 1403)
            let green = unadapt((460 * p2 - 891 * a - 261 * b) / 1403)
            let blue = unadapt((460 * p2 - 220 * a - 6300 * b) / 1403)
            // `LINRGB_FROM_SCALED_DISCOUNT`
            let linear = SIMD3(
                red * 1373.2198709594231 + green * -1100.4251190754821 + blue * -7.278681089101213,
                red * -271.815969077903 + green * 559.6580465940733 + blue * -32.46047482791194,
                red * 1.9622899599665666 + green * -57.173814538844006 + blue * 308.7233197812385
            )
            guard linear.min() >= 0 else { return nil }
            let found = 0.2126 * linear.x + 0.7152 * linear.y + 0.0722 * linear.z
            guard found > 0 else { return nil }
            if round == 4 || abs(found - y) < 0.002 {
                return linear.max() > 100.01 ? nil : rgb(linear)
            }
            j -= (found - y) * j / (2 * found)
        }
        return nil
    }

    // MARK: The edge of the gamut

    private static func inOrder(_ a: Double, _ b: Double, _ c: Double) -> Bool {
        func turn(_ angle: Double) -> Double {
            (angle + .pi * 8).truncatingRemainder(dividingBy: .pi * 2)
        }
        return turn(b - a) < turn(c - a)
    }

    /// Where the plane of luminance `y` crosses one of the twelve edges of the RGB cube.
    private static func vertex(y: Double, edge: Int) -> SIMD3<Double>? {
        let a: Double = edge % 4 <= 1 ? 0 : 100
        let b: Double = edge % 2 == 0 ? 0 : 100
        let point: SIMD3<Double>
        let solved: Double
        switch edge {
        case ..<4:
            solved = (y - a * 0.7152 - b * 0.0722) / 0.2126
            point = SIMD3(solved, a, b)
        case ..<8:
            solved = (y - b * 0.2126 - a * 0.0722) / 0.7152
            point = SIMD3(b, solved, a)
        default:
            solved = (y - a * 0.2126 - b * 0.7152) / 0.0722
            point = SIMD3(a, b, solved)
        }
        return (0...100).contains(solved) ? point : nil
    }

    /// `bisectToSegment`: the two of those crossings that the hue lies between.
    private static func segment(y: Double, hue target: Double) -> (SIMD3<Double>, SIMD3<Double>) {
        var left = SIMD3(repeating: -1.0), right = left
        var leftHue = 0.0, rightHue = 0.0
        var isInitialised = false, isUncut = true
        for edge in 0..<12 {
            guard let middle = vertex(y: y, edge: edge) else { continue }
            let middleHue = hue(of: middle)
            if !isInitialised {
                left = middle
                right = middle
                leftHue = middleHue
                rightHue = middleHue
                isInitialised = true
                continue
            }
            if isUncut || inOrder(leftHue, middleHue, rightHue) {
                isUncut = false
                if inOrder(leftHue, target, middleHue) {
                    right = middle
                    rightHue = middleHue
                } else {
                    left = middle
                    leftHue = middleHue
                }
            }
        }
        return (left, right)
    }

    /// `bisectToLimit`: the most chromatic colour there is at this hue and luminance. It lies on the
    /// surface of the cube, and is found by halving the segment between two of the boundaries where
    /// a channel rounds to its next whole value.
    private static func mostChromatic(hue target: Double, y: Double) -> UInt32 {
        var (left, right) = segment(y: y, hue: target)
        var leftHue = hue(of: left)
        for axis in 0..<3 where left[axis] != right[axis] {
            let isRising = left[axis] < right[axis]
            func plane(_ component: Double, above: Bool) -> Int {
                let position = delinearised(component) - 0.5
                return Int(above ? position.rounded(.up) : position.rounded(.down))
            }
            var leftPlane = plane(left[axis], above: !isRising)
            var rightPlane = plane(right[axis], above: isRising)
            for _ in 0..<8 where abs(rightPlane - leftPlane) > 1 {
                let middlePlane = Int((Double(leftPlane + rightPlane) / 2).rounded(.down))
                // `CRITICAL_PLANES`, computed: the value halfway between two whole ones.
                let coordinate = linearised(Double(middlePlane) + 0.5)
                let share = (coordinate - left[axis]) / (right[axis] - left[axis])
                let middle = left + (right - left) * share
                let middleHue = hue(of: middle)
                if inOrder(leftHue, target, middleHue) {
                    right = middle
                    rightPlane = middlePlane
                } else {
                    left = middle
                    leftHue = middleHue
                    leftPlane = middlePlane
                }
            }
        }
        return rgb((left + right) / 2)
    }
}
