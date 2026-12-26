import SwiftUI

/// Material 3 Expressive's wavy linear progress indicator: the filled part is a travelling wave,
/// and the track it has not reached yet is a straight line.
///
/// ```swift
/// ExpressiveLinearWavyProgressIndicator()                // indeterminate
/// ExpressiveLinearWavyProgressIndicator(progress: 0.4)   // determinate
/// ```
///
/// The wave moves at one wavelength per second, so it reads as motion along the bar rather than as a
/// shape wobbling in place.
///
/// The amplitude is not constant. Material flattens the wave below 10% and above 95% of the way,
/// so the indicator settles as it arrives instead of stopping mid-crest.
///
/// It is as wide as the space it is given, and 240pt where there is no telling. Change the progress
/// inside an animation, ``ExpressiveProgressDefaults/wavyAnimation`` for Material's own, and the bar
/// glides to it.
public struct ExpressiveLinearWavyProgressIndicator: View {
    @Environment(\.expressiveColors) private var colors
    @Environment(\.layoutDirection) private var layoutDirection

    private let progress: Double?
    private let color: Color?
    private let trackColor: Color?
    private let height: CGFloat
    private let stroke: StrokeStyle
    private let trackStroke: StrokeStyle
    private let gapSize: CGFloat
    private let stopSize: CGFloat
    private let amplitude: (Double) -> Double
    private let wavelength: CGFloat
    private let waveSpeed: CGFloat
    private let label: LocalizedStringKey

    /// The indeterminate indicator: two waves that cross the track again and again.
    ///
    /// - Parameters:
    ///   - color: the waves. `primary` when `nil`.
    ///   - trackColor: what they cross. `secondaryContainer` when `nil`.
    ///   - height: what the wave has to fit in, its stroke included.
    ///   - strokeWidth: how thick the wave is.
    ///   - trackStrokeWidth: how thick the track is.
    ///   - lineCap: how the wave ends.
    ///   - trackLineCap: how the track ends.
    ///   - gapSize: what is left open between a wave and the track.
    ///   - amplitude: how much of the wave shows, from 0 for a straight bar to 1.
    ///   - wavelength: from one crest to the next.
    ///   - waveSpeed: how far the wave travels in a second. One wavelength when `nil`, and 0 for a
    ///     wave that stands still.
    ///   - accessibilityLabel: what VoiceOver calls it.
    public init(
        color: Color? = nil,
        trackColor: Color? = nil,
        height: CGFloat = 10,
        strokeWidth: CGFloat = 4,
        trackStrokeWidth: CGFloat = 4,
        lineCap: CGLineCap = .round,
        trackLineCap: CGLineCap = .round,
        gapSize: CGFloat = 4,
        amplitude: Double = 1,
        wavelength: CGFloat = 20,
        waveSpeed: CGFloat? = nil,
        accessibilityLabel: LocalizedStringKey = "Progress"
    ) {
        self.progress = nil
        self.color = color
        self.trackColor = trackColor
        self.height = height
        self.stroke = StrokeStyle(lineWidth: strokeWidth, lineCap: lineCap)
        self.trackStroke = StrokeStyle(lineWidth: trackStrokeWidth, lineCap: trackLineCap)
        self.gapSize = gapSize
        self.stopSize = 0
        self.amplitude = { _ in amplitude }
        self.wavelength = wavelength
        self.waveSpeed = waveSpeed ?? wavelength
        self.label = accessibilityLabel
    }

    /// The determinate indicator.
    ///
    /// - Parameters:
    ///   - progress: from 0 to 1. Anything outside is held to it, and NaN counts as 0.
    ///   - color: the wave and the dot at the end. `primary` when `nil`.
    ///   - trackColor: what is still to go. `secondaryContainer` when `nil`.
    ///   - height: what the wave has to fit in, its stroke included.
    ///   - strokeWidth: how thick the wave is.
    ///   - trackStrokeWidth: how thick the track is.
    ///   - lineCap: how the wave ends.
    ///   - trackLineCap: how the track ends, and whether the dot is round or square.
    ///   - gapSize: what is left open between the two.
    ///   - stopSize: how big the dot at the end is, and 0 for none. It is never thicker than the
    ///     track, and it goes as the wave reaches it.
    ///   - amplitude: how much of the wave shows at each progress, from 0 for a straight bar to 1.
    ///   - wavelength: from one crest to the next.
    ///   - waveSpeed: how far the wave travels in a second. One wavelength when `nil`, and 0 for a
    ///     wave that stands still.
    ///   - accessibilityLabel: what VoiceOver calls it. The percentage is read after it.
    public init(
        progress: Double,
        color: Color? = nil,
        trackColor: Color? = nil,
        height: CGFloat = 10,
        strokeWidth: CGFloat = 4,
        trackStrokeWidth: CGFloat = 4,
        lineCap: CGLineCap = .round,
        trackLineCap: CGLineCap = .round,
        gapSize: CGFloat = 4,
        stopSize: CGFloat = 4,
        amplitude: @escaping (_ progress: Double) -> Double = ExpressiveProgressDefaults.amplitude(at:),
        wavelength: CGFloat = 40,
        waveSpeed: CGFloat? = nil,
        accessibilityLabel: LocalizedStringKey = "Progress"
    ) {
        self.progress = progress.progressFraction
        self.color = color
        self.trackColor = trackColor
        self.height = height
        self.stroke = StrokeStyle(lineWidth: strokeWidth, lineCap: lineCap)
        self.trackStroke = StrokeStyle(lineWidth: trackStrokeWidth, lineCap: trackLineCap)
        self.gapSize = gapSize
        self.stopSize = stopSize
        self.amplitude = amplitude
        self.wavelength = wavelength
        self.waveSpeed = waveSpeed ?? wavelength
        self.label = accessibilityLabel
    }

