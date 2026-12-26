import SwiftUI

/// How a carousel arranges its items. Each of these is one of Compose's `Horizontal…Carousel`s.
public struct ExpressiveCarouselLayout: Equatable, Sendable {
    private enum Arrangement: Equatable, Sendable {
        case multiBrowse(preferredItemWidth: CGFloat, minSmallItemWidth: CGFloat, maxSmallItemWidth: CGFloat)
        case uncontained(itemWidth: CGFloat)
        case centeredHero(preferredItemWidth: CGFloat?, minSmallItemWidth: CGFloat, maxSmallItemWidth: CGFloat)
    }

    private let arrangement: Arrangement

    /// Large items, then a medium one, then a small one, for looking through many things at once.
    /// `HorizontalMultiBrowseCarousel`.
    ///
    /// - Parameters:
    ///   - preferredItemWidth: How wide the large items would like to be. A suggestion: whole items
    ///     have to fill the carousel exactly, and this bends until they do.
    ///   - minSmallItemWidth: The narrowest a small item may be made to fit.
    ///   - maxSmallItemWidth: The widest one may be made.
    public static func multiBrowse(
        preferredItemWidth: CGFloat = 186,
        minSmallItemWidth: CGFloat = 40,
        maxSmallItemWidth: CGFloat = 56
    ) -> ExpressiveCarouselLayout {
        ExpressiveCarouselLayout(
            arrangement: .multiBrowse(
                preferredItemWidth: preferredItemWidth,
                minSmallItemWidth: minSmallItemWidth.asLength,
                maxSmallItemWidth: max(minSmallItemWidth.asLength, maxSmallItemWidth.asLength)
            )
        )
    }

    /// Items of one width that run past the edge, and the only layout that comes to rest between two
    /// of them. `HorizontalUncontainedCarousel`.
    public static func uncontained(itemWidth: CGFloat) -> ExpressiveCarouselLayout {
        ExpressiveCarouselLayout(arrangement: .uncontained(itemWidth: itemWidth))
    }

    /// One large item in the middle with a small one either side of it, for a few things worth looking
    /// at one by one. `HorizontalCenteredHeroCarousel`.
    ///
    /// - Parameters:
    ///   - preferredItemWidth: The widest the large item may be. Left nil it takes all the small ones
    ///     leave it; given, a wide carousel fits more than one large item in the middle.
    ///   - minSmallItemWidth: The narrowest a small item may be made to fit.
    ///   - maxSmallItemWidth: The widest one may be made.
    public static func centeredHero(
        preferredItemWidth: CGFloat? = nil,
        minSmallItemWidth: CGFloat = 40,
        maxSmallItemWidth: CGFloat = 56
    ) -> ExpressiveCarouselLayout {
        ExpressiveCarouselLayout(
            arrangement: .centeredHero(
                preferredItemWidth: preferredItemWidth,
                minSmallItemWidth: minSmallItemWidth.asLength,
                maxSmallItemWidth: max(minSmallItemWidth.asLength, maxSmallItemWidth.asLength)
            )
        )
    }

    /// Uncontained items have no arrangement to land in, so nothing makes them.
    var defaultFling: ExpressiveCarouselFling {
        if case .uncontained = arrangement { return .noSnap }
        return .singleAdvance
    }

    func keylines(width: CGFloat, itemSpacing: CGFloat, itemCount: Int) -> CarouselKeylineList {
        switch arrangement {
        case let .multiBrowse(preferredItemWidth, minSmallItemWidth, maxSmallItemWidth):
            return multiBrowseKeylineList(
                carouselMainAxisSize: width,
                preferredItemSize: preferredItemWidth,
                itemSpacing: itemSpacing,
                itemCount: itemCount,
                minSmallItemSize: minSmallItemWidth,
                maxSmallItemSize: maxSmallItemWidth
            )
        case let .uncontained(itemWidth):
            return uncontainedKeylineList(
                carouselMainAxisSize: width,
                itemSize: itemWidth,
                itemSpacing: itemSpacing
            )
        case let .centeredHero(preferredItemWidth, minSmallItemWidth, maxSmallItemWidth):
            return heroKeylineList(
                carouselMainAxisSize: width,
                preferredItemSize: preferredItemWidth,
                itemSpacing: itemSpacing,
                itemCount: itemCount,
                isCentered: true,
                minSmallItemSize: minSmallItemWidth,
                maxSmallItemSize: maxSmallItemWidth
            )
        }
    }
}

