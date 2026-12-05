import CoreGraphics

/// One rounded run of a slider's track.
///
/// Material's slider is not a bar drawn over a bar. It is two or three separate runs with a gap cut
/// around every handle, and the corner radius differs end to end: fully round where a run reaches
/// the track's own end, and `TrackInsideCornerSize` where it faces a handle. Each run carries its
/// own pair so the drawing never has to work out which end is which.
struct ExpressiveSliderTrackSegment: Equatable {
    var start: CGFloat
    var end: CGFloat
    var leadingCorner: CGFloat
    var trailingCorner: CGFloat
    /// Where this run's stop indicator goes, if it carries one. Only the inactive runs do.
    var stopIndicator: CGFloat?

    var width: CGFloat { end - start }
}

/// One tick mark, and which track it has landed on.
///
/// The track it sits on decides its colour rather than its index does, because a tick has to stay
/// legible whether `primary` or `secondaryContainer` is behind it.
struct ExpressiveSliderTick: Equatable {
    var x: CGFloat
    var isOverActiveTrack: Bool
}

/// Where a slider's parts go along its track.
///
/// Split out from the view because it is the part worth testing: the gaps, the two corner sizes, the
/// tick inset, and the stop indicator are all arithmetic, and all of it is Compose's own — see
/// `SliderDefaults.Track`'s `drawTrack`. The length here is the *track's*, which is the component's
/// width less one handle width: Compose measures the track with `constraints.offset(horizontal:
/// -thumbWidth)` and places it half a handle in, so the handle's outer edge lands exactly on the
/// component's bounds at either extreme.
///
/// Positions are measured from the track's start, so the drawing adds the same half-handle offset
/// back.
struct ExpressiveSliderGeometry {
    /// The track's length — not the component's width.
    let length: CGFloat
    /// `SliderTokens.InactiveTrackHeight`.
    let trackHeight: CGFloat
    /// `SliderTokens.HandleWidth`.
    let thumbWidth: CGFloat
    /// `SliderTokens.ActiveHandleLeadingSpace`, which is `MeasurementTokens.Space75`.
    let gap: CGFloat
    /// `TrackInsideCornerSize` — the radius on the end of a run that faces a handle.
    let insideCorner: CGFloat
    /// Every value the slider can be set to, as a fraction, the two ends included. Empty, or just
    /// the two ends, means a continuous slider.
    let tickFractions: [Double]

    init(
        length: CGFloat,
        trackHeight: CGFloat = 16,
        thumbWidth: CGFloat = 4,
        gap: CGFloat = 6,
        insideCorner: CGFloat = 2,
        tickFractions: [Double] = []
    ) {
        self.length = Swift.max(length, 0)
        self.trackHeight = trackHeight
        self.thumbWidth = thumbWidth
        self.gap = gap
        self.insideCorner = insideCorner
        self.tickFractions = tickFractions
    }

    /// The track is fully rounded: `ActiveTrackShape` and `InactiveTrackShape` are both
    /// `CornerFull`, which on a 16pt track is 8.
    var cornerSize: CGFloat { trackHeight / 2 }

    /// How far the track is cut back from the handle's centre — half the handle plus the gap. The
    /// gap is measured from the handle's edge, so the handle's own width is part of the distance.
    var gapExtent: CGFloat { thumbWidth / 2 + gap }

    /// A discrete slider has ticks to line up with, so there is more than one place a handle can be.
    var hasTicks: Bool { tickFractions.count > 2 }

    /// The span the interior ticks are laid out over: the track less a corner at each end, so the
    /// first and last tick sit just inside the rounded ends rather than under them.
    private var insetLength: CGFloat { Swift.max(length - 2 * cornerSize, 0) }

    /// Where a handle's centre goes.
    ///
    /// Continuous, that is the plain fraction of the track. Discrete, it is the fraction of the
    /// inset span instead, which is what keeps a handle parked on an interior tick sitting over that
    /// tick rather than drifting off it — except at the two ends, which stay at the track's true
    /// ends so the slider can still be dragged all the way out.
    func x(at fraction: Double) -> CGFloat {
        let clamped = CGFloat(Swift.min(Swift.max(fraction, 0), 1))
        guard hasTicks, clamped > 0, clamped < 1 else { return length * clamped }
        return insetLength * clamped + cornerSize
    }

    /// The inverse, for a touch. Linear even on a discrete slider — Compose maps the gesture
    /// straight onto the track and then snaps the *value*, which is why dragging a stepped slider
    /// does not feel like it is fighting the inset above.
    func fraction(atX x: CGFloat) -> Double {
        guard length > 0 else { return 0 }
        return Double(Swift.min(Swift.max(x / length, 0), 1))
    }

