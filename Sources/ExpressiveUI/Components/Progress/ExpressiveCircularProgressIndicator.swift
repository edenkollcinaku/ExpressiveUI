import SwiftUI

/// Material 3's circular progress indicator.
///
/// ```swift
/// ExpressiveCircularProgressIndicator()                // indeterminate
/// ExpressiveCircularProgressIndicator(progress: 0.4)   // determinate
/// ```
///
/// Determinate, it is an arc, a gap at each end of it, and a track: the ring equivalent of what
/// ``ExpressiveLinearProgressIndicator`` does.
///
/// Indeterminate, **there is no track** unless you give it a colour:
/// `circularIndeterminateTrackColor` is transparent, so a lone arc travels an empty ring.
///
/// Change the progress inside an animation, ``ExpressiveProgressDefaults/animation`` for Material's
/// own, and the arc glides to it.
public struct ExpressiveCircularProgressIndicator: View {
    @Environment(\.expressiveColors) private var colors

    private let progress: Double?
    private let size: CGFloat
    private let color: Color?
    private let trackColor: Color?
    private let strokeWidth: CGFloat
    private let lineCap: CGLineCap
    private let gapSize: CGFloat
    private let label: LocalizedStringKey

    /// The indeterminate indicator: an arc that turns, and grows and shrinks as it does.
    ///
    /// - Parameters:
    ///   - size: across the ring. A smaller frame makes it smaller, but a larger one does not make
    ///     it larger.
    ///   - color: the arc. `primary` when `nil`.
    ///   - trackColor: the rest of the ring. There is none when `nil`.
    ///   - strokeWidth: how thick both are.
    ///   - lineCap: how both end.
    ///   - gapSize: what is left open between the two.
    ///   - accessibilityLabel: what VoiceOver calls it.
    public init(
        size: CGFloat = 40,
        color: Color? = nil,
        trackColor: Color? = nil,
        strokeWidth: CGFloat = 4,
        lineCap: CGLineCap = .round,
        gapSize: CGFloat = 4,
        accessibilityLabel: LocalizedStringKey = "Progress"
    ) {
        self.progress = nil
        self.size = size
        self.color = color
        self.trackColor = trackColor
        self.strokeWidth = strokeWidth
        self.lineCap = lineCap
        self.gapSize = gapSize
        self.label = accessibilityLabel
    }

    /// The determinate indicator, which fills clockwise from the top.
    ///
    /// - Parameters:
    ///   - progress: from 0 to 1. Anything outside is held to it, and NaN counts as 0.
    ///   - size: across the ring. A smaller frame makes it smaller, but a larger one does not make
    ///     it larger.
    ///   - color: the filled part. `primary` when `nil`.
    ///   - trackColor: what is still to go. `secondaryContainer` when `nil`.
    ///   - strokeWidth: how thick both are.
    ///   - lineCap: how both end.
    ///   - gapSize: what is left open between the two.
    ///   - accessibilityLabel: what VoiceOver calls it. The percentage is read after it.
    public init(
        progress: Double,
        size: CGFloat = 40,
        color: Color? = nil,
        trackColor: Color? = nil,
        strokeWidth: CGFloat = 4,
        lineCap: CGLineCap = .round,
        gapSize: CGFloat = 4,
        accessibilityLabel: LocalizedStringKey = "Progress"
    ) {
        self.progress = progress.progressFraction
        self.size = size
        self.color = color
        self.trackColor = trackColor
        self.strokeWidth = strokeWidth
        self.lineCap = lineCap
        self.gapSize = gapSize
        self.label = accessibilityLabel
    }

    public var body: some View {
        Group {
            if let progress {
                DeterminateRing(progress: progress, style: style(trackColor ?? colors.secondaryContainer))
            } else {
                ExpressiveProgressClock { time in
                    Canvas { context, size in
                        style(trackColor).draw(
                            from: ExpressiveCircularProgressMotion.rotation(at: time),
                            sweep: 360 * ExpressiveCircularProgressMotion.sweep(at: time),
                            in: context,
                            size: size
                        )
                    }
                }
            }
        }
        .progressRingFrame(size)
        .progressAccessibility(label: label, progress: progress)
    }

