import SwiftUI

/// The figures the progress and loading indicators share — `ProgressIndicatorDefaults` and
/// `WavyProgressIndicatorDefaults`.
public enum ExpressiveProgressDefaults {
    /// What to animate a flat or a loading indicator's progress with, so a jump from 20% to 60% is
    /// a glide — `ProgressIndicatorDefaults.ProgressAnimationSpec`, a spring with no bounce.
    ///
    /// ```swift
    /// ExpressiveLinearProgressIndicator(progress: progress)
    ///     .animation(ExpressiveProgressDefaults.animation, value: progress)
    /// ```
    public static let animation = ExpressiveSpring(dampingRatio: 1, stiffness: 50).animation

    /// The same for a wavy indicator: half a second at an even pace, so the wave is not stretched
    /// as it goes — `WavyProgressIndicatorDefaults.ProgressAnimationSpec`.
    public static let wavyAnimation = Animation.linear(duration: ExpressiveDuration.long2)

    /// How much of the wave shows at each progress — `WavyProgressIndicatorDefaults.indicatorAmplitude`.
    ///
    /// All of it, except up to 10% and from 95%, where the bar is flat: it settles as it arrives
    /// instead of stopping in the middle of a crest.
    public static func amplitude(at progress: Double) -> Double {
        progress <= 0.1 || progress >= 0.95 ? 0 : 1
    }
}

// MARK: - Shared by the indicators

extension Double {
    /// A progress that can be drawn: held to 0...1, with anything that is not a number taken as no
    /// progress. A download of zero bytes divides zero by zero, and that must not crash a bar.
    var progressFraction: Double {
        isNaN ? 0 : Swift.min(Swift.max(self, 0), 1)
    }

    /// The whole percent this progress is read out as. Android keeps 0 and 100 for the very ends,
    /// so nothing is called finished before it is.
    var progressPercent: Int {
        let fraction = progressFraction
        guard fraction > 0, fraction < 1 else { return Int(fraction) * 100 }
        return Swift.min(Swift.max(Int((fraction * 100).rounded()), 1), 99)
    }
}

extension View {
    /// `progressSemantics`: one element with a label, and the percentage when there is one.
    ///
    /// - Parameter reach: how far the element extends above and below what is drawn, without moving
    ///   anything. A bar is 4pt tall, which is little to find with a finger; Android adds 10 to each
    ///   side of it, in `IncreaseVerticalSemanticsBounds`.
    func progressAccessibility(
        label: LocalizedStringKey, progress: Double?, reach: CGFloat = 0
    ) -> some View {
        accessibilityHidden(true)
            .overlay {
                Color.clear
                    .accessibilityElement()
                    .accessibilityLabel(Text(label))
                    .accessibilityValue(progress.map {
                        Text(Double($0.progressPercent) / 100, format: .percent.precision(.fractionLength(0)))
                    } ?? Text(verbatim: ""))
                    .accessibilityAddTraits(.updatesFrequently)
                    .padding(.vertical, -reach)
                    .allowsHitTesting(false)
            }
    }
}

/// Redraws `content` on every frame, telling it how long it has been on screen.
///
/// Compose starts an indicator's loop when the indicator appears. Reading the time of day instead
/// would have it come on screen halfway across, and a short wait may show nothing else.
struct ExpressiveProgressClock<Content: View>: View {
    var isPaused = false
    @ViewBuilder let content: (_ time: TimeInterval) -> Content

    @State private var start = Date.now

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: isPaused)) { timeline in
            // A paused timeline keeps the date it stopped at.
            let now = isPaused ? Date.now : timeline.date
            content(max(now.timeIntervalSince(start), 0))
        }
        .onAppear { start = .now }
    }
}

/// The clock of a wavy indicator, which stops once there is nothing left to move.
///
/// The wave is flat at both ends of the progress, and a list of downloads that have not started
/// should not redraw every row on every frame.
struct ExpressiveWaveClock<Content: View>: View {
    /// Whether the indicator itself moves, as an indeterminate one does with or without a wave.
    let isIndeterminate: Bool
    /// What the amplitude is on its way to.
    let amplitude: Double
    let waveSpeed: CGFloat
    @ViewBuilder let content: (_ time: TimeInterval) -> Content

