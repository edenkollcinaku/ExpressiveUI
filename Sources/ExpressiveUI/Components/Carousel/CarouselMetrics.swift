import CoreGraphics

/// Where a carousel is: an item, and how far it is from resting there as a share of one item.
///
/// This is what Compose's pager keeps rather than a scroll offset, and why the same item is still in
/// focus after a rotation: every width has its own offset for it.
struct CarouselPosition: Equatable {
    var item = 0
    /// Half an item at the most, give or take the content padding: with some of that, the first two
    /// items come to rest a little more than one item apart.
    var fraction: CGFloat = 0
}

extension CGFloat {
    /// Compose refuses a negative padding. Here that, and anything else that is not a length, is none.
    var asLength: CGFloat { isFinite ? Swift.max(self, 0) : 0 }
}

/// A carousel laid out: the strategy for one width, and everything that follows from it for a number
/// of items at a scroll offset.
///
/// Ports `Modifier.carouselItem`, `calculateCurrentScrollOffset` and `calculateMaxScrollOffset`, and
/// the parts of `PagerSnapLayoutInfoProvider` that decide where a fling ends.
struct CarouselMetrics: Equatable {
    let strategy: CarouselStrategy
    let itemCount: Int
    /// The furthest the carousel scrolls: everything laid end to end, less one viewport.
    let maxScrollOffset: CGFloat

    init(strategy: CarouselStrategy, itemCount: Int) {
        self.strategy = strategy
        self.itemCount = itemCount
        self.maxScrollOffset = strategy.maxScrollOffset(itemCount: itemCount)
    }

    /// A layout, worked out for one width. The width is all of it, padding included: the padding only
    /// shifts the arrangements at the two ends of the list, which is why items scroll under it.
    init(
        _ layout: ExpressiveCarouselLayout,
        width: CGFloat,
        itemSpacing: CGFloat,
        leadingPadding: CGFloat,
        trailingPadding: CGFloat,
        itemCount: Int
    ) {
        self.init(
            strategy: CarouselStrategy(
                defaultKeylines: layout.keylines(width: width, itemSpacing: itemSpacing.asLength, itemCount: itemCount),
                availableSpace: width,
                itemSpacing: itemSpacing.asLength,
                beforeContentPadding: leadingPadding.asLength,
                afterContentPadding: trailingPadding.asLength
            ),
            itemCount: itemCount
        )
    }

    static let empty = CarouselMetrics(strategy: .empty, itemCount: 0)

    var isEmpty: Bool { !strategy.isValid || itemCount <= 0 }
    /// From one item to the next in scroll space, where every item is full size.
    var stride: CGFloat { strategy.itemMainAxisSize + strategy.itemSpacing }

    // MARK: Positions

    func clampedItem(_ item: Int) -> Int {
        min(max(item, 0), max(itemCount - 1, 0))
    }

    func clampedOffset(_ offset: CGFloat) -> CGFloat {
        min(max(offset, 0), maxScrollOffset)
    }

    /// The scroll offset at which `item` sits on its own keyline.
    ///
    /// Clamped for a list so short that every item is in view already, where an item's own snap
    /// position is somewhere the carousel cannot scroll to.
    func restingOffset(of item: Int) -> CGFloat {
        clampedOffset(unclampedRestingOffset(of: item))
    }

    private func unclampedRestingOffset(of item: Int) -> CGFloat {
        // The last item rests at the end of the row, which is where its own keylines put it too, but for an
        // uncontained row. There they stop short, and Compose sent to the last item leaves it cut off.
        if item == itemCount - 1, itemCount > strategy.defaultKeylines.focalCount { return maxScrollOffset }
        return CGFloat(item) * stride - strategy.snapPositionOffset(itemIndex: item, itemCount: itemCount)
    }

    func offset(at position: CarouselPosition) -> CGFloat {
        guard !isEmpty else { return 0 }
        guard position.item < itemCount else { return restingOffset(of: itemCount - 1) }
        return clampedOffset(unclampedRestingOffset(of: position.item) + position.fraction * stride)
    }

    /// The item closest to its own resting place, and how far off it is. `calculateNewCurrentPage`.
    ///
    /// Measuring each item against its own place matters at the ends, where the places are closer
    /// together than the items are: dividing the offset by the item size never reaches the last one.
    func position(at offset: CGFloat) -> CarouselPosition {
        guard !isEmpty, stride > 0 else { return CarouselPosition() }
        var closest = 0
        var distance = CGFloat.infinity
        for item in visibleItems(at: offset) {
            let candidate = offset - unclampedRestingOffset(of: item)
            if abs(candidate) < abs(distance) {
                closest = item
                distance = candidate
            }
        }
        return CarouselPosition(item: closest, fraction: distance / stride)
    }

    /// The items with any part of themselves in the viewport in scroll space, which is what the pager
    /// under Compose's carousel calls visible. The masks drawn on screen always belong to these or to
    /// one of their neighbours.
    func visibleItems(at offset: CGFloat) -> Range<Int> {
        guard !isEmpty, stride > 0 else { return 0..<0 }
        let first = clampedItem(Int((offset / stride).rounded(.down)))
        let last = clampedItem(Int(((offset + strategy.availableSpace) / stride).rounded(.up)) - 1)
        return first..<(max(first, last) + 1)
    }