    public var body: some View {
        WavyBar(
            progress: progress ?? 0,
            isDeterminate: progress != nil,
            amplitude: amplitude,
            style: ExpressiveLinearWavyStyle(
                color: color ?? colors.primary,
                trackColor: trackColor ?? colors.secondaryContainer,
                stroke: stroke,
                trackStroke: trackStroke,
                gapSize: gapSize,
                stopSize: stopSize,
                wavelength: wavelength,
                waveSpeed: waveSpeed,
                isMirrored: layoutDirection == .rightToLeft
            )
        )
        // `LinearContainerWidth` is what it asks for, and no more than that.
        .frame(minWidth: 0, idealWidth: 240, maxWidth: .infinity)
        .frame(height: height)
        .progressAccessibility(label: label, progress: progress, reach: 10)
    }
}

/// The bar at one progress. It is a view of its own so that SwiftUI can animate the progress: what
/// a `Canvas` closure has captured would jump.
private struct WavyBar: View, Animatable {
    var progress: Double
    let isDeterminate: Bool
    let amplitude: (Double) -> Double
    let style: ExpressiveLinearWavyStyle

    @State private var showing = ExpressiveWaveAmplitude()
    @State private var phase = ExpressiveWavePhase()

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let progress = progress.progressFraction
        let target = amplitude(progress).progressFraction
        ExpressiveWaveClock(
            isIndeterminate: !isDeterminate, amplitude: target, waveSpeed: style.waveSpeed
        ) { time in
            Canvas { context, size in
                style.draw(
                    fractions: isDeterminate
                        ? [(0, progress)]
                        : ExpressiveLinearProgressMotion.positions(at: time).both,
                    stopAt: isDeterminate ? progress : nil,
                    amplitude: showing.value(for: target, at: time),
                    phase: phase.value(at: time, speed: style.waveSpeed, over: style.wavelength),
                    in: context,
                    size: size
                )
            }
        }
    }
}

/// What a wavy bar is drawn with.
struct ExpressiveLinearWavyStyle {
    let color: Color
    let trackColor: Color
    let stroke: StrokeStyle
    let trackStroke: StrokeStyle
    let gapSize: CGFloat
    let stopSize: CGFloat
    let wavelength: CGFloat
    let waveSpeed: CGFloat
    let isMirrored: Bool

    /// - Parameter phase: how far the wave has travelled, in wavelengths.
    func draw(
        fractions: [(from: Double, to: Double)],
        stopAt progress: Double?,
        amplitude: Double,
        phase: Double,
        in context: GraphicsContext,
        size: CGSize
    ) {
        var context = context
        if isMirrored {
            // Compose turns the bar round rather than mirroring it, so the wave starts upwards.
            context.translateBy(x: size.width, y: size.height)
            context.scaleBy(x: -1, y: -1)
        }

        let middle = size.height / 2
        let capWidth = capWidth(in: size)
        let layout = ExpressiveWavyBarLayout(
            fractions: fractions, width: size.width, capWidth: capWidth, gapSize: gapSize
        )
        for piece in layout.track {
            context.strokeLine(
                from: CGPoint(x: piece.start, y: middle),
                to: CGPoint(x: piece.end, y: middle),
                color: trackColor,
                style: trackStroke
            )
        }

        let wave = ExpressiveLinearWave(
            height: size.height, strokeWidth: stroke.lineWidth, wavelength: wavelength
        )
        for bar in layout.bars {
            context.stroke(
                wave.path(from: bar.tail, to: bar.head, shift: wavelength * phase, amplitude: amplitude),
                with: .color(color),
                style: stroke
            )
        }

        guard let progress else { return }
        let dot = stop(after: progress, capWidth: capWidth, in: size)
        guard dot.width > 0 else { return }
        context.fill(trackStroke.lineCap == .round ? Path(ellipseIn: dot) : Path(dot), with: .color(color))
    }

    /// Both lines are kept in by the wider of their caps.
    private func capWidth(in size: CGSize) -> CGFloat {
        let isFlat = stroke.lineCap == .butt && trackStroke.lineCap == .butt
        return isFlat || size.height > size.width ? 0 : max(stroke.lineWidth, trackStroke.lineWidth) / 2
    }

    /// The dot at the end. Unlike the flat bar's, it shrinks out of the way as the wave reaches it.
    func stop(after progress: Double, capWidth: CGFloat, in size: CGSize) -> CGRect {
        var side = max(min(trackStroke.lineWidth, stopSize), 0)
        let inset = side == trackStroke.lineWidth ? 0 : trackStroke.lineWidth / 4
        var x = size.width - side - inset
        let head = size.width * CGFloat(progress) + capWidth
        if x <= head {
            side = max(0, side - (head - x))
            x = head
        }
        return CGRect(x: x, y: (size.height - side) / 2, width: side, height: side)
    }
}