/// Material 3's carousel: a row that scrolls sideways, and whose items change size as they pass
/// through it.
///
/// ```swift
/// ExpressiveCarousel(photos, layout: .multiBrowse(preferredItemWidth: 186)) { photo in
///     Image(photo.name).resizable().scaledToFill()
/// }
/// .frame(height: 205)
/// ```
///
/// There are three ways to arrange the items, in ``ExpressiveCarouselLayout``. Give the carousel a
/// height; it takes the width it is offered.
///
/// The arrangement is not laid out item by item. The viewport owns a list of keylines, which are
/// positions with sizes attached, and an item takes whichever size belongs to wherever it has scrolled
/// to. It is masked to that size rather than scaled, so a photo is uncovered instead of squashed.
/// Scrolling to either end goes through a series of shifted arrangements, so that the first and last
/// items can still reach full size at the edges. See ``CarouselStrategy``.
///
/// To scroll it from code or to know which item is in focus, hand it an ``ExpressiveCarouselState``.
/// SwiftUI's own `scrollDisabled(_:)` leaves scrolling to that alone, as `userScrollEnabled` does in
/// Compose.
public struct ExpressiveCarousel<Data: RandomAccessCollection, Content: View>: View
where Data.Element: Identifiable {
    private let data: Data
    private let layout: ExpressiveCarouselLayout
    private let state: ExpressiveCarouselState?
    private let itemSpacing: CGFloat
    private let contentPadding: EdgeInsets
    private let itemCornerRadius: CGFloat
    private let fling: ExpressiveCarouselFling
    private let accessibilityItemLabel: (Int, Int) -> Text
    private let readsInfo: Bool
    private let content: (Data.Element, ExpressiveCarouselItemInfo) -> Content

    @StateObject private var ownState = ExpressiveCarouselState()

    /// A carousel whose items read their own size, and the part of them that shows, while they scroll.
    ///
    /// - Parameters:
    ///   - layout: How the items are arranged.
    ///   - state: Where the carousel is, to scroll it from code or to start at another item.
    ///   - itemSpacing: The gap between two items. Compose leaves it at 0 for the caller to set, and
    ///     8 is what each of its samples sets it to.
    ///   - contentPadding: Room around the items. The leading and trailing part of it is there at the
    ///     two ends of the list and scrolls away in between.
    ///   - itemCornerRadius: Rounds whatever is showing of an item. 28 is Material's extra large
    ///     corner. Use 0 to give the items a shape of your own with
    ///     ``SwiftUI/View/expressiveCarouselMaskClip(_:)``.
    ///   - fling: What happens when it is let go of. Leave it nil for what goes with the layout:
    ///     ``ExpressiveCarouselFling/noSnap`` for uncontained items, and
    ///     ``ExpressiveCarouselFling/singleAdvance`` for the other two.
    ///   - accessibilityItemLabel: What VoiceOver says on reaching an item, before the item itself,
    ///     given its number and how many there are.
    public init(
        _ data: Data,
        layout: ExpressiveCarouselLayout,
        state: ExpressiveCarouselState? = nil,
        itemSpacing: CGFloat = 8,
        contentPadding: EdgeInsets = EdgeInsets(),
        itemCornerRadius: CGFloat = 28,
        fling: ExpressiveCarouselFling? = nil,
        accessibilityItemLabel: @escaping (_ number: Int, _ count: Int) -> Text = { Text("Item \($0) of \($1)") },
        @ViewBuilder content: @escaping (Data.Element, ExpressiveCarouselItemInfo) -> Content
    ) {
        self.init(
            data,
            layout: layout,
            state: state,
            itemSpacing: itemSpacing,
            contentPadding: contentPadding,
            itemCornerRadius: itemCornerRadius,
            fling: fling,
            accessibilityItemLabel: accessibilityItemLabel,
            readsInfo: true,
            content: content
        )
    }

    /// A carousel in any of the three layouts, for content that has no use for its own size. The
    /// parameters are the same as those of the initialiser that passes it.
    public init(
        _ data: Data,
        layout: ExpressiveCarouselLayout,
        state: ExpressiveCarouselState? = nil,
        itemSpacing: CGFloat = 8,
        contentPadding: EdgeInsets = EdgeInsets(),
        itemCornerRadius: CGFloat = 28,
        fling: ExpressiveCarouselFling? = nil,
        accessibilityItemLabel: @escaping (_ number: Int, _ count: Int) -> Text = { Text("Item \($0) of \($1)") },
        @ViewBuilder content: @escaping (Data.Element) -> Content
    ) {
        self.init(
            data,
            layout: layout,
            state: state,
            itemSpacing: itemSpacing,
            contentPadding: contentPadding,
            itemCornerRadius: itemCornerRadius,
            fling: fling,
            accessibilityItemLabel: accessibilityItemLabel,
            readsInfo: false,
            content: { element, _ in content(element) }
        )
    }

    private init(
        _ data: Data,
        layout: ExpressiveCarouselLayout,
        state: ExpressiveCarouselState?,
        itemSpacing: CGFloat,
        contentPadding: EdgeInsets,
        itemCornerRadius: CGFloat,
        fling: ExpressiveCarouselFling?,
        accessibilityItemLabel: @escaping (Int, Int) -> Text,
        readsInfo: Bool,
        content: @escaping (Data.Element, ExpressiveCarouselItemInfo) -> Content
    ) {
        self.data = data
        self.layout = layout
        self.state = state
        self.itemSpacing = itemSpacing
        self.contentPadding = contentPadding
        self.itemCornerRadius = itemCornerRadius
        self.fling = fling ?? layout.defaultFling
        self.accessibilityItemLabel = accessibilityItemLabel
        self.readsInfo = readsInfo
        self.content = content
    }

    /// A multi-browse carousel. `preferredItemWidth` is a suggestion: the search for an arrangement
    /// bends it to whatever fills the carousel exactly.
    public init(
        _ data: Data,
        preferredItemWidth: CGFloat = 186,
        itemSpacing: CGFloat = 8,
        contentPadding: CGFloat = 0,
        itemCornerRadius: CGFloat = 28,
        @ViewBuilder content: @escaping (Data.Element) -> Content
    ) {
        self.init(
            data,
            layout: .multiBrowse(preferredItemWidth: preferredItemWidth),
            itemSpacing: itemSpacing,
            contentPadding: EdgeInsets(top: 0, leading: contentPadding, bottom: 0, trailing: contentPadding),
            itemCornerRadius: itemCornerRadius,
            content: content
        )
    }

    /// An uncontained carousel: every item `itemWidth` wide, with the one at the edge cut off to show
    /// there is more.
    public init(
        _ data: Data,
        itemWidth: CGFloat,
        itemSpacing: CGFloat = 8,
        contentPadding: CGFloat = 0,
        itemCornerRadius: CGFloat = 28,
        @ViewBuilder content: @escaping (Data.Element) -> Content
    ) {
        self.init(
            data,
            layout: .uncontained(itemWidth: itemWidth),
            itemSpacing: itemSpacing,
            contentPadding: EdgeInsets(top: 0, leading: contentPadding, bottom: 0, trailing: contentPadding),
            itemCornerRadius: itemCornerRadius,
            content: content
        )
    }

    public var body: some View {
        GeometryReader { proxy in
            CarouselViewport(
                data: data,
                size: proxy.size,
                metrics: CarouselMetrics(
                    layout,
                    width: proxy.size.width,
                    itemSpacing: itemSpacing,
                    leadingPadding: contentPadding.leading,
                    trailingPadding: contentPadding.trailing,
                    itemCount: data.count
                ),
                topPadding: contentPadding.top.asLength,
                bottomPadding: contentPadding.bottom.asLength,
                itemCornerRadius: itemCornerRadius,
                fling: fling,
                accessibilityItemLabel: accessibilityItemLabel,
                readsInfo: readsInfo,
                content: content,
                scroller: (state ?? ownState).scroller
            )
        }
    }
}

