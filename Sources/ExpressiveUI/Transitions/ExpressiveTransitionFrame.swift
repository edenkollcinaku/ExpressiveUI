import SwiftUI

/// Where a screen is and how much of it can be seen, part of the way through a transition.
///
/// The numbers are those of Google's own transitions for Android views,
/// `com.google.android.material.transition`. There each share is a share of the *eased* progress and
/// not of the time, and so it is here: SwiftUI hands over a progress that already has the curve in it.
struct ExpressiveTransitionFrame: Equatable {
    var opacity: Double = 1
    var scale: CGFloat = 1
    /// In points, towards the trailing and the bottom edge. SwiftUI mirrors the first by itself.
    var offset = CGSize.zero
    /// The same, as a share of the screen's own size.
    var travel = CGSize.zero

    /// `FadeThroughProvider.FADE_THROUGH_THRESHOLD`: the share of the way at which one screen has
    /// gone and the next starts to show. The two are never seen through each other.
    static let fadeThroughThreshold = 0.35
    /// `mtrl_transition_shared_axis_slide_distance`.
    static let sharedAxisDistance: CGFloat = 30
    /// `MaterialFadeThrough.DEFAULT_START_SCALE`.
    static let fadeThroughScale: CGFloat = 0.92
    /// `ScaleProvider`'s two scales: what is in front of the screen, and what is behind it.
    static let nearScale: CGFloat = 1.1
    static let farScale: CGFloat = 0.8

    /// - Parameters:
    ///   - presence: 0 when the screen is away and 1 when it is in its place.
    ///   - isArriving: Whether `presence` is on its way up. The two halves of a transition are not
    ///     each other's reverse.
    static func at(
        _ presence: Double,
        isArriving: Bool,
        pattern: ExpressiveTransitionPattern,
        direction: ExpressiveTransitionDirection,
        reducesMotion: Bool = false
    ) -> ExpressiveTransitionFrame {
        if reducesMotion { return ExpressiveTransitionFrame(opacity: min(max(presence, 0), 1)) }

        /// What is left to go, on the side the screen comes from or leaves by: positive is ahead.
        let away = (isArriving == (direction == .forward) ? 1 : -1) * CGFloat(1 - presence)
        var frame = ExpressiveTransitionFrame()
        switch pattern {
        case .topLevel:
            frame.opacity = fadeThrough(presence, isArriving: isArriving)
            // `setScaleOnDisappear(false)`: only what arrives is scaled.
            if isArriving { frame.scale = 1 + (fadeThroughScale - 1) * CGFloat(1 - presence) }
        case let .sharedAxis(axis):
            frame.opacity = fadeThrough(presence, isArriving: isArriving)
            switch axis {
            case .horizontal: frame.offset.width = sharedAxisDistance * away
            case .vertical: frame.offset.height = sharedAxisDistance * away
            case .depth:
                // Going forward is going in: the old screen comes past the reader and the new one
                // comes up from behind it.
                let far = away > 0
                frame.scale = 1 + ((far ? farScale : nearScale) - 1) * abs(away)
            }
        case .lateral:
            frame.travel.width = away
        }
        return frame
    }

    static func fadeThrough(_ presence: Double, isArriving: Bool) -> Double {
        let opacity = isArriving
            ? (presence - fadeThroughThreshold) / (1 - fadeThroughThreshold)
            : 1 - (1 - presence) / fadeThroughThreshold
        return min(max(opacity, 0), 1)
    }
}

/// Which of Material's patterns between two whole screens this is.
enum ExpressiveTransitionPattern: Equatable {
    case topLevel
    case sharedAxis(ExpressiveTransitionAxis)
    case lateral
}