    @State private var isRunning = true

    var body: some View {
        ExpressiveProgressClock(isPaused: !isRunning && !isIndeterminate, content: content)
            // By the amplitude itself, as one wave that stands still may give way to another.
            .task(id: [amplitude, Double(waveSpeed)]) {
                isRunning = true
                guard !isWaving else { return }
                // Long enough for one change of amplitude to finish and another to follow it.
                try? await Task.sleep(nanoseconds: UInt64((2 * ExpressiveDuration.long2 + 0.1) * 1e9))
                if !Task.isCancelled { isRunning = false }
            }
    }

    private var isWaving: Bool { amplitude > 0 && waveSpeed > 0 }
}

/// How much of the wave is showing while it comes and goes: 500ms with the standard easing to grow,
/// 500ms with emphasized accelerate to flatten.
///
/// It is asked for on every frame, with what the amplitude should be by then. As in Compose, a
/// change that is under way finishes before the next begins, and the first amplitude is simply
/// there.
final class ExpressiveWaveAmplitude {
    private var from = 0.0
    private var to: Double?
    private var changed: TimeInterval?

    func value(for target: Double, at time: TimeInterval) -> Double {
        guard let to else {
            self.to = target
            return target
        }
        guard let changed else {
            guard to != target else { return to }
            from = to
            self.to = target
            self.changed = time
            return from
        }
        let fraction = (time - changed) / ExpressiveDuration.long2
        // Time runs backwards when an indicator reappears and its clock starts over.
        guard fraction < 1, fraction >= 0 else {
            self.changed = nil
            return value(for: target, at: time)
        }
        let easing: ExpressiveEasing = to > from ? .standard : .emphasizedAccelerate
        return from + (to - from) * easing(fraction)
    }
}

/// How far along its own length a wave has travelled, from 0 to 1.
///
/// It is asked for on every frame and goes on from where it was, so the wave does not jump when its
/// speed or its length changes.
final class ExpressiveWavePhase {
    private var phase = 0.0
    private var last: TimeInterval = 0

    /// - Parameters:
    ///   - speed: in points a second. A wave with none stands at its beginning.
    ///   - distance: how far the wave travels before it is back where it was.
    func value(at time: TimeInterval, speed: CGFloat, over distance: CGFloat) -> Double {
        let elapsed = max(time - last, 0)
        last = time
        guard speed > 0, distance > 0, distance < .infinity else {
            phase = 0
            return 0
        }
        // `MinAnimationDuration`: no faster than once in 50ms.
        let duration = max(Double(distance / speed), 0.05)
        phase = (phase + elapsed / duration).truncatingRemainder(dividingBy: 1)
        return phase
    }
}

extension GraphicsContext {
    /// A straight stroke whose ends can be in the same place: with a round or a square cap that is
    /// a dot, which a path of no length would not draw.
    func strokeLine(
        from start: CGPoint, to end: CGPoint, color: Color, style: StrokeStyle
    ) {
        guard start == end else {
            var path = Path()
            path.move(to: start)
            path.addLine(to: end)
            return stroke(path, with: .color(color), style: style)
        }
        let radius = style.lineWidth / 2
        let box = CGRect(x: start.x, y: start.y, width: 0, height: 0).insetBy(dx: -radius, dy: -radius)
        switch style.lineCap {
        case .round: fill(Path(ellipseIn: box), with: .color(color))
        case .square: fill(Path(box), with: .color(color))
        default: break
        }
    }

    /// Turns the drawing round for a right-to-left layout, about the middle of `size`. A `Canvas`
    /// does not mirror itself.
    mutating func mirror(in size: CGSize) {
        translateBy(x: size.width, y: 0)
        scaleBy(x: -1, y: 1)
    }
}
