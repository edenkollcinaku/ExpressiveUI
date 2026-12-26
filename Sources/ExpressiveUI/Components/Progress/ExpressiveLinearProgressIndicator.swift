import SwiftUI

/// Material 3's linear progress indicator.
///
/// ```swift
/// ExpressiveLinearProgressIndicator()                // indeterminate
/// ExpressiveLinearProgressIndicator(progress: 0.4)   // determinate
/// ```
///
/// Determinate, it is three things rather than one bar over another: the filled part, a gap, and the
/// track, plus a dot at the far end that stays put. The gap and the dot are what make it read as
/// Material rather than as a generic progress bar, and both come from
/// `LinearProgressIndicatorTokens`.
///
/// It is as wide as the space it is given, and 240pt where there is no telling. Change the progress
/// inside an animation, ``ExpressiveProgressDefaults/animation`` for Material's own, and the bar
/// glides to it.
public struct ExpressiveLinearProgressIndicator: View {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.layoutDirection) private var layoutDirection

    private let progress: Double?
    private let color: Color?
    private let trackColor: Color?
    private let strokeWidth: CGFloat
    private let lineCap: CGLineCap
    private let gapSize: CGFloat
    private let stopSize: CGFloat
    private let label: LocalizedStringKey

    /// The indeterminate indicator: two bars that cross the track again and again.
    ///
    /// - Parameters:
    ///   - color: the bars. `primary` when `nil`.
    ///   - trackColor: what they cross. `secondaryContainer` when `nil`.
    ///   - strokeWidth: how thick both are.
    ///   - lineCap: how both end.
    ///   - gapSize: what is left open between a bar and the track.
    ///   - accessibilityLabel: what VoiceOver calls it.
    public init(
        color: Color? = nil,
        trackColor: Color? = nil,
        strokeWidth: CGFloat = 4,
        lineCap: CGLineCap = .round,
        gapSize: CGFloat = 4,
        accessibilityLabel: LocalizedStringKey = "Progress"
    ) {
        self.progress = nil
        self.color = color
        self.trackColor = trackColor
        self.strokeWidth = strokeWidth
        self.lineCap = lineCap
        self.gapSize = gapSize
        self.stopSize = 0
        self.label = accessibilityLabel
    }

    /// The determinate indicator.
    ///
    /// - Parameters:
    ///   - progress: from 0 to 1. Anything outside is held to it, and NaN counts as 0.
    ///   - color: the filled part and the dot at the end. `primary` when `nil`.
    ///   - trackColor: what is still to go. `secondaryContainer` when `nil`.
    ///   - strokeWidth: how thick both are.
    ///   - lineCap: how both end, and whether the dot is round or square.
    ///   - gapSize: what is left open between the two.
    ///   - stopSize: how big the dot at the end is, and 0 for none. It is never thicker than the
    ///     track.
    ///   - accessibilityLabel: what VoiceOver calls it. The percentage is read after it.
    public init(
        progress: Double,
        color: Color? = nil,
        trackColor: Color? = nil,
        strokeWidth: CGFloat = 4,
        lineCap: CGLineCap = .round,
        gapSize: CGFloat = 4,
        stopSize: CGFloat = 4,
        accessibilityLabel: LocalizedStringKey = "Progress"
    ) {
        self.progress = progress.progressFraction
        self.color = color
        self.trackColor = trackColor
        self.strokeWidth = strokeWidth
        self.lineCap = lineCap
        self.gapSize = gapSize
        self.stopSize = stopSize
        self.label = accessibilityLabel
    }

    public var body: some View {
        Group {
            if let progress {
                DeterminateBar(progress: progress, stopSize: stopSize, style: style)
            } else {
                ExpressiveProgressClock { time in
                    Canvas { context, size in
                        style.draw(bars: ExpressiveLinearProgressMotion.positions(at: time), in: context, size: size)
                    }
                }
            }
        }
        // `LinearIndicatorWidth` is what it asks for, and no more than that.
        .frame(minWidth: 0, idealWidth: 240, maxWidth: .infinity)
        .frame(height: strokeWidth)
        .progressAccessibility(label: label, progress: progress, reach: 10)
    }

    private var style: ExpressiveLinearProgressStyle {
        ExpressiveLinearProgressStyle(
            color: color ?? colors.primary,
            trackColor: trackColor ?? colors.secondaryContainer,
            lineCap: lineCap,
            gapSize: gapSize,
            isMirrored: layoutDirection == .rightToLeft
        )
    }
}

