import SwiftUI

// Ported from Compose Material3's `TimePicker.kt`: `AnalogTimePickerState`, `onTap`, `moveSelector`,
// `selectorPos` and `CircularLayout`.

/// Where things are on the dial, for one diameter. Angles are in radians from three o'clock, clockwise.
struct TimePickerDial: Equatable {
    /// `ClockDialContainerSize`, which every other length is given for.
    static let fullDiameter: CGFloat = 256
    /// `ClockDialSelectorHandleContainerSize`, and what a number is given to be tapped in.
    static let handleDiameter: CGFloat = 48
    /// `ClockDialSelectorTrackContainerWidth`. This and the dot do not shrink with a smaller dial.
    static let trackWidth: CGFloat = 2
    /// `ClockDialSelectorCenterContainerSize`.
    static let centerDiameter: CGFloat = 8

    /// The two circles the numbers are on: 1 to 12 or 0 to 11, and within them 12 to 23.
    enum Ring: Hashable {
        case outer, inner

        /// `OuterCircleToSizeRatio` and `InnerCircleToSizeRatio`.
        var ratio: CGFloat { self == .outer ? 101 / 256 : 69 / 256 }
    }

    var diameter = fullDiameter

    var scale: CGFloat { diameter / Self.fullDiameter }
    var center: CGPoint { CGPoint(x: diameter / 2, y: diameter / 2) }

    /// `MaxDistance`: nearer the middle than this is the inner ring.
    private var ringBoundary: CGFloat { 74 * scale }

    func point(at angle: Double, on ring: Ring) -> CGPoint {
        let radius = diameter * ring.ratio
        return CGPoint(x: center.x + radius * CGFloat(cos(angle)), y: center.y + radius * CGFloat(sin(angle)))
    }

    func angle(of point: CGPoint) -> Double {
        atan2(Double(point.y - center.y), Double(point.x - center.x))
    }

    func ring(at point: CGPoint) -> Ring {
        hypot(point.x - center.x, point.y - center.y) < ringBoundary ? .inner : .outer
    }

    // MARK: Between angles and times

    /// A turn, divided into the twelve hours or the sixty minutes.
    static func steps(_ field: ExpressiveTimePickerSelection) -> Int { field == .hour ? 12 : 60 }

    static func angle(of value: Int, _ field: ExpressiveTimePickerSelection) -> Double {
        let steps = steps(field)
        return Double(value % steps) * 2 * .pi / Double(steps) - .pi / 2
    }

    /// The hour, 0 to 11, or the minute nearest an angle.
    static func value(at angle: Double, _ field: ExpressiveTimePickerSelection) -> Int {
        let steps = steps(field)
        let step = ((angle + .pi / 2) * Double(steps) / (2 * .pi) + 0.5).rounded(.down)
        guard step.isFinite else { return 0 }
        return Int(step - (step / Double(steps)).rounded(.down) * Double(steps))
    }

    /// The angle a tap turns the hand to: an hour's, or that of a minute with a number at it.
    static func tapAngle(_ angle: Double, _ field: ExpressiveTimePickerSelection) -> Double {
        // Both are twelfths of a turn.
        let twelfth = Double.pi / 6
        return (angle / twelfth).rounded() * twelfth
    }

    /// The hour that an angle and a ring stand for.
    static func hour(_ value: Int, ring: Ring, is24Hour: Bool, isPM: Bool) -> Int {
        value + ((is24Hour ? ring == .inner : isPM) ? 12 : 0)
    }

    // MARK: The numbers

    struct Number: Equatable, Identifiable {
        /// What it stands for: an hour as it is written, or a minute.
        let value: Int
        let index: Int
        let ring: Ring

        var id: Int { index + (ring == .inner ? 12 : 0) }
        var angle: Double { Double(index) * .pi / 6 - .pi / 2 }
    }

    /// The numbers on the face, clockwise from the top. `Hours`, `ExtraHours` and `Minutes`.
    static func numbers(_ field: ExpressiveTimePickerSelection, is24Hour: Bool) -> [Number] {
        let outer = (0..<12).map { index -> Number in
            let value: Int
            switch field {
            case .hour: value = index == 0 && !is24Hour ? 12 : index
            case .minute: value = index * 5
            }
            return Number(value: value, index: index, ring: .outer)
        }
        guard field == .hour, is24Hour else { return outer }
        return outer + (0..<12).map { Number(value: $0 + 12, index: $0, ring: .inner) }
    }

