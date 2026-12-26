import QuartzCore
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Turns the months: the finger, the fling and the arrows. The `LazyListState` of a `DatePicker`.
///
/// The movement itself is a carousel's, whose items here are as wide as the picker. This says which
/// month that amounts to, and only speaks up when the answer changes, so the row of buttons over the
/// calendar is not drawn again for every frame of a swipe.
@MainActor
final class DatePickerPager: ObservableObject {
    let scroller: CarouselScroller
    /// Whether there is a month to go to, either way.
    @Published private(set) var canGoBack = false
    @Published private(set) var canGoForward = false

    /// How many months after the first the one on show is. `firstVisibleItemIndex`.
    private(set) var index: Int
    var onTurn: (Int) -> Void = { _ in }

    init(index: Int, count: Int, now: @escaping () -> TimeInterval = CACurrentMediaTime) {
        self.index = index
        scroller = CarouselScroller(position: CarouselPosition(item: index), now: now)
        canGoBack = index > 0
        canGoForward = index < count - 1
        scroller.landsOnNearest = true
        scroller.onChange = { [weak self] in self?.update() }
    }

    /// So many months, each as wide as there is room for.
    static func metrics(width: CGFloat, count: Int) -> CarouselMetrics {
        CarouselMetrics(
            .uncontained(itemWidth: width), width: width, itemSpacing: 0, leadingPadding: 0, trailingPadding: 0,
            itemCount: count
        )
    }

    /// `spring()`, which `animateScrollToItem` uses.
    private static let arrowSpring = ExpressiveSpring(dampingRatio: 1, stiffness: 1500)

    /// One month on or back, from the arrows. A second tap before it has arrived begins again from where
    /// it has got to, so tapping fast does not run ahead of what can be seen.
    func turn(by months: Int) {
        scroller.animate(to: index + months, spring: Self.arrowSpring)
    }

    /// Shows a month at once, as after choosing a year.
    func show(_ index: Int) {
        guard index != self.index || scroller.position.fraction != 0 else { return }
        scroller.jump(to: index)
        update()
    }

    var isMoving: Bool { scroller.isMoving || scroller.isDragging }

    /// The month whose any part is still at the leading edge. Going forwards that is the old one until
    /// the new one has arrived, and going back it is the new one at once.
    static func firstVisible(_ position: CarouselPosition, width: CGFloat) -> Int {
        // Half a pixel, or a rounding would name the month before.
        position.fraction * width < -0.25 ? position.item - 1 : position.item
    }

    private func update() {
        let metrics = scroller.metrics
        guard !metrics.isEmpty else { return }
        let index = min(max(Self.firstVisible(scroller.position, width: metrics.stride), 0), metrics.itemCount - 1)
        // By the month on show, so going back to the first one ends it as soon as that comes into view.
        let back = index > 0, forward = index < metrics.itemCount - 1
        if back != canGoBack { canGoBack = back }
        if forward != canGoForward { canGoForward = forward }
        guard index != self.index else { return }
        self.index = index
        onTurn(index)
    }
}

/// The months as they are asked for, each worked out once however many frames it is on screen for.
@MainActor
final class DatePickerMonths {
    private let make: (Int) -> DatePickerMonthModel
    private var made: [Int: DatePickerMonthModel] = [:]

    init(_ make: @escaping (Int) -> DatePickerMonthModel) { self.make = make }

    subscript(index: Int) -> DatePickerMonthModel {
        if let month = made[index] { return month }
        let month = make(index)
        made[index] = month
        return month
    }
}

/// The months side by side, one in view. `HorizontalMonthsList`.
struct DatePickerMonthPages: View {
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.expressiveMotion) private var motion
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.isScrollEnabled) private var isScrollEnabled

    let pager: DatePickerPager
    let count: Int
    let months: DatePickerMonths
    let theme: DatePickerTheme
    let action: DatePickerAction
    let focus: FocusState<DatePickerDay?>.Binding

    var body: some View {
        GeometryReader { space in
            Viewport(
                scroller: pager.scroller,
                metrics: DatePickerPager.metrics(width: space.size.width, count: count),
                // `snapFlingBehavior` with a spring of its own, which goes no further than the next month.
                fling: .singleAdvance(spring: motion.defaultEffectsSpring),
                isRightToLeft: layoutDirection == .rightToLeft,
                isEnabled: isEnabled && isScrollEnabled,
                page: page
            )
        }
        .frame(height: DatePickerMetrics.monthHeight)
    }

    private func page(_ index: Int, isShown: Bool) -> some View {
        DatePickerMonthView(model: months[index], theme: theme, action: action, focus: focus)
            .equatable()
            .environment(\.layoutDirection, layoutDirection)
            .allowsHitTesting(isShown)
            .expressiveAccessibilityHidden(!isShown)
    }

    private struct Viewport<Page: View>: View {
        @ObservedObject var scroller: CarouselScroller
        let metrics: CarouselMetrics
        let fling: ExpressiveCarouselFling
        let isRightToLeft: Bool
        let isEnabled: Bool
        let page: (Int, Bool) -> Page

        var body: some View {
            let offset = scroller.offset(in: metrics)
            let width = metrics.stride

            ZStack(alignment: .topLeading) {
                ForEach(built(at: offset), id: \.self) { index in
                    let origin = CGFloat(index) * width - offset
                    page(index, abs(origin) < width - 0.25)
                        .frame(width: width)
                        .offset(x: isRightToLeft ? -origin : origin)
                }
            }
            .frame(width: width, alignment: .topLeading)
            .scaleEffect(
                x: CarouselStretch.scale(pull: scroller.pull, width: width),
                anchor: (scroller.pull < 0) == isRightToLeft ? .trailing : .leading
            )
            // Every step is where it should be already, whatever a parent wants animated.
            .animation(nil, value: scroller.position)
            .animation(nil, value: scroller.pull)
            // Placed by numbers, so placed from the left in either direction.
            .environment(\.layoutDirection, .leftToRight)
            .clipped()
            .contentShape(Rectangle())
            .overlay {
                ExpressiveOnScreen {
                    CarouselScrollInput(scroller: scroller, isEnabled: isEnabled, isRightToLeft: isRightToLeft)
                }
                .accessibilityHidden(true)
            }
            .onAppear {
                scroller.fling = fling
                scroller.layOut(metrics)
            }
            .onChange(of: metrics) { scroller.layOut($0) }
            .onChange(of: fling) { scroller.fling = $0 }
        }

        /// The month in view and one either side of it, ready before the finger brings it in.
        private func built(at offset: CGFloat) -> Range<Int> {
            let visible = metrics.visibleItems(at: offset)
            guard !visible.isEmpty else { return 0..<0 }
            return max(visible.lowerBound - 1, 0)..<min(visible.upperBound + 1, metrics.itemCount)
        }
    }
}