    /// The items worth building: the visible ones and two either side of them, the most medium and
    /// small items an arrangement can have. `maxNonFocalVisibleItemCount`.
    func builtItems(at offset: CGFloat) -> Range<Int> {
        let visible = visibleItems(at: offset)
        guard !visible.isEmpty else { return visible }
        return max(visible.lowerBound - 2, 0)..<min(visible.upperBound + 2, itemCount)
    }

    // MARK: Items

    /// Where an item is drawn, and how much of it is showing.
    struct Placement: Equatable {
        /// The leading edge of the item at its full size, before it is masked.
        let origin: CGFloat
        let maskSize: CGFloat
        let zIndex: Double
    }

    func keylines(at offset: CGFloat) -> CarouselKeylineList {
        strategy.keylineList(scrollOffset: offset, maxScrollOffset: maxScrollOffset)
    }

    /// Finds the two keylines an item's centre is between, interpolates one from them, masks the item
    /// to its size and moves the item onto it.
    func placement(of item: Int, at offset: CGFloat, keylines: CarouselKeylineList, currentItem: Int) -> Placement {
        let itemSize = strategy.itemMainAxisSize
        let origin = CGFloat(item) * stride - offset
        let unadjustedCenter = origin + itemSize / 2

        let before = keylines.keylineBefore(unadjustedCenter)
        let after = keylines.keylineAfter(unadjustedCenter)
        let interpolated = lerp(before, after, progress(from: before, to: after, at: unadjustedCenter))

        // Masking leaves gaps between items, so each one is pulled onto its keyline.
        var translation = interpolated.offset - unadjustedCenter
        if before == after, interpolated.size != 0 {
            // Past the first or last keyline there is nothing to interpolate towards, so the item
            // keeps moving in proportion to how much of it is left.
            translation += (unadjustedCenter - interpolated.unadjustedOffset) / interpolated.size
        }

        return Placement(
            origin: origin + translation,
            maskSize: max(interpolated.size, 0),
            // The current item is in front, and the others fall behind it one by one.
            zIndex: 1 / Double(1 + abs(item - currentItem))
        )
    }

    /// Whether an item is as large as items get here, and all of it in view. One that is not has to
    /// come into focus before it is of any use to a keyboard or to VoiceOver.
    func isInFull(_ item: Int, at offset: CGFloat) -> Bool {
        guard !isEmpty else { return false }
        let keylines = keylines(at: offset)
        let placement = placement(of: item, at: offset, keylines: keylines, currentItem: item)
        let center = placement.origin + strategy.itemMainAxisSize / 2
        let half = placement.maskSize / 2
        return placement.maskSize > keylines.maxSize - 0.5
            && center - half > -0.5
            && center + half < strategy.availableSpace + 0.5
    }

    private func progress(from before: CarouselKeyline, to after: CarouselKeyline, at offset: CGFloat) -> CGFloat {
        let total = after.unadjustedOffset - before.unadjustedOffset
        guard before != after, total != 0 else { return 1 }
        return (offset - before.unadjustedOffset) / total
    }

    // MARK: Flings

    /// `MinFlingVelocityDp`. Slower than this and it is how far the finger went that counts, not
    /// which way it was going.
    static let minimumFlingVelocity: CGFloat = 400
    /// `DefaultPositionThreshold`.
    static let positionThreshold: CGFloat = 56

    /// How far to let a fling run on its own before handing it to the spring that lands it on an item.
    /// `calculateApproachOffset` for a fling that may pass any number of items: the last of them is
    /// left to the spring.
    func approachDistance(from offset: CGFloat, velocity: CGFloat) -> CGFloat {
        guard !isEmpty, stride > 0 else { return 0 }
        let first = visibleItems(at: offset).lowerBound
        let start = velocity < 0 ? first + 1 : first
        let passed = (CarouselDecay(velocity: velocity).distance / stride).rounded(.towardZero)
        let target = min(max(start + Int(passed), 0), itemCount)
        let distance = max(CGFloat(abs(target - start) - 1) * stride, 0)
        return velocity < 0 ? -distance : distance
    }

    /// The offset a released carousel comes to rest at. `searchForSnappingBounds` and
    /// `calculateFinalSnappingBound`.
    ///
    /// - Parameters:
    ///   - velocity: Points per second, positive towards the end of the list.
    ///   - dragged: How far the finger went from where it landed, positive towards the end.
    func snapOffset(from offset: CGFloat, velocity: CGFloat, dragged: CGFloat) -> CGFloat {
        guard !isEmpty else { return offset }

        var previous: CGFloat?
        var next: CGFloat?
        for item in visibleItems(at: offset) {
            let resting = restingOffset(of: item)
            if resting <= offset, resting > previous ?? -.infinity { previous = resting }
            if resting >= offset, resting < next ?? .infinity { next = resting }
        }
        let lower = offset <= 0 ? offset : previous ?? next ?? offset
        let upper = offset >= maxScrollOffset ? offset : next ?? previous ?? offset

        if abs(velocity) >= Self.minimumFlingVelocity {
            return velocity > 0 ? upper : lower
        }

        let isForward = dragged == 0 ? velocity >= 0 : dragged > 0
        let itemSize = strategy.itemMainAxisSize
        let items = abs(dragged) / itemSize
        // Past half an item it goes on to the next one, and short of that it goes back, unless the
        // finger hardly moved: then it is whichever is closer.
        if items - items.rounded(.down) > 0.5 { return isForward ? upper : lower }
        if items >= min(Self.positionThreshold, itemSize / 2) / itemSize { return isForward ? lower : upper }
        return offset - lower < upper - offset ? lower : upper
    }
}