    private func style(_ trackColor: Color?) -> ExpressiveCircularProgressStyle {
        ExpressiveCircularProgressStyle(
            color: color ?? colors.primary,
            trackColor: trackColor,
            stroke: StrokeStyle(lineWidth: strokeWidth, lineCap: lineCap),
            gapSize: gapSize
        )
    }
}

extension View {
    /// `size` across, and less when there is less room.
    func progressRingFrame(_ size: CGFloat) -> some View {
        frame(
            minWidth: 0, idealWidth: size, maxWidth: size,
            minHeight: 0, idealHeight: size, maxHeight: size
        )
    }
}

/// The ring at one progress. It is a view of its own so that SwiftUI can animate the progress: what
/// a `Canvas` closure has captured would jump.
private struct DeterminateRing: View, Animatable {
    var progress: Double
    let style: ExpressiveCircularProgressStyle

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        Canvas { context, size in
            // `StartAngle`: twelve o'clock.
            style.draw(from: 270, sweep: 360 * progress.progressFraction, in: context, size: size)
        }
    }
}

/// What both flat rings are drawn with.
struct ExpressiveCircularProgressStyle {
    let color: Color
    /// `nil` for no track.
    let trackColor: Color?
    let stroke: StrokeStyle
    let gapSize: CGFloat

    func draw(from start: Double, sweep: Double, in context: GraphicsContext, size: CGSize) {
        let ring = ExpressiveArcGeometry(
            size: size, thickness: stroke.lineWidth, gap: gapSize, lineCap: stroke.lineCap
        )
        if let trackColor {
            let track = ring.track(from: start, sweep: sweep)
            context.stroke(ring.arc(from: track.start, sweep: track.sweep), with: .color(trackColor), style: stroke)
        }
        guard sweep > 0 else { return }
        context.stroke(ring.arc(from: start, sweep: sweep), with: .color(color), style: stroke)
    }
}

/// The ring a flat indicator is drawn on, and the one conversion it needs: a gap given in points has
/// to become an angle, and how big an angle depends on the size of the ring.
struct ExpressiveArcGeometry {
    let centre: CGPoint
    let radius: CGFloat
    /// The gap from the end of one arc to the start of the next.
    let gapDegrees: Double

    init(size: CGSize, thickness: CGFloat, gap: CGFloat, lineCap: CGLineCap = .round) {
        let diameter = min(size.width, size.height)
        centre = CGPoint(x: size.width / 2, y: size.height / 2)
        radius = max((diameter - thickness) / 2, 0)
        // A cap reaches half a stroke past the end of its arc, and there is one at each side of the
        // gap. Without adding them the gap would close.
        let centres = lineCap == .butt ? gap : gap + thickness
        gapDegrees = diameter > 0 ? Double(centres / (.pi * diameter)) * 360 : 0
    }

    /// The track beside an arc. The gap at each end opens along with the first of the arc, so
    /// without one the ring is whole.
    ///
    /// Past about 87% there is no room left between the two gaps, and the sweep comes out negative.
    /// Compose draws it all the same, back the other way: the last of the track shows in the gap as
    /// it closes, and then goes under the arc.
    func track(from start: Double, sweep: Double) -> (start: Double, sweep: Double) {
        let gap = min(sweep, gapDegrees)
        return (start + sweep + gap, 360 - sweep - 2 * gap)
    }

    /// An arc from `start`, in degrees clockwise from the trailing edge, or anticlockwise when the
    /// sweep is negative.
    func arc(from start: Double, sweep: Double) -> Path {
        var path = Path()
        path.addRelativeArc(
            center: centre, radius: radius, startAngle: .degrees(start), delta: .degrees(sweep)
        )
        return path
    }
}
