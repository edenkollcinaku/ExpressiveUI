import Foundation

/// A cubic Bézier easing curve, the way Compose's `CubicBezierEasing` defines one: two control
/// points between (0,0) and (1,1), and a lookup of y for a given x.
///
/// Needed because the linear indicator's indeterminate motion is keyframes on
/// `EasingEmphasizedAccelerate`, and the shape of that curve is most of what makes the two bars
/// read as Material rather than as two things sliding.
struct ExpressiveCubicBezier {
    let x1, y1, x2, y2: Double

    /// `MotionTokens.EasingEmphasizedAccelerateCubicBezier`.
    static let emphasizedAccelerate = ExpressiveCubicBezier(x1: 0.3, y1: 0, x2: 0.8, y2: 0.15)
    /// `MotionTokens.EasingStandardCubicBezier`.
    static let standard = ExpressiveCubicBezier(x1: 0.2, y1: 0, x2: 0, y2: 1)

    func callAsFunction(_ fraction: Double) -> Double {
        let t = Swift.min(Swift.max(fraction, 0), 1)
        guard t > 0, t < 1 else { return t }
        return valueY(at: parameter(forX: t))
    }

    /// Newton's method, falling back to bisection: the curve is given as x(s) and y(s), so finding
    /// y for an x means solving for s first.
    private func parameter(forX x: Double) -> Double {
        var s = x
        for _ in 0..<8 {
            let error = valueX(at: s) - x
            if abs(error) < 1e-6 { return s }
            let slope = derivativeX(at: s)
            if abs(slope) < 1e-6 { break }
            s -= error / slope
        }

        var low = 0.0
        var high = 1.0
        var mid = x
        for _ in 0..<24 {
            mid = (low + high) / 2
            if valueX(at: mid) < x { low = mid } else { high = mid }
        }
        return mid
    }

    private func valueX(at s: Double) -> Double { curve(s, x1, x2) }
    private func valueY(at s: Double) -> Double { curve(s, y1, y2) }

    private func curve(_ s: Double, _ a: Double, _ b: Double) -> Double {
        let inverse = 1 - s
        return 3 * inverse * inverse * s * a + 3 * inverse * s * s * b + s * s * s
    }

    private func derivativeX(at s: Double) -> Double {
        let inverse = 1 - s
        return 3 * inverse * inverse * x1
            + 6 * inverse * s * (x2 - x1)
            + 3 * s * s * (1 - x2)
    }
}
