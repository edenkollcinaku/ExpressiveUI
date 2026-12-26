import SwiftUI

/// Material's elevation levels, as shadows.
///
/// Android casts these for real: a `Surface` is given a height in dp and the platform lights it with
/// a broad light high above the screen, plus a faint ambient one. SwiftUI has neither, so each level
/// here is that pair spelled out as two stacked shadows.
///
/// The values are fitted to Android's own output rather than taken from the 30% and 15% Material
/// publishes for the web. Those are far heavier than a phone draws: the same surface at level 3 is
/// darkened by 17% at its edge on Android, and by twice that with the web's numbers. Each level here
/// lands on the measured falloff or a little under it, never over.
public enum ExpressiveElevation: Sendable {
    /// Flat on the surface. No shadow at all.
    case level0
    /// `ElevationTokens.Level1` — 1dp. An elevated button.
    case level1
    /// `ElevationTokens.Level2` — 3dp. A menu group.
    case level2
    /// `ElevationTokens.Level3` — 6dp. A FAB.
    case level3
    /// `ElevationTokens.Level4` — 8dp.
    case level4
    /// `ElevationTokens.Level5` — 12dp.
    case level5

    /// The level in dp, as `ElevationTokens` has it.
    var height: CGFloat {
        switch self {
        case .level0: return 0
        case .level1: return 1
        case .level2: return 3
        case .level3: return 6
        case .level4: return 8
        case .level5: return 12
        }
    }

    /// The light overhead: soft, and falling further below the shape the higher the shape is.
    var key: (radius: CGFloat, y: CGFloat, opacity: Double) {
        switch self {
        case .level0: return (0, 0, 0)
        case .level1: return (0.7, 0.4, 0.14)
        case .level2: return (2.3, 1.8, 0.14)
        case .level3: return (4.4, 4.5, 0.15)
        case .level4: return (5.8, 6.5, 0.15)
        case .level5: return (8.6, 10, 0.16)
        }
    }

    /// The ambient light: a hairline that keeps the top edge legible, where the light overhead casts
    /// nothing.
    var ambient: (radius: CGFloat, y: CGFloat, opacity: Double) {
        switch self {
        case .level0, .level1: return (0, 0, 0)
        case .level2, .level3: return (1, 0, 0.06)
        case .level4, .level5: return (1.5, 0, 0.06)
        }
    }
}

public extension View {
    /// Casts Material's shadow for `elevation`. See ``ExpressiveElevation``.
    func expressiveElevation(_ elevation: ExpressiveElevation) -> some View {
        let key = elevation.key
        let ambient = elevation.ambient
        return shadow(color: .black.opacity(key.opacity), radius: key.radius, y: key.y)
            .shadow(color: .black.opacity(ambient.opacity), radius: ambient.radius, y: ambient.y)
    }
}

extension View {
    /// The shadow of a surface that is changing height, `progress` of the way from one level to another.
    func expressiveElevation(
        from start: ExpressiveElevation, to end: ExpressiveElevation, progress: Double
    ) -> some View {
        let progress = min(max(progress, 0), 1)
        func mix(_ part: (ExpressiveElevation) -> (radius: CGFloat, y: CGFloat, opacity: Double))
            -> (radius: CGFloat, y: CGFloat, opacity: Double) {
            let (a, b) = (part(start), part(end))
            return (
                a.radius + (b.radius - a.radius) * progress,
                a.y + (b.y - a.y) * progress,
                a.opacity + (b.opacity - a.opacity) * progress
            )
        }
        let key = mix(\.key)
        let ambient = mix(\.ambient)
        return shadow(color: .black.opacity(key.opacity), radius: key.radius, y: key.y)
            .shadow(color: .black.opacity(ambient.opacity), radius: ambient.radius, y: ambient.y)
    }
}
