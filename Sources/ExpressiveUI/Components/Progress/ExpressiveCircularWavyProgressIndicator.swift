import SwiftUI

/// Material 3 Expressive's wavy circular progress indicator: the arc that has been covered ripples,
/// and the track it has not reached stays a smooth ring.
///
/// ```swift
/// ExpressiveCircularWavyProgressIndicator()                // indeterminate
/// ExpressiveCircularWavyProgressIndicator(progress: 0.4)   // determinate
/// ```
///
/// The wave runs inside the ring rather than either side of it, so its crests are level with the
/// track. As on ``ExpressiveLinearWavyProgressIndicator`` it is flat below 10% and above 95%.
///
/// Change the progress inside an animation, ``ExpressiveProgressDefaults/wavyAnimation`` for
/// Material's own, and the arc glides to it.
public struct ExpressiveCircularWavyProgressIndicator: View {
    @Environment(\.expressiveColors) private var colors

    private let progress: Double?
    private let size: CGFloat
    private let color: Color?
    private let trackColor: Color?
    private let stroke: StrokeStyle
    private let trackStroke: StrokeStyle
    private let gapSize: CGFloat
    private let amplitude: (Double) -> Double
    private let wavelength: CGFloat
    private let waveSpeed: CGFloat
    private let label: LocalizedStringKey

    /// The indeterminate indicator: an arc that turns, and grows and shrinks as it does. Unlike the
    /// flat one it has a track.
    ///
    /// - Parameters:
    ///   - size: across the ring. A smaller frame makes it smaller, but a larger one does not make
    ///     it larger.
    ///   - color: the wave. `primary` when `nil`.
    ///   - trackColor: the rest of the ring. `secondaryContainer` when `nil`.
    ///   - strokeWidth: how thick the wave is.
    ///   - trackStrokeWidth: how thick the track is.
    ///   - lineCap: how the wave ends.
    ///   - trackLineCap: how the track ends.
    ///   - gapSize: what is left open between the two.
    ///   - amplitude: how much of the wave shows, from 0 for a plain arc to 1.
    ///   - wavelength: from one crest to the next, or as near to it as a whole number of crests
    ///     allows.
    ///   - waveSpeed: how far the wave travels in a second. One wavelength when `nil`, and 0 for a
    ///     wave that stands still.
    ///   - accessibilityLabel: what VoiceOver calls it.
    public init(
        size: CGFloat = 48,
        color: Color? = nil,
        trackColor: Color? = nil,
        strokeWidth: CGFloat = 4,
        trackStrokeWidth: CGFloat = 4,
        lineCap: CGLineCap = .round,
        trackLineCap: CGLineCap = .round,
        gapSize: CGFloat = 4,
        amplitude: Double = 1,
        wavelength: CGFloat = 15,
        waveSpeed: CGFloat? = nil,
        accessibilityLabel: LocalizedStringKey = "Progress"
    ) {
        self.progress = nil
        self.size = size
        self.color = color
        self.trackColor = trackColor
        self.stroke = StrokeStyle(lineWidth: strokeWidth, lineCap: lineCap)
        self.trackStroke = StrokeStyle(lineWidth: trackStrokeWidth, lineCap: trackLineCap)
        self.gapSize = gapSize
        self.amplitude = { _ in amplitude }
        self.wavelength = wavelength
        self.waveSpeed = waveSpeed ?? wavelength
        self.label = accessibilityLabel
    }

    /// The determinate indicator, which fills clockwise from the top.
    ///
    /// - Parameters:
    ///   - progress: from 0 to 1. Anything outside is held to it, and NaN counts as 0.
    ///   - size: across the ring. A smaller frame makes it smaller, but a larger one does not make
    ///     it larger.
    ///   - color: the wave. `primary` when `nil`.
    ///   - trackColor: what is still to go. `secondaryContainer` when `nil`.
    ///   - strokeWidth: how thick the wave is.
    ///   - trackStrokeWidth: how thick the track is.
    ///   - lineCap: how the wave ends.
    ///   - trackLineCap: how the track ends.
    ///   - gapSize: what is left open between the two.
    ///   - amplitude: how much of the wave shows at each progress, from 0 for a plain arc to 1.
    ///   - wavelength: from one crest to the next, or as near to it as a whole number of crests
    ///     allows.
    ///   - waveSpeed: how far the wave travels in a second. One wavelength when `nil`, and 0 for a
    ///     wave that stands still.
    ///   - accessibilityLabel: what VoiceOver calls it. The percentage is read after it.
    public init(
        progress: Double,
        size: CGFloat = 48,
        color: Color? = nil,
        trackColor: Color? = nil,
        strokeWidth: CGFloat = 4,
        trackStrokeWidth: CGFloat = 4,
        lineCap: CGLineCap = .round,
        trackLineCap: CGLineCap = .round,
        gapSize: CGFloat = 4,
        amplitude: @escaping (_ progress: Double) -> Double = ExpressiveProgressDefaults.amplitude(at:),
        wavelength: CGFloat = 15,
        waveSpeed: CGFloat? = nil,
        accessibilityLabel: LocalizedStringKey = "Progress"
    ) {
        self.progress = progress.progressFraction
        self.size = size
        self.color = color
        self.trackColor = trackColor
        self.stroke = StrokeStyle(lineWidth: strokeWidth, lineCap: lineCap)
        self.trackStroke = StrokeStyle(lineWidth: trackStrokeWidth, lineCap: trackLineCap)
        self.gapSize = gapSize
        self.amplitude = amplitude
        self.wavelength = wavelength
        self.waveSpeed = waveSpeed ?? wavelength
        self.label = accessibilityLabel
    }