/// The bar at one progress. It is a view of its own so that SwiftUI can animate the progress: what
/// a `Canvas` closure has captured would jump.
private struct DeterminateBar: View, Animatable {
    var progress: Double
    let stopSize: CGFloat
    let style: ExpressiveLinearProgressStyle

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        Canvas { context, size in
            style.draw(progress: progress.progressFraction, stopSize: stopSize, in: context, size: size)
        }
    }
}

/// What both flat bars are drawn with.
struct ExpressiveLinearProgressStyle {
    let color: Color
    let trackColor: Color
    let lineCap: CGLineCap
    let gapSize: CGFloat
    let isMirrored: Bool

    func draw(progress: Double, stopSize: CGFloat, in context: GraphicsContext, size: CGSize) {
        var context = context
        if isMirrored { context.mirror(in: size) }
        let bar = ExpressiveLinearBar(size: size, lineCap: lineCap, gapSize: gapSize)

        if let track = bar.track(after: progress) {
            stroke(track, color: trackColor, bar: bar, in: context)
        }
        stroke((0, progress), color: color, bar: bar, in: context)

        // `ProgressIndicatorDefaults.drawStopIndicator`.
        let dot = bar.stop(size: stopSize)
        guard dot.width > 0 else { return }
        context.fill(lineCap == .round ? Path(ellipseIn: dot) : Path(dot), with: .color(color))
    }

    func draw(
        bars: ExpressiveLinearProgressMotion.Positions, in context: GraphicsContext, size: CGSize
    ) {
        var context = context
        if isMirrored { context.mirror(in: size) }
        let bar = ExpressiveLinearBar(size: size, lineCap: lineCap, gapSize: gapSize)

        for segment in bars.track(gap: bar.gapFraction) {
            stroke(segment, color: trackColor, bar: bar, in: context)
        }
        stroke(bars.first, color: color, bar: bar, in: context)
        stroke(bars.second, color: color, bar: bar, in: context)
    }

    private func stroke(
        _ segment: (from: Double, to: Double), color: Color, bar: ExpressiveLinearBar, in context: GraphicsContext
    ) {
        guard let line = bar.line(from: segment.from, to: segment.to) else { return }
        context.strokeLine(
            from: CGPoint(x: line.start, y: bar.size.height / 2),
            to: CGPoint(x: line.end, y: bar.size.height / 2),
            color: color,
            style: StrokeStyle(lineWidth: bar.size.height, lineCap: bar.cap)
        )
    }
}

/// Where the parts of a flat bar are — the arithmetic of `drawLinearIndicator`.
struct ExpressiveLinearBar {
    let size: CGSize
    let cap: CGLineCap
    /// The gap as a fraction of the width, from the end of one line to the start of the next.
    let gapFraction: Double

    init(size: CGSize, lineCap: CGLineCap, gapSize: CGFloat) {
        self.size = size
        // Something taller than it is wide has no room for its caps.
        cap = size.height > size.width ? .butt : lineCap
        // A cap reaches half a stroke past the end of its line, and there is one at each side of the
        // gap. Without adding them the gap would close.
        let centres = cap == .butt ? gapSize : gapSize + size.height
        gapFraction = size.width > 0 ? Double(centres / size.width) : 0
    }

    /// The line that draws from one fraction of the bar to another, kept in by the size of its caps,
    /// or `nil` when there is nothing to draw.
    func line(from: Double, to: Double) -> (start: CGFloat, end: CGFloat)? {
        guard from != to, size.width > 0 else { return nil }
        let inset = cap == .butt ? 0 : size.height / 2
        func place(_ fraction: Double) -> CGFloat {
            min(max(size.width * CGFloat(fraction), inset), size.width - inset)
        }
        return (place(from), place(to))
    }

    /// What is left of the track past `progress`. The gap opens along with the first of the
    /// progress, so at 0 the track is whole.
    func track(after progress: Double) -> (from: Double, to: Double)? {
        let start = progress + min(progress, gapFraction)
        return start <= 1 ? (start, 1) : nil
    }

    /// The dot at the end, which is no thicker than the bar and sits in the middle of its height.
    func stop(size stopSize: CGFloat) -> CGRect {
        let side = max(min(stopSize, size.height), 0)
        // `StopIndicatorTrailingSpace`: as far from the end as from the top, up to 6.
        let inset = min((size.height - side) / 2, 6)
        return CGRect(x: size.width - side - inset, y: (size.height - side) / 2, width: side, height: side)
    }
}
