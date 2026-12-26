import SwiftUI

// The arithmetic here is `SliderDefaults.drawTrack` from androidx.compose.material3's Slider.kt, taken
// apart into the runs and marks it draws.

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
/// tick inset, and the stop indicator are all arithmetic. The length here is the *track's*, which is
/// the component's less one handle: Compose measures the track with `constraints.offset(horizontal:
/// -thumbWidth)` and places it half a handle in, so the handle's outer edge lands exactly on the
/// component's bounds at either extreme.
///
/// Positions are measured from the track's start, along whichever axis the slider runs. The drawing
/// turns them into points. See ``ExpressiveSliderAxis``.
struct ExpressiveSliderGeometry {
    /// The track's length — not the component's.
    var length: CGFloat
    /// The radius of the track's own ends, and how far in from them the end marks sit.
    let cornerSize: CGFloat
    /// The handle's extent along the track.
    let thumbWidth: CGFloat
    /// `SliderTokens.ActiveHandleLeadingSpace`.
    let gap: CGFloat
    /// `TrackInsideCornerSize` — the radius on the end of a run that faces a handle.
    let insideCorner: CGFloat
    /// Every value the slider can be set to, as a fraction, the two ends included. Empty, or just
    /// the two ends, means a continuous slider.
    let tickFractions: [Double]
    /// `CenteredTrack`: the filled run starts from the middle rather than from the start.
    let isCentred: Bool
    /// A one-handled slider lying down that fills from the right.
    let isMirrored: Bool
    /// `enableCornerShrinking`. Whether a run too short for its corners is drawn with smaller ones,
    /// or not at all.
    let shrinksCorners: Bool
    /// Off, the ticks that the stop indicators would have covered are drawn instead.
    let hasStopIndicators: Bool
    /// What a focus ring adds to the gap around each handle. `insetFocusRingPadding`.
    var lowerRing: CGFloat = 0
    var upperRing: CGFloat = 0

    init(
        length: CGFloat,
        cornerSize: CGFloat = 8,
        thumbWidth: CGFloat = 4,
        gap: CGFloat = 6,
        insideCorner: CGFloat = 2,
        tickFractions: [Double] = [],
        isCentred: Bool = false,
        isMirrored: Bool = false,
        shrinksCorners: Bool = false,
        hasStopIndicators: Bool = true
    ) {
        self.length = Swift.max(length, 0)
        self.cornerSize = cornerSize
        self.thumbWidth = thumbWidth
        self.gap = gap
        self.insideCorner = insideCorner
        self.tickFractions = tickFractions
        self.isCentred = isCentred
        self.isMirrored = isMirrored
        self.shrinksCorners = shrinksCorners
        self.hasStopIndicators = hasStopIndicators
    }

    /// A discrete slider has ticks to line up with, so there is more than one place a handle can be.
    var hasTicks: Bool { tickFractions.count > 2 }

    /// Where a handle's centre goes.
    ///
    /// Continuous, that is the plain fraction of the track. Discrete, it is the fraction of the
    /// track less a corner at each end, which is what keeps a handle parked on an interior tick
    /// sitting over that tick rather than drifting off it — except at the two ends, which stay at
    /// the track's true ends so the slider can still be dragged all the way out.
    func x(at fraction: Double) -> CGFloat {
        let clamped = CGFloat(Swift.min(Swift.max(fraction, 0), 1))
        guard hasTicks, clamped > 0, clamped < 1 else { return length * clamped }
        return (length - 2 * cornerSize) * clamped + cornerSize
    }

    /// The inverse, for a touch. Linear even on a discrete slider — Compose maps the gesture
    /// straight onto the track and then snaps the *value*, which is why dragging a stepped slider
    /// does not feel like it is fighting the inset above.
    func fraction(atX x: CGFloat) -> Double {
        guard length > 0 else { return 0 }
        return Double(Swift.min(Swift.max(x / length, 0), 1))
    }

    // MARK: - Runs

    /// How far the track is cut back from a handle's centre: half the handle, then the gap. With no
    /// gap there is no cut at all and the runs meet under the handle, which is how a slider in the
    /// older style, with a knob riding on its track, is made.
    private func cut(_ gap: CGFloat, ring: CGFloat, facesHandle: Bool = true) -> CGFloat {
        guard gap + ring > 0 else { return 0 }
        return gap + ring + (facesHandle ? thumbWidth / 2 : 0)
    }