    public var body: some View {
        WavyRing(
            progress: progress ?? 0,
            isDeterminate: progress != nil,
            amplitude: amplitude,
            style: ExpressiveCircularWavyStyle(
                color: color ?? colors.primary,
                trackColor: trackColor ?? colors.secondaryContainer,
                stroke: stroke,
                trackStroke: trackStroke,
                gapSize: gapSize,
                wavelength: wavelength,
                waveSpeed: waveSpeed
            )
        )
        .progressRingFrame(size)
        .progressAccessibility(label: label, progress: progress)
    }
}

/// The ring at one progress. It is a view of its own so that SwiftUI can animate the progress: what
/// a `Canvas` closure has captured would jump.
private struct WavyRing: View, Animatable {
    var progress: Double
    let isDeterminate: Bool
    let amplitude: (Double) -> Double
    let style: ExpressiveCircularWavyStyle

    @State private var showing = ExpressiveWaveAmplitude()
    @State private var phase = ExpressiveWavePhase()
    @State private var wave = Kept<Int, ExpressiveCircularWave>()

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
                let crests = ExpressiveCircularWave.crests(
                    radius: (min(size.width, size.height) - style.stroke.lineWidth) / 2,
                    wavelength: style.wavelength
                )
                style.draw(
                    wave: wave.value(for: crests, ExpressiveCircularWave.init(crests:)),
                    // Twelve o'clock for one that fills, and for one that spins a quarter turn past
                    // where the flat ring is, which comes to twelve o'clock and another quarter.
                    rotation: isDeterminate ? 0 : ExpressiveCircularProgressMotion.rotation(at: time) + 90,
                    progress: isDeterminate ? progress : ExpressiveCircularProgressMotion.sweep(at: time),
                    // Compose eases the amplitude of the bars and of a ring that fills, but not of one
                    // that spins.
                    amplitude: isDeterminate ? showing.value(for: target, at: time) : target,
                    phase: phase.value(
                        at: time, speed: style.waveSpeed, over: style.wavelength * CGFloat(crests)
                    ),
                    in: context,
                    size: size
                )
            }
        }
    }
}

/// Holds on to the last thing made, for as long as it is asked for with the same key. Matching the
/// outlines of a morph is too much to do again on every frame.
final class Kept<Key: Equatable, Value> {
    private var last: (key: Key, value: Value)?

    func value(for key: Key, _ make: (Key) -> Value) -> Value {
        if let last, last.key == key { return last.value }
        let value = make(key)
        last = (key, value)
        return value
    }
}

/// What a wavy ring is drawn with.
struct ExpressiveCircularWavyStyle {
    let color: Color
    let trackColor: Color
    let stroke: StrokeStyle
    let trackStroke: StrokeStyle
    let gapSize: CGFloat
    let wavelength: CGFloat
    let waveSpeed: CGFloat

    /// - Parameters:
    ///   - rotation: how far the whole ring is turned, in degrees clockwise.
    ///   - phase: how far round the ring the wave has travelled, from 0 to 1.
    func draw(
        wave: ExpressiveCircularWave,
        rotation: Double,
        progress: Double,
        amplitude: Double,
        phase: Double,
        in context: GraphicsContext,
        size: CGSize
    ) {
        var context = context
        let middle = CGPoint(x: size.width / 2, y: size.height / 2)
        context.translateBy(x: middle.x, y: middle.y)
        context.rotate(by: .degrees(rotation))
        context.translateBy(x: -middle.x, y: -middle.y)

        let ring = wave.outline(amplitude: 0, strokeWidth: stroke.lineWidth, in: size)
        let ripple = amplitude > 0
            ? wave.outline(amplitude: amplitude, strokeWidth: stroke.lineWidth, in: size) : ring

        let track = trackSpan(progress: progress, covered: ripple.length, length: ring.length)
        context.stroke(ring.path(from: track.start, to: track.end), with: .color(trackColor), style: trackStroke)

        // The wave travels by cutting the arc from further along the outline, and turning it back by
        // as much. Its ends stay where they are and the crests go by.
        let offset = amplitude > 0 ? phase : 0
        let start = CGFloat(offset) * ripple.length
        context.translateBy(x: middle.x, y: middle.y)
        context.rotate(by: .degrees(-360 * offset))
        context.translateBy(x: -middle.x, y: -middle.y)
        context.stroke(
            ripple.path(from: start, to: start + CGFloat(progress) * ripple.length),
            with: .color(color),
            style: stroke
        )
    }

    /// The stretch of the ring that is track. The gap at each end opens along with the first of the
    /// arc, so without one the ring is whole.
    func trackSpan(progress: Double, covered: CGFloat, length: CGFloat) -> (start: CGFloat, end: CGFloat) {
        let isFlat = stroke.lineCap == .butt && trackStroke.lineCap == .butt
        let capWidth = isFlat ? 0 : max(stroke.lineWidth, trackStroke.lineWidth) / 2
        let arc = CGFloat(progress) * covered
        let spacing = min(arc, gapSize) + 2 * min(arc, capWidth)
        return (CGFloat(progress) * length + spacing, length - spacing)
    }
}