    /// The number the hand is at, or nearest to. Half way between two minutes is the even multiple of
    /// five, which is how `kotlin.math.round` has it.
    static func selected(_ field: ExpressiveTimePickerSelection, hour: Int, minute: Int, is24Hour: Bool) -> Int {
        guard field == .minute else { return ExpressiveTimePickerState.hourForDisplay(hour, is24Hour: is24Hour) }
        return Int((Double(minute) / 5).rounded(.toNearestOrEven)) * 5 % 60
    }
}

/// The hand of the clock as a function of time, which can be asked where it is at any moment: a tap
/// that comes while it is turning sets it off again from there.
struct TimePickerHand: Equatable {
    /// Compose's `Spring.DefaultDisplacementThreshold`, in radians.
    private static let threshold = 0.01

    private(set) var target: Double
    private var origin: Double
    private var departure: Date
    private var spring: ExpressiveSpring?
    /// How long the turn takes: until the spring's envelope is within the threshold.
    private(set) var duration: TimeInterval = 0
    /// A hand that is on its way to the other half of the time, or to where it belongs after a drag,
    /// is not to be taken hold of. `MutatePriority.PreventUserInput`.
    private(set) var isProtected = false

    init(at angle: Double) {
        target = angle
        origin = angle
        departure = .distantPast
    }

    func angle(at date: Date) -> Double {
        guard let spring, isTurning(at: date) else { return target }
        let elapsed = max(date.timeIntervalSince(departure), 0)
        return target + spring.displacement(from: origin - target, velocity: 0, at: elapsed).value
    }

    func isTurning(at date: Date) -> Bool {
        spring != nil && date.timeIntervalSince(departure) < duration
    }

    /// Whether a finger gets nowhere with it for now.
    func isBusy(at date: Date) -> Bool { isProtected && isTurning(at: date) }

    /// Sets it down somewhere at once.
    mutating func move(to angle: Double) {
        self = TimePickerHand(at: angle)
    }

    /// Sets it turning the shorter way round, from a standstill whatever it was doing: Compose starts an
    /// animation that takes over from another without its speed.
    mutating func turn(to angle: Double, at date: Date, spring: ExpressiveSpring, isProtected: Bool = false) {
        let current = self.angle(at: date)
        origin = current
        target = current - Self.shortest(current - angle)
        departure = date
        self.spring = spring
        self.isProtected = isProtected
        duration = Self.duration(of: spring, over: origin - target)
    }

    /// The same difference between -π and π. Of the two ways round that are as long, it goes backwards.
    static func shortest(_ difference: Double) -> Double {
        guard difference.isFinite else { return 0 }
        let rest = difference.remainder(dividingBy: 2 * .pi)
        return rest <= -.pi ? rest + 2 * .pi : rest
    }

    /// Whether it is at, or on its way to, an angle, however many turns it has made.
    func isHeaded(for angle: Double) -> Bool { abs(Self.shortest(target - angle)) < 1e-6 }

    /// `estimateAnimationDurationMillis`, for something that starts at rest. An underdamped spring is
    /// done when the curve around its swings is within the threshold, which is later than the last time
    /// it is that far out, and it is on this that the wait before the minutes depends.
    static func duration(of spring: ExpressiveSpring, over displacement: Double) -> TimeInterval {
        let distance = abs(displacement) / threshold
        guard distance > 0, distance.isFinite, spring.stiffness > 0, spring.dampingRatio > 0 else { return 0 }
        let frequency = spring.stiffness.squareRoot()
        let seconds: Double
        if spring.dampingRatio < 1 {
            let decay = spring.dampingRatio * frequency
            let damped = frequency * (1 - spring.dampingRatio * spring.dampingRatio).squareRoot()
            seconds = log(hypot(distance, decay * distance / damped)) / decay
        } else {
            // It only ever comes nearer. Compose finds the moment by Newton's method.
            var (low, high) = (0.0, 1.0)
            while high < 60, abs(spring.displacement(from: distance, velocity: 0, at: high).value) > 1 { high *= 2 }
            for _ in 0..<40 {
                let middle = (low + high) / 2
                if abs(spring.displacement(from: distance, velocity: 0, at: middle).value) > 1 { low = middle } else { high = middle }
            }
            seconds = high
        }
        // Compose counts in whole milliseconds.
        return max((seconds * 1000).rounded(.down) / 1000, 0)
    }
}
