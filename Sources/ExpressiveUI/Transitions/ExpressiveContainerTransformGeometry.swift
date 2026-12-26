import SwiftUI

/// The shape a container has on its way from a card to a page, and where the two of them are in it.
///
/// A port of what `com.google.android.material.transition.MaterialContainerTransform` works out for
/// every frame, with its default thresholds and `FIT_MODE_AUTO`. All of it is a function of how far
/// the container has come, so there is nothing to keep in step and any frame can be drawn by itself.
struct ExpressiveContainerTransformGeometry: Equatable {
    /// The card, in the window's coordinates.
    var source: CGRect
    /// The page: the whole window.
    var page: CGRect

    /// The two journeys. Going back is not the way there in reverse: the page has to be out of sight
    /// before the container is small, so its parts are timed differently.
    enum Course { case entering, returning }

    struct Frame: Equatable {
        var container: CGRect
        /// The share of the way from the card's corners to the page's, which are square.
        var cornerProgress: CGFloat
        var sourceOrigin: CGPoint
        var sourceScale: CGFloat
        var pageOrigin: CGPoint
        var pageScale: CGFloat
        /// The card underneath is never faded. The page covers it, or uncovers it.
        var pageOpacity: Double
    }

    /// `ProgressThresholdsGroup`: the part of the journey each thing happens in.
    struct Thresholds: Equatable {
        var fade: ClosedRange<Double>
        /// The container's height, from one content's to the other's.
        var mask: ClosedRange<Double>
        var corners: ClosedRange<Double>

        static let entering = Thresholds(fade: 0...0.25, mask: 0...1, corners: 0...0.75)
        static let returning = Thresholds(fade: 0.6...0.9, mask: 0...0.9, corners: 0.3...0.9)
    }

    /// Whether the page is scaled to the container's width and cut off at the bottom, rather than
    /// scaled to its height and cut off at the sides. `shouldAutoFitToWidth`: the width, unless the
    /// page would then be too short to fill the card.
    var fitsWidth: Bool {
        page.height * source.width >= source.height * page.width
    }

    /// - Parameter openness: 0 for the card and 1 for the page, whichever way it is going.
    func frame(openness: Double, course: Course) -> Frame {
        let openness = CGFloat(openness)
        let cardSize = CGSize(width: max(source.width, 1), height: max(source.height, 1))
        let pageSize = CGSize(width: max(page.width, 1), height: max(page.height, 1))

        // The middle of the top edge goes in a straight line, and everything hangs from there.
        let top = CGPoint(
            x: Self.mix(source.midX, page.midX, openness),
            y: Self.mix(source.minY, page.minY, openness)
        )

        let cardScale: CGFloat
        let pageScale: CGFloat
        if fitsWidth {
            let width = Self.mix(cardSize.width, pageSize.width, openness)
            (cardScale, pageScale) = (width / cardSize.width, width / pageSize.width)
        } else {
            let height = Self.mix(cardSize.height, pageSize.height, openness)
            (cardScale, pageScale) = (height / cardSize.height, height / pageSize.height)
        }
        let card = CGSize(width: cardSize.width * cardScale, height: cardSize.height * cardScale)
        let whole = CGSize(width: pageSize.width * pageScale, height: pageSize.height * pageScale)

        let progress = course == .entering ? Double(openness) : 1 - Double(openness)
        let thresholds = course == .entering ? Thresholds.entering : .returning
        /// How far each thing has come towards the page.
        func share(_ range: ClosedRange<Double>) -> CGFloat {
            let done = min(max((progress - range.lowerBound) / (range.upperBound - range.lowerBound), 0), 1)
            return CGFloat(course == .entering ? done : 1 - done)
        }

        let mask = share(thresholds.mask)
        let size = CGSize(width: Self.mix(card.width, whole.width, mask), height: Self.mix(card.height, whole.height, mask))
        return Frame(
            container: CGRect(x: top.x - size.width / 2, y: top.y, width: size.width, height: size.height),
            cornerProgress: share(thresholds.corners),
            sourceOrigin: CGPoint(x: top.x - card.width / 2, y: top.y),
            sourceScale: cardScale,
            pageOrigin: CGPoint(x: top.x - whole.width / 2, y: top.y),
            pageScale: pageScale,
            pageOpacity: Double(share(thresholds.fade))
        )
    }

    /// The container's corners in one frame: the card's, at the size the card is drawn at by then, on
    /// their way to the page's, which are square.
    ///
    /// Google's code keeps a corner as a share of the card's shorter side for this
    /// (`convertToRelativeCornerSizes`). With 16pt all the way, a FAB drawn at three times its size
    /// would have the corners of something much smaller.
    ///
    /// - Parameter isMirrored: Whether the card's leading side is on the right. The container is placed
    ///   in window coordinates, so its own is always on the left.
    func corners(_ shape: ExpressiveCornerShape, at frame: Frame, isMirrored: Bool = false) -> ExpressiveCornerShape {
        let radii = shape.radii(in: source.size)
        func corner(_ radius: CGFloat) -> ExpressiveCorner {
            .points(radius * frame.sourceScale * (1 - frame.cornerProgress))
        }
        let leading = (top: corner(radii.topLeading), bottom: corner(radii.bottomLeading))
        let trailing = (top: corner(radii.topTrailing), bottom: corner(radii.bottomTrailing))
        let (left, right) = isMirrored ? (trailing, leading) : (leading, trailing)
        return ExpressiveCornerShape(
            topLeading: left.top, topTrailing: right.top, bottomLeading: left.bottom, bottomTrailing: right.bottom
        )
    }

    private static func mix(_ from: CGFloat, _ to: CGFloat, _ progress: CGFloat) -> CGFloat {
        from + (to - from) * progress
    }
}

/// Remembers which of the two journeys a container is on.
///
/// It is on its way there from the moment it leaves the card and on its way back from the moment it
/// leaves the page. One that is turned round in between keeps to the journey it was on and does it
/// backwards, so that no part of it has to jump to where the other journey would have it.
final class ExpressiveContainerCourse {
    private var course = ExpressiveContainerTransformGeometry.Course.entering

    func course(at openness: Double) -> ExpressiveContainerTransformGeometry.Course {
        if openness <= Self.slack { course = .entering }
        if openness >= 1 - Self.slack { course = .returning }
        return course
    }

    /// Less than any of the thresholds could show.
    static let slack = 0.0005
}
