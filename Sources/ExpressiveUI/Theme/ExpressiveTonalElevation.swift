import SwiftUI

// Height shown as a tint of `surfaceTint` instead of a shadow, on containers that are exactly `surface`.
// It is how Material 3 began. Its newer components name a `surfaceContainer` role instead, and it is here
// for a screen that has to match an Android one made the older way.

private struct ExpressiveTonalElevationKey: EnvironmentKey {
    static let defaultValue: CGFloat? = 0
}

public extension EnvironmentValues {
    /// How high the surfaces around this view stand, added up, in points. Compose's
    /// `LocalAbsoluteTonalElevation`. Each `surface` container is tinted by its own height and this, so
    /// that it never looks lower than what it lies on.
    ///
    /// Nil turns the tint off for everything beneath, as `LocalTonalElevationEnabled` does.
    var expressiveTonalElevation: CGFloat? {
        get { self[ExpressiveTonalElevationKey.self] }
        set { self[ExpressiveTonalElevationKey.self] = newValue }
    }
}

public extension ExpressiveColors {
    /// `surface` as it looks on something that stands this high: some of `surfaceTint` over it. Compose's
    /// `surfaceColorAtElevation`.
    func surfaceColor(at elevation: ExpressiveElevation) -> Color {
        surfaceColor(at: elevation.height)
    }

    /// The same for a height in points that is none of Material's levels.
    func surfaceColor(at height: CGFloat) -> Color {
        guard height > 0 else { return surface }
        // 4.5 ln(height + 1) + 2 percent.
        return surfaceTint.sRGB(at: min((4.5 * log(height + 1) + 2) / 100, 1), over: surface)
    }
}

extension ExpressiveColors {
    /// `applyTonalElevation`: a container that is exactly `surface` is tinted, and no other.
    func tinted(_ container: Color, at height: CGFloat?) -> Color {
        guard let height, container == surface else { return container }
        return surfaceColor(at: height)
    }
}

private extension Color {
    /// `compositeOver`, for an opaque background.
    func sRGB(at opacity: Double, over background: Color) -> Color {
        func component(_ shift: UInt32) -> Double {
            let (top, bottom) = (Double(sRGB >> shift & 0xFF), Double(background.sRGB >> shift & 0xFF))
            return (bottom + (top - bottom) * opacity) / 255
        }
        return Color(.sRGB, red: component(16), green: component(8), blue: component(0), opacity: 1)
    }
}
