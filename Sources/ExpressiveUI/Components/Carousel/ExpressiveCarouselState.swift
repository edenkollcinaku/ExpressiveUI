import Combine
import CoreGraphics

/// Where a carousel is, and the way to move it. A port of Compose's `CarouselState`.
///
/// Keep one as a `@StateObject` and hand it to the carousel:
///
/// ```swift
/// @StateObject private var carousel = ExpressiveCarouselState()
///
/// ExpressiveCarousel(photos, layout: .multiBrowse(), state: carousel) { photo in
///     Button { carousel.animateScrollToItem(photo.index) } label: { PhotoView(photo) }
/// }
/// ```
///
/// A carousel that is not given one makes its own.
@MainActor
public final class ExpressiveCarouselState: ObservableObject {
    /// The item closest to where it comes to rest: the one in focus.
    ///
    /// Setting it scrolls there, so `$carousel.currentItem` can be bound to a page control or a
    /// stepper.
    public var currentItem: Int {
        get { publishedItem }
        set {
            guard newValue != publishedItem || isScrollInProgress else { return }
            animateScrollToItem(newValue)
        }
    }

    /// Whether the carousel is moving, under a finger or by itself.
    @Published public private(set) var isScrollInProgress = false

    /// How far ``currentItem`` is from where it comes to rest, as a share of one item: from -0.5, with
    /// the item before it about to take over, to 0.5, with the item after.
    ///
    /// It changes on every frame of a scroll and does not announce it, so that a view holding the state
    /// is only drawn again when there is another item to talk about.
    public var currentItemOffsetFraction: CGFloat {
        min(max(scroller.position.fraction, -0.5), 0.5)
    }

    @Published private var publishedItem: Int
    let scroller: CarouselScroller

    /// - Parameters:
    ///   - currentItem: The item to start at.
    ///   - currentItemOffsetFraction: How far off its resting place to start, from -0.5 to 0.5. With
    ///     both of these saved and handed back, a carousel returns to exactly where it was.
    public init(currentItem: Int = 0, currentItemOffsetFraction: CGFloat = 0) {
        let position = CarouselPosition(
            item: max(currentItem, 0),
            fraction: currentItemOffsetFraction.isFinite ? min(max(currentItemOffsetFraction, -0.5), 0.5) : 0
        )
        publishedItem = position.item
        scroller = CarouselScroller(position: position)
        scroller.onChange = { [weak self] in self?.update() }
    }

    /// Puts `item` in focus at once. An item past either end of the list is taken to be the last or
    /// the first.
    ///
    /// This and ``animateScrollToItem(_:spring:)`` do nothing while a finger is on the carousel: the
    /// finger comes first, as it does in Compose.
    public func scrollToItem(_ item: Int) {
        scroller.jump(to: item)
    }

    /// Scrolls to `item`, with the items on the way resizing as they pass.
    ///
    /// - Parameter spring: Compose's `spring()` unless told otherwise, which arrives in about a fifth
    ///   of a second and does not overshoot.
    public func animateScrollToItem(
        _ item: Int,
        spring: ExpressiveSpring = ExpressiveSpring(dampingRatio: 1, stiffness: 1500)
    ) {
        scroller.animate(to: item, spring: spring)
    }

    private func update() {
        if publishedItem != scroller.position.item { publishedItem = scroller.position.item }
        let isScrolling = scroller.isDragging || scroller.isMoving
        if isScrollInProgress != isScrolling { isScrollInProgress = isScrolling }
    }
}

/// What a carousel does when it is let go of. Compose's `CarouselDefaults` fling behaviours.
public struct ExpressiveCarouselFling: Equatable, Sendable {
    enum Behavior: Equatable, Sendable {
        case singleAdvance, multiBrowse, noSnap
    }

    let behavior: Behavior
    let snapSpring: ExpressiveSpring

    /// Goes on to the next item and no further, however hard the fling. What multi-browse and hero
    /// carousels do. `singleAdvanceFlingBehavior`.
    public static let singleAdvance = singleAdvance(spring: defaultSnapSpring)
    /// Goes past as many items as the fling has the speed for, and lands on one.
    /// `multiBrowseFlingBehavior`.
    public static let multiBrowse = multiBrowse(spring: defaultSnapSpring)
    /// Glides until it runs out of speed, and stops wherever that is. What uncontained carousels do.
    /// `noSnapFlingBehavior`.
    public static let noSnap = ExpressiveCarouselFling(behavior: .noSnap, snapSpring: defaultSnapSpring)

    /// ``singleAdvance``, landing with a spring of your own.
    public static func singleAdvance(spring: ExpressiveSpring) -> ExpressiveCarouselFling {
        ExpressiveCarouselFling(behavior: .singleAdvance, snapSpring: spring)
    }

    /// ``multiBrowse``, landing with a spring of your own.
    public static func multiBrowse(spring: ExpressiveSpring) -> ExpressiveCarouselFling {
        ExpressiveCarouselFling(behavior: .multiBrowse, snapSpring: spring)
    }

    /// `Spring.StiffnessMediumLow`, without a bounce.
    static let defaultSnapSpring = ExpressiveSpring(dampingRatio: 1, stiffness: 400)
}