/// The carousel once its width is known. It is drawn again on every frame of a scroll, and works out
/// nothing that does not change with the scroll.
private struct CarouselViewport<Data: RandomAccessCollection, Content: View>: View
where Data.Element: Identifiable {
    let data: Data
    let size: CGSize
    let metrics: CarouselMetrics
    let topPadding: CGFloat
    let bottomPadding: CGFloat
    let itemCornerRadius: CGFloat
    let fling: ExpressiveCarouselFling
    let accessibilityItemLabel: (Int, Int) -> Text
    let readsInfo: Bool
    let content: (Data.Element, ExpressiveCarouselItemInfo) -> Content

    @ObservedObject var scroller: CarouselScroller

    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.isScrollEnabled) private var isScrollEnabled
    @AccessibilityFocusState private var spokenItem: Data.Element.ID?
    @FocusState private var focusedItem: Data.Element.ID?
    /// `ImageRenderer` draws a warning sign where a platform view would be, and a carousel in a picture
    /// has nobody to scroll it. By the time a task runs, the picture has been taken.
    @State private var isOnScreen = false

    private struct Item: Identifiable {
        let index: Int
        let element: Data.Element
        var id: Data.Element.ID { element.id }
    }

    private var isRightToLeft: Bool { layoutDirection == .rightToLeft }
    private var itemHeight: CGFloat { max(size.height - topPadding - bottomPadding, 0) }

    var body: some View {
        let offset = scroller.offset(in: metrics)
        let keylines = metrics.keylines(at: offset)
        let currentItem = metrics.clampedItem(scroller.position.item)

        ZStack(alignment: .topLeading) {
            ForEach(items(at: offset)) { item in
                view(
                    for: item,
                    placement: metrics.placement(
                        of: item.index,
                        at: offset,
                        keylines: keylines,
                        currentItem: currentItem
                    )
                )
            }
        }
        .padding(.top, topPadding)
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .scaleEffect(
            x: CarouselStretch.scale(pull: scroller.pull, width: size.width),
            // The end it has reached stays at the edge.
            anchor: (scroller.pull < 0) == isRightToLeft ? .trailing : .leading
        )
        // Every step of a scroll is already where it should be. An animation that a parent has for the
        // same change, of the dots of a page control say, would leave the items trailing behind it.
        .animation(nil, value: scroller.position)
        .animation(nil, value: scroller.pull)
        // Placed by numbers, so placed from the left in either direction. Each item gets its own
        // direction back.
        .environment(\.layoutDirection, .leftToRight)
        .clipped()
        .contentShape(Rectangle())
        .overlay {
            if isOnScreen {
                CarouselScrollInput(scroller: scroller, isEnabled: isScrollEnabled, isRightToLeft: isRightToLeft)
                    .accessibilityHidden(true)
            }
        }
        #if !canImport(UIKit)
        .modifier(CarouselMouseDrag(scroller: scroller, isEnabled: isScrollEnabled, isRightToLeft: isRightToLeft))
        #endif
        .accessibilityElement(children: .contain)
        .accessibilityScrollAction { edge in
            if isScrollEnabled { turnPage(towards: edge) }
        }
        // VoiceOver and the keyboard step into items that are cut off or out of view.
        .onChange(of: spokenItem) { bringIntoView($0, among: items(at: offset)) }
        .onChange(of: focusedItem) { bringIntoView($0, among: items(at: offset)) }
        .task { isOnScreen = true }
        .onAppear {
            scroller.fling = fling
            scroller.layOut(metrics)
        }
        .onChange(of: metrics) { scroller.layOut($0) }
        .onChange(of: fling) { scroller.fling = $0 }
        .onChange(of: ObjectIdentifier(scroller)) { _ in
            scroller.fling = fling
            scroller.layOut(metrics)
        }
    }

    private func items(at offset: CGFloat) -> [Item] {
        metrics.builtItems(at: offset).map { index in
            Item(index: index, element: data[data.index(data.startIndex, offsetBy: index)])
        }
    }

    private func view(for item: Item, placement: CarouselMetrics.Placement) -> some View {
        let itemSize = CGSize(width: metrics.strategy.itemMainAxisSize, height: itemHeight)
        func info(size: CGFloat) -> ExpressiveCarouselItemInfo {
            ExpressiveCarouselItemInfo(
                size: size,
                minSize: metrics.strategy.minItemSize,
                maxSize: metrics.strategy.maxItemSize,
                itemSize: itemSize
            )
        }
        let current = info(size: placement.maskSize)
        let mask = current.maskShape(ExpressiveCornerShape(.points(itemCornerRadius)))

        return CarouselItemContent(
            element: item.element,
            info: readsInfo ? current : info(size: itemSize.width),
            content: content
        )
            .environment(\.layoutDirection, layoutDirection)
            .environment(\.expressiveCarouselMaskRect, current.maskRect)
            .frame(width: itemSize.width, height: itemSize.height)
            .clipShape(mask)
            // Items overlap where they are masked away, so a tap has to go by the mask.
            .contentShape(mask)
            // On what is in the item, not on the item: VoiceOver never stops at a container.
            .accessibilityFocused($spokenItem, equals: item.id)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(accessibilityItemLabel(item.index + 1, metrics.itemCount))
            .focused($focusedItem, equals: item.id)
            .offset(x: isRightToLeft ? size.width - placement.origin - itemSize.width : placement.origin)
            .zIndex(placement.zIndex)
    }

    private func bringIntoView(_ id: Data.Element.ID?, among items: [Item]) {
        guard let id, let item = items.first(where: { $0.id == id }),
              !metrics.isInFull(item.index, at: scroller.offset(in: metrics))
        else { return }
        scroller.animate(to: item.index, spring: fling.snapSpring)
    }

    private func turnPage(towards edge: Edge) {
        // The edge is the one the content moves towards, so a swipe to the left arrives as `.leading`.
        // It arrives as that in a right-to-left layout too, where the same swipe goes back.
        let step: Int
        switch edge {
        case .leading: step = isRightToLeft ? -1 : 1
        case .trailing: step = isRightToLeft ? 1 : -1
        case .top, .bottom: return
        }
        let target = metrics.clampedItem(scroller.position.item + step)
        guard target != scroller.position.item else { return }
        scroller.animate(to: target, spring: fling.snapSpring)
        #if canImport(UIKit)
        UIAccessibility.post(notification: .pageScrolled, argument: nil)
        #endif
    }
}

