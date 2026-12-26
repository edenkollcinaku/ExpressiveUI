import SwiftUI

/// Material 3's loading indicator: a shape that spins while morphing through a sequence of others.
///
/// ```swift
/// ExpressiveLoadingIndicator()                 // spins until it goes away
/// ExpressiveLoadingIndicator(progress: 0.4)    // morphs by how far along you are
/// ```
///
/// Contained, it sits on a `primaryContainer` circle — Compose's `ContainedLoadingIndicator`:
///
/// ```swift
/// ExpressiveLoadingIndicator(contained: true)
/// ```
///
/// Two things are happening at once, and they are deliberately out of step: the whole shape turns
/// once every 4.666 seconds at a constant rate, while every 650ms it springs into the next shape in
/// the sequence *and* adds a quarter turn of its own. The spring is cut off before it has settled,
/// so the indicator keeps arriving somewhere, resting, and setting off again, which is what stops it
/// reading as a mechanical spinner.
public struct ExpressiveLoadingIndicator: View {
    @Environment(\.expressiveColors) private var colors

    private let progress: Double?
    private let shapes: [ExpressiveRoundedPolygon]
    private let contained: Bool
    private let size: CGFloat
    private let color: Color?
    private let containerColor: Color?
    private let containerShape: ExpressiveAnyShape
    private let label: LocalizedStringKey
    /// A turn on top of the one the progress brings, in degrees clockwise.
    var extraTurn = 0.0

    /// `LoadingIndicatorDefaults.IndeterminateIndicatorPolygons`, in Material's own order.
    public static let indeterminateShapes: [ExpressiveRoundedPolygon] = [
        ExpressiveMaterialShapes.softBurst,
        ExpressiveMaterialShapes.cookie9Sided,
        ExpressiveMaterialShapes.pentagon,
        ExpressiveMaterialShapes.pill,
        ExpressiveMaterialShapes.sunny,
        ExpressiveMaterialShapes.cookie4Sided,
        ExpressiveMaterialShapes.oval
    ]

    /// `LoadingIndicatorDefaults.DeterminateIndicatorPolygons`: a circle opening into a soft burst.
    ///
    /// The circle is turned by half of one of the burst's ten points, so that its corners are where
    /// the points come out and the burst opens straight.
    public static let determinateShapes: [ExpressiveRoundedPolygon] = [
        ExpressiveMaterialShapes.circle.transformed { $0.rotated(byDegrees: 360 / 20) },
        ExpressiveMaterialShapes.softBurst
    ]

    /// The indeterminate indicator: morphs through `shapes` for as long as it is on screen.
    ///
    /// - Parameters:
    ///   - shapes: what it goes through, and round again. Two or more.
    ///   - contained: whether it sits on a container.
    ///   - size: across the container, and the shape in proportion. A smaller frame makes it
    ///     smaller, but a larger one does not make it larger.
    ///   - color: the shape. `primary` when `nil`, and `onPrimaryContainer` in a container.
    ///   - containerColor: what it sits on when it is contained. `primaryContainer` when `nil`.
    ///   - containerShape: the outline of that.
    ///   - accessibilityLabel: what VoiceOver calls it.
    public init(
        shapes: [ExpressiveRoundedPolygon] = ExpressiveLoadingIndicator.indeterminateShapes,
        contained: Bool = false,
        size: CGFloat = 48,
        color: Color? = nil,
        containerColor: Color? = nil,
        containerShape: any Shape = ExpressiveCornerShape(.full),
        accessibilityLabel: LocalizedStringKey = "Loading"
    ) {
        self.progress = nil
        self.shapes = shapes
        self.contained = contained
        self.size = size
        self.color = color
        self.containerColor = containerColor
        self.containerShape = ExpressiveAnyShape(containerShape)
        self.label = accessibilityLabel
    }