    /// The parts every run is measured from.
    private struct Cuts {
        /// The lower handle's centre, or the track's start when there is no lower handle.
        var lowerX: CGFloat
        var upperX: CGFloat
        /// How far the run before the filled one stops short of it, and the run after.
        var startCut: CGFloat
        var endCut: CGFloat
        /// Where the filled part begins and ends, before the cuts.
        var from: CGFloat
        var to: CGFloat
    }

    private func cuts(lower: Double?, upper: Double) -> Cuts {
        let upperX = x(at: upper)
        guard isCentred else {
            let lowerX = lower.map { x(at: $0) } ?? 0
            return Cuts(
                lowerX: lowerX,
                upperX: upperX,
                startCut: lower == nil ? 0 : cut(gap, ring: lowerRing),
                endCut: cut(gap, ring: upperRing),
                from: lowerX,
                to: upperX
            )
        }
        // The handle is at one end of the filled run and the middle of the track at the other. The
        // cut at the middle has no handle in it, so it is only the gap.
        let middle = length / 2
        return Cuts(
            lowerX: 0,
            upperX: upperX,
            startCut: cut(gap, ring: upperRing, facesHandle: upper <= 0.5),
            endCut: cut(gap, ring: upperRing, facesHandle: upper >= 0.5),
            from: Swift.min(upperX, middle),
            to: Swift.max(upperX, middle)
        )
    }

    /// What a run has to be longer than to be drawn. A stepped slider never shrinks its corners,
    /// because its marks are a corner in and have to have track under them.
    private func least(_ corner: CGFloat) -> CGFloat {
        shrinksCorners && !hasTicks ? 0 : corner
    }

    /// The filled run. `lower` is nil for a one-handled slider, whose active run starts at the
    /// track's own start rather than at a handle.
    func activeSegment(lower: Double?, upper: Double) -> ExpressiveSliderTrackSegment? {
        let cuts = cuts(lower: lower, upper: upper)
        var start = cuts.from
        var end = cuts.to
        var leadingCorner = insideCorner
        if isCentred {
            if cuts.from < length / 2 { start += cuts.startCut }
            if cuts.to > length / 2 { end -= cuts.endCut }
        } else {
            start += cuts.startCut
            end -= cuts.endCut
            if lower == nil { leadingCorner = cornerSize }
        }
        // Compose measures it against the corner on its left, whichever end that is, so from right to
        // left the filled run is there from 2pt rather than from 8.
        guard end - start > least(isMirrored ? insideCorner : leadingCorner) else { return nil }
        return ExpressiveSliderTrackSegment(
            start: start,
            end: end,
            leadingCorner: leadingCorner,
            trailingCorner: insideCorner,
            stopIndicator: nil
        )
    }

    /// The unfilled runs — one past the handle, and on a two-handled or centred slider one before it
    /// as well.
    ///
    /// Each carries the stop indicator for its outer end, a corner in from the track's edge. It goes
    /// with the run rather than being drawn unconditionally, so a handle dragged to an extreme takes
    /// that end's dot away with the run it was sitting on.
    func inactiveSegments(lower: Double?, upper: Double) -> [ExpressiveSliderTrackSegment] {
        let cuts = cuts(lower: lower, upper: upper)
        var segments: [ExpressiveSliderTrackSegment] = []

        if lower != nil || isCentred {
            let end = cuts.from - cuts.startCut
            if end > least(cornerSize) {
                segments.append(ExpressiveSliderTrackSegment(
                    start: 0,
                    end: end,
                    leadingCorner: cornerSize,
                    trailingCorner: insideCorner,
                    stopIndicator: hasStopIndicators ? cornerSize : nil
                ))
            }
        }

        let start = cuts.to + cuts.endCut
        if length - start > least(cornerSize) {
            segments.append(ExpressiveSliderTrackSegment(
                start: start,
                end: length,
                leadingCorner: insideCorner,
                trailingCorner: cornerSize,
                stopIndicator: hasStopIndicators ? length - cornerSize : nil
            ))
        }

        return segments
    }