/// What the caller put in an item. A view of its own, so that SwiftUI sees when it has been given nothing
/// new and leaves it alone: an item that does not read its size is not evaluated again while it scrolls.
private struct CarouselItemContent<Element, Content: View>: View {
    let element: Element
    let info: ExpressiveCarouselItemInfo
    let content: (Element, ExpressiveCarouselItemInfo) -> Content

    var body: some View { content(element, info) }
}

#if !canImport(UIKit)
/// Dragging with the mouse, which Compose leaves out and a Mac without a trackpad cannot do without.
private struct CarouselMouseDrag: ViewModifier {
    let scroller: CarouselScroller
    let isEnabled: Bool
    let isRightToLeft: Bool

    @GestureState private var isPressed = false
    @State private var last: CGFloat?
    @State private var velocity = CarouselVelocityTracker()

    func body(content: Content) -> some View {
        content
            .highPriorityGesture(
                DragGesture(minimumDistance: Self.slop)
                    .updating($isPressed) { _, isPressed, _ in isPressed = true }
                    .onChanged { value in
                        let position = (isRightToLeft ? 1 : -1) * value.translation.width
                        guard let last else {
                            scroller.beginDrag(slop: position)
                            self.last = position
                            return
                        }
                        self.last = position
                        scroller.drag(by: position - last)
                        velocity.add(position - last, at: value.time.timeIntervalSinceReferenceDate)
                    }
                    .onEnded { value in
                        end(velocity: velocity.velocity(at: value.time.timeIntervalSinceReferenceDate))
                    },
                including: isEnabled ? .all : .subviews
            )
            // The one thing SwiftUI does when a drag is interrupted is put this back.
            .onChange(of: isPressed) { isPressed in
                if !isPressed { end(velocity: 0) }
            }
    }

    private static let slop: CGFloat = 10

    private func end(velocity: CGFloat) {
        guard last != nil else { return }
        last = nil
        self.velocity = CarouselVelocityTracker()
        scroller.endDrag(velocity: velocity)
    }
}
#endif