    /// The determinate indicator: its place in the sequence *is* the progress, and it turns
    /// anticlockwise through half a revolution on the way.
    ///
    /// Change the progress inside an animation, ``ExpressiveProgressDefaults/animation`` for
    /// Material's own, and the shape glides to it.
    ///
    /// - Parameters:
    ///   - progress: from 0 to 1. Anything outside is held to it, and NaN counts as 0.
    ///   - shapes: the first at 0 and the last at 1. Two or more.
    ///   - contained: whether it sits on a container.
    ///   - size: across the container, and the shape in proportion. A smaller frame makes it
    ///     smaller, but a larger one does not make it larger.
    ///   - color: the shape. `primary` when `nil`, and `onPrimaryContainer` in a container.
    ///   - containerColor: what it sits on when it is contained. `primaryContainer` when `nil`.
    ///   - containerShape: the outline of that.
    ///   - accessibilityLabel: what VoiceOver calls it. The percentage is read after it.
    public init(
        progress: Double,
        shapes: [ExpressiveRoundedPolygon] = ExpressiveLoadingIndicator.determinateShapes,
        contained: Bool = false,
        size: CGFloat = 48,
        color: Color? = nil,
        containerColor: Color? = nil,
        containerShape: any Shape = ExpressiveCornerShape(.full),
        accessibilityLabel: LocalizedStringKey = "Loading"
    ) {
        self.progress = progress.progressFraction
        self.shapes = shapes
        self.contained = contained
        self.size = size
        self.color = color
        self.containerColor = containerColor
        self.containerShape = ExpressiveAnyShape(containerShape)
        self.label = accessibilityLabel
    }

    /// The indeterminate indicator, through shapes in the form it took before there were
    /// ``ExpressiveRoundedPolygon``s.
    public init(shapes: [ExpressiveMaterialShape], contained: Bool = false) {
        self.init(shapes: shapes.map(\.polygon), contained: contained)
    }

    /// The determinate indicator, through shapes in the form it took before there were
    /// ``ExpressiveRoundedPolygon``s.
    public init(progress: Double, shapes: [ExpressiveMaterialShape], contained: Bool = false) {
        self.init(progress: progress, shapes: shapes.map(\.polygon), contained: contained)
    }

    public var body: some View {
        Group {
            if let progress {
                DeterminateShape(progress: progress, extraTurn: extraTurn, shapes: shapes, color: shapeColor)
            } else {
                IndeterminateShape(shapes: shapes, color: shapeColor)
            }
        }
        .background(contained ? containerColor ?? colors.primaryContainer : .clear)
        .clipShape(containerShape)
        .progressRingFrame(size)
        .progressAccessibility(label: label, progress: progress)
    }

    private var shapeColor: Color {
        color ?? (contained ? colors.onPrimaryContainer : colors.primary)
    }
}

// MARK: - Drawing

/// The shape at one progress. It is a view of its own so that SwiftUI can animate the progress: what
/// a `Canvas` closure has captured would jump.
private struct DeterminateShape: View, Animatable {
    var progress: Double
    let extraTurn: Double
    let shapes: [ExpressiveRoundedPolygon]
    let color: Color

    @State private var sequence = Kept<[ExpressiveRoundedPolygon], ExpressiveLoadingSequence>()

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        Canvas { context, size in
            sequence.value(for: shapes) { ExpressiveLoadingSequence($0, isCircular: false) }
                .draw(
                    .determinate(progress.progressFraction, extraTurn: extraTurn), color: color, in: context, size: size
                )
        }
    }
}

private struct IndeterminateShape: View {
    let shapes: [ExpressiveRoundedPolygon]
    let color: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sequence = Kept<[ExpressiveRoundedPolygon], ExpressiveLoadingSequence>()

    var body: some View {
        ExpressiveProgressClock { time in
            Canvas { context, size in
                // Someone who has asked for less motion still needs to know it is working, so the
                // sequence keeps going and the spinning stops.
                sequence.value(for: shapes) { ExpressiveLoadingSequence($0, isCircular: true) }
                    .draw(.indeterminate(at: time, isTurning: !reduceMotion), color: color, in: context, size: size)
            }
        }
    }
}

/// The morphs between the shapes of an indicator, and the size they are drawn at.
struct ExpressiveLoadingSequence {
    let morphs: [ExpressiveMorph]
    /// How large the unit square the shapes live in is drawn, as a fraction of the container.
    let scale: Double