    /// The filled run. `lower` is nil for a one-handled slider, whose active run starts at the
    /// track's own start rather than at a handle.
    func activeSegment(lower: Double?, upper: Double) -> ExpressiveSliderTrackSegment? {
        let start: CGFloat
        let leadingCorner: CGFloat
        if let lower {
            start = x(at: lower) + gapExtent
            leadingCorner = insideCorner
        } else {
            start = 0
            leadingCorner = cornerSize
        }
        let end = x(at: upper) - gapExtent
        guard end > start else { return nil }
        return ExpressiveSliderTrackSegment(
            start: start,
            end: end,
            leadingCorner: leadingCorner,
            trailingCorner: insideCorner,
            stopIndicator: nil
        )
    }

    /// The unfilled runs — one past the handle, and on a two-handled slider one before it as well.
    ///
    /// Each carries the stop indicator for its outer end, a corner in from the track's edge. It goes
    /// with the run rather than being drawn unconditionally, so a handle dragged to an extreme takes
    /// that end's dot away with the run it was sitting on, which is what makes the dot read as the
    /// track's own end rather than as a separate mark.
    func inactiveSegments(lower: Double?, upper: Double) -> [ExpressiveSliderTrackSegment] {
        var segments: [ExpressiveSliderTrackSegment] = []

        if let lower {
            let end = x(at: lower) - gapExtent
            if end > 0 {
                segments.append(ExpressiveSliderTrackSegment(
                    start: 0,
                    end: end,
                    leadingCorner: cornerSize,
                    trailingCorner: insideCorner,
                    stopIndicator: cornerSize <= end ? cornerSize : nil
                ))
            }
        }

        let start = x(at: upper) + gapExtent
        if start < length {
            let indicator = length - cornerSize
            segments.append(ExpressiveSliderTrackSegment(
                start: start,
                end: length,
                leadingCorner: insideCorner,
                trailingCorner: cornerSize,
                stopIndicator: indicator >= start ? indicator : nil
            ))
        }

        return segments
    }

    /// The tick marks, with the two that the stop indicators already draw and any that a handle's
    /// gap has swallowed left out.
    ///
    /// Two dots a few points apart read as a mistake rather than as two marks, which is why Compose
    /// drops a tick instead of letting it collide. The leading tick only goes when there is a handle
    /// at that end to open a gap — a one-handled slider's active run runs right off the track's
    /// start, so nothing is drawn there to collide with.
    func ticks(lower: Double?, upper: Double) -> [ExpressiveSliderTick] {
        guard hasTicks, length > 0 else { return [] }

        let lowerX = lower.map { x(at: $0) }
        let upperX = x(at: upper)
        let first = cornerSize
        let last = length - cornerSize

        var ticks: [ExpressiveSliderTick] = []
        for (index, fraction) in tickFractions.enumerated() {
            if index == tickFractions.count - 1 { continue }
            if index == 0, lower != nil { continue }

            let x = first + (last - first) * CGFloat(Swift.min(Swift.max(fraction, 0), 1))
            if abs(x - upperX) <= gapExtent { continue }
            if let lowerX, abs(x - lowerX) <= gapExtent { continue }

            ticks.append(ExpressiveSliderTick(
                x: x,
                isOverActiveTrack: x >= (lowerX ?? 0) && x <= upperX
            ))
        }
        return ticks
    }
}

extension ExpressiveSliderGeometry {
    /// A run of track as a path, with its two corner radii.
    ///
    /// `UnevenRoundedRectangle` would do this in one line and is iOS 17, so the corners are laid in
    /// by hand with arcs. Each radius is clamped to what the run can actually take: a run narrower
    /// than its own corners would otherwise draw a bow tie.
    static func path(for segment: ExpressiveSliderTrackSegment, height: CGFloat, centreY: CGFloat) -> CGPath {
        let rect = CGRect(
            x: segment.start,
            y: centreY - height / 2,
            width: segment.width,
            height: height
        )
        let limit = Swift.min(rect.width, rect.height) / 2
        let leading = Swift.min(segment.leadingCorner, limit)
        let trailing = Swift.min(segment.trailingCorner, limit)

        let path = CGMutablePath()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: rect.minY), radius: leading)
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: rect.maxY), radius: trailing)
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.maxY), radius: trailing)
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.minY), radius: leading)
        path.closeSubpath()
        return path
    }
}
