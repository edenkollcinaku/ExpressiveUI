import Foundation

// The snapping is ported from Compose Foundation's `PagerDefaults.flingBehavior` and
// `calculateFinalSnappingBound`, which is what `ScrollField` scrolls with.

/// Where the wheel is and where it is going.
///
/// Positions are counted in values, with no end either way. A whole number is a value in the middle
/// of the field, and which one it is comes from what is left after dividing by how many there are.
struct ExpressiveScrollFieldWheel: Equatable {
    /// `ScrollFieldDefaults.ScrollFieldHeight`.
    static let fieldHeight: CGFloat = 200
    /// A third of that, whatever height the field is given.
    static let pageLength = fieldHeight / 3
    /// `PagerDefaults`' snap spring: `StiffnessMediumLow`, without a bounce.
    static let snapStiffness = 400.0
    /// `animateScrollToPage`'s: a plain `spring()`, which is `StiffnessMedium`.
    static let scrollStiffness = 1500.0
    /// `MinFlingVelocityDp`, in points a second.
    static let minFlingVelocity = 400.0
    /// `MaxPagesForAnimateScroll`: further than this, the wheel jumps most of the way first.
    static let longestGlide = 3.0

    let count: Int
    private var resting: Double
    private var glide: ExpressiveScrollFieldGlide?

    init(option: Int, of count: Int) {
        self.count = max(count, 1)
        resting = Double(min(max(option, 0), self.count - 1))
    }

    var isGliding: Bool { glide != nil }

    /// The value the wheel stops at, or is at. `ScrollFieldState.targetOption`, before the division.
    var targetPage: Int { Int((glide?.target ?? resting).rounded()) }

    func position(at date: Date) -> Double {
        glide?.position(at: date) ?? resting
    }

    func hasArrived(at date: Date) -> Bool {
        glide?.hasArrived(at: date) ?? false
    }

    func option(of page: Int) -> Int {
        let rest = page % count
        return rest < 0 ? rest + count : rest
    }

    /// The page that shows `option`, on the same turn of the wheel as `page`. `calculateTargetPage`.
    func page(of option: Int, near page: Int) -> Int {
        page + min(max(option, 0), count - 1) - self.option(of: page)
    }

    mutating func rest(at position: Double) {
        resting = position
        glide = nil
    }

    mutating func glide(to page: Int, spring stiffness: Double, velocity: Double = 0, at date: Date) {
        let target = Double(page)
        var start = position(at: date)
        guard start != target else { return rest(at: target) }
        if abs(target - start) > Self.longestGlide {
            start = target - Self.longestGlide * (target > start ? 1 : -1)
        }
        glide = ExpressiveScrollFieldGlide(start: start, target: target, velocity: velocity, stiffness: stiffness, began: date)
    }

    /// Where a wheel that has been let go of comes to rest.
    ///
    /// A flick goes on to the next value in its direction, and never to the one after it, however
    /// hard it was. Without one, the wheel goes on if the finger has gone more than half way past the
    /// last value it crossed, counting from where the finger landed, and otherwise goes back.
    ///
    /// - Parameters:
    ///   - position: Where the wheel is.
    ///   - travel: How far the finger has gone since it landed, in values. Positive goes up the count.
    ///   - velocity: In points a second, the same way round.
    static func snapPage(from position: Double, travel: Double, velocity: Double) -> Int {
        // A thousandth of a value short of one is on it.
        let settled = (position * 1000).rounded() / 1000
        let next = Int(settled.rounded(.up)), previous = Int(settled.rounded(.down))
        guard velocity.isFinite, abs(velocity) < minFlingVelocity else {
            return velocity > 0 ? next : previous
        }
        let isForward = travel > 0
        let distance = abs(travel)
        if distance - distance.rounded(.down) > 0.5 { return isForward ? next : previous }
        if distance >= 0.5 { return isForward ? previous : next }
        return Int(settled.rounded())
    }
}

/// A critically damped spring from one position to another. Both of the wheel's are: it never passes
/// the value it stops at.
struct ExpressiveScrollFieldGlide: Equatable {
    let start: Double
    let target: Double
    /// In positions a second.
    let velocity: Double
    let stiffness: Double
    let began: Date

    func position(at date: Date) -> Double {
        let time = max(date.timeIntervalSince(began), 0)
        let frequency = stiffness.squareRoot()
        let distance = start - target
        let left = (distance + (velocity + frequency * distance) * time) * exp(-frequency * time)
        // Thrown hard enough, even this spring would go past. `coerceToTarget` stops it there.
        return (left > 0) == (distance > 0) ? target + left : target
    }

    /// Within a tenth of a point, near enough.
    func hasArrived(at date: Date) -> Bool {
        abs(position(at: date) - target) < 0.0015
    }
}

/// A finger on the wheel.
struct ExpressiveScrollFieldDrag: Equatable {
    /// Where the wheel was when the finger took hold.
    let start: Double
}

/// What a finger has to travel before it is dragging and not tapping. Compose's `touchSlop`.
///
/// The wheel stands still for it and is never given it back, so it stays that far behind the finger.
struct ExpressiveTouchSlop: Equatable {
    static let length: CGFloat = 8

    /// None, for a trackpad.
    private var offset: CGFloat = 0

    init() {}

    init(crossedAt travel: CGFloat) {
        offset = travel < 0 ? -Self.length : Self.length
    }

    func distance(after travel: CGFloat) -> CGFloat { travel - offset }
}