    /// - Parameter isCircular: whether there is a morph from the last shape back to the first.
    init(_ shapes: [ExpressiveRoundedPolygon], isCircular: Bool) {
        let normalised = shapes.map { $0.normalized() }
        var morphs = zip(normalised, normalised.dropFirst()).map { ExpressiveMorph(from: $0, to: $1) }
        // One shape on its own has only itself to turn into.
        if let first = normalised.first, let last = normalised.last, isCircular || morphs.isEmpty {
            morphs.append(ExpressiveMorph(from: last, to: first))
        }
        self.morphs = morphs

        // `calculateScaleFactor`: small enough that the shape which reaches furthest out from its
        // centre stays inside the 38pt the indicator has, however it is turned.
        let fit = shapes.reduce(1.0) { fit, shape in
            let box = shape.approximateBounds()
            let reach = shape.maxBounds()
            guard reach.maxX > reach.minX else { return fit }
            return min(fit, max(
                (box.maxX - box.minX) / (reach.maxX - reach.minX),
                (box.maxY - box.minY) / (reach.maxY - reach.minY)
            ))
        }
        // `LoadingIndicatorTokens.ActiveSize` in `ContainerWidth`.
        scale = fit * 38 / 48
    }

    func draw(_ moment: ExpressiveLoadingMoment, color: Color, in context: GraphicsContext, size: CGSize) {
        guard !morphs.isEmpty else { return }
        let (index, progress) = moment.place(among: morphs.count)
        let side = min(size.width, size.height) * scale
        let middle = CGPoint(x: size.width / 2, y: size.height / 2)
        // Centred again on every frame, as Compose does, for the outline does not grow evenly.
        let outline = morphs[index].cubics(at: progress).filling(CGRect(
            x: middle.x - side / 2, y: middle.y - side / 2, width: side, height: side
        ))

        var context = context
        context.translateBy(x: middle.x, y: middle.y)
        context.rotate(by: .degrees(moment.rotation))
        context.translateBy(x: -middle.x, y: -middle.y)
        context.fill(Path(outline: outline), with: .color(color))
    }
}

/// How far a loading indicator has got: which morph it is in, how far into it, and which way up.
struct ExpressiveLoadingMoment {
    /// How many morphs have gone by, and how far into this one it is. A spring takes it past 1.
    private let step: Int?
    private let progress: Double
    /// In degrees clockwise.
    let rotation: Double

    /// `GlobalRotationDurationMillis` and `MorphIntervalMillis`.
    private static let rotationPeriod = 4.666
    static let morphInterval = 0.650

    static func determinate(_ progress: Double, extraTurn: Double = 0) -> ExpressiveLoadingMoment {
        ExpressiveLoadingMoment(step: nil, progress: progress, rotation: extraTurn - progress * 180)
    }

    static func indeterminate(at time: TimeInterval, isTurning: Bool = true) -> ExpressiveLoadingMoment {
        let step = Int(time / morphInterval)
        let progress = spring(at: time - Double(step) * morphInterval)
        // The steady turn, plus the quarter each morph brings with it. The first morph already has
        // one behind it.
        let turned = time / rotationPeriod * 360 + (Double(step + 1) + progress) * 90
        return ExpressiveLoadingMoment(
            step: step, progress: progress, rotation: isTurning ? turned.truncatingRemainder(dividingBy: 360) : 0
        )
    }

    /// The morph this is in, and how far into it.
    func place(among count: Int) -> (index: Int, progress: Double) {
        if let step { return (step % count, progress) }
        let along = progress * Double(count)
        // At exactly 1 the fraction would come round to 0, and snap back to the shape before.
        guard along < Double(count) else { return (count - 1, 1) }
        return (Int(along), along.truncatingRemainder(dividingBy: 1))
    }

    /// Where the morph's spring has got to, `time` seconds after it was let go.
    ///
    /// Spelled out rather than handed to `Animation.spring`, because the indicator is drawn from a
    /// clock: at any instant it has to be able to say where the morph is.
    static func spring(at time: Double) -> Double {
        let damping = 0.6
        let omega = 200.0.squareRoot()
        let damped = omega * (1 - damping * damping).squareRoot()
        // Compose calls a spring finished once it cannot stray further than its threshold, and this
        // one has a threshold of 0.1. That is 0.298 seconds in, a little past the shape it was going
        // to, and from there it snaps to the shape and rests until the next.
        let finished = log(1 / (0.1 * (1 - damping * damping).squareRoot())) / (damping * omega)
        guard time < finished else { return 1 }
        let decay = exp(-damping * omega * time)
        return 1 - decay * (cos(damped * time) + (damping * omega / damped) * sin(damped * time))
    }
}