    /// The tick marks, with those the stop indicators already draw and any that a gap has swallowed
    /// left out.
    ///
    /// Two dots a few points apart read as a mistake rather than as two marks, which is why Compose
    /// drops a tick instead of letting it collide. The leading tick only goes when there is a stop
    /// indicator at that end: a one-handled slider's active run runs right off the track's start.
    func ticks(lower: Double?, upper: Double) -> [ExpressiveSliderTick] {
        guard hasTicks, length > 0 else { return [] }

        let cuts = cuts(lower: lower, upper: upper)
        let active: ClosedRange<CGFloat>? = {
            var start = cuts.from
            var end = cuts.to
            if !isCentred || start < length / 2 { start += cuts.startCut }
            if !isCentred || end > length / 2 { end -= cuts.endCut }
            return start <= end ? start...end : nil
        }()

        var gaps: [ClosedRange<CGFloat>] = []
        func leaveOut(around centre: CGFloat, by cut: CGFloat) { gaps.append((centre - cut)...(centre + cut)) }
        if isCentred {
            let isPastMiddle = cuts.upperX > length / 2
            leaveOut(around: length / 2, by: isPastMiddle ? cuts.startCut : cuts.endCut)
            leaveOut(around: cuts.upperX, by: isPastMiddle ? cuts.endCut : cuts.startCut)
        } else {
            if lower != nil { leaveOut(around: cuts.lowerX, by: cuts.startCut) }
            leaveOut(around: cuts.upperX, by: cuts.endCut)
        }

        var ticks: [ExpressiveSliderTick] = []
        for (index, fraction) in tickFractions.enumerated() {
            if hasStopIndicators {
                if index == tickFractions.count - 1 { continue }
                if index == 0, lower != nil || isCentred { continue }
            }
            let x = cornerSize + (length - 2 * cornerSize) * CGFloat(Swift.min(Swift.max(fraction, 0), 1))
            if gaps.contains(where: { $0.contains(x) }) { continue }
            ticks.append(ExpressiveSliderTick(x: x, isOverActiveTrack: active?.contains(x) ?? false))
        }
        return ticks
    }
}

extension ExpressiveSliderGeometry {
    /// A run of track as a path, with its two corner radii, lying along x.
    ///
    /// `UnevenRoundedRectangle` would do this in one line and is iOS 17, so the corners are laid in
    /// by hand with arcs. Radii that do not fit are scaled down together until they do, which is
    /// what Skia does with a `RoundRect`: a run 10pt long keeps its 8pt end and its 2pt one.
    static func path(for segment: ExpressiveSliderTrackSegment, height: CGFloat, centreY: CGFloat) -> CGPath {
        let rect = CGRect(
            x: segment.start,
            y: centreY - height / 2,
            width: segment.width,
            height: height
        )
        let across = segment.leadingCorner + segment.trailingCorner
        let down = 2 * Swift.max(segment.leadingCorner, segment.trailingCorner)
        let scale = Swift.min(
            1,
            across > 0 ? rect.width / across : 1,
            down > 0 ? rect.height / down : 1
        )
        let leading = segment.leadingCorner * scale
        let trailing = segment.trailingCorner * scale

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

/// Which way a slider runs, and the conversion between a distance along it and a point in its box.
///
/// One drawing serves every direction. A right-to-left slider and a vertical one that fills upwards
/// are the same line measured from the other end.
struct ExpressiveSliderAxis: Equatable {
    var axis: Axis
    /// Measured from the right, or from the bottom.
    var isReversed = false
    /// The control's whole box.
    var size: CGSize

    var length: CGFloat { axis == .horizontal ? size.width : size.height }
    private var breadth: CGFloat { axis == .horizontal ? size.height : size.width }

    func distance(to point: CGPoint) -> CGFloat {
        let raw = axis == .horizontal ? point.x : point.y
        return isReversed ? length - raw : raw
    }

    /// The point `distance` along the control's middle.
    func point(at distance: CGFloat) -> CGPoint {
        let raw = isReversed ? length - distance : distance
        return axis == .horizontal ? CGPoint(x: raw, y: breadth / 2) : CGPoint(x: breadth / 2, y: raw)
    }

    /// A size given along the slider and across it, as a width and a height.
    func size(along: CGFloat, across: CGFloat) -> CGSize {
        axis == .horizontal ? CGSize(width: along, height: across) : CGSize(width: across, height: along)
    }

    /// A box centred `distance` along the control's middle.
    func box(at distance: CGFloat, along: CGFloat, across: CGFloat) -> CGRect {
        let centre = point(at: distance)
        let size = size(along: along, across: across)
        return CGRect(
            x: centre.x - size.width / 2,
            y: centre.y - size.height / 2,
            width: size.width,
            height: size.height
        )
    }

    /// Takes a drawing laid out along x, with its middle at y 0, into the control's box.
    var transform: CGAffineTransform {
        let sign: CGFloat = isReversed ? -1 : 1
        let start = point(at: 0)
        return axis == .horizontal
            ? CGAffineTransform(a: sign, b: 0, c: 0, d: 1, tx: start.x, ty: start.y)
            : CGAffineTransform(a: 0, b: sign, c: 1, d: 0, tx: start.x, ty: start.y)
    }
}
