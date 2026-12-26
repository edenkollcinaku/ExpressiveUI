import XCTest
@testable import ExpressiveUI

extension CarouselMetrics {
    /// The Android phone the numbers in these tests were measured on: 402dp wide, with the spacing and
    /// the padding of Compose's own samples.
    static func onPhone(
        _ layout: ExpressiveCarouselLayout,
        itemCount: Int = 5,
        width: CGFloat = 402,
        padding: CGFloat = 16
    ) -> CarouselMetrics {
        CarouselMetrics(
            layout,
            width: width,
            itemSpacing: 8,
            leadingPadding: padding,
            trailingPadding: padding,
            itemCount: itemCount
        )
    }

    /// The leading and trailing edge of whatever shows of each item inside the viewport.
    func visibleEdges(at offset: CGFloat) -> [ClosedRange<CGFloat>] {
        let keylines = keylines(at: offset)
        let current = position(at: offset).item
        return builtItems(at: offset).compactMap { item in
            let placement = placement(of: item, at: offset, keylines: keylines, currentItem: current)
            let center = placement.origin + strategy.itemMainAxisSize / 2
            let leading = max(center - placement.maskSize / 2, 0)
            let trailing = min(center + placement.maskSize / 2, strategy.availableSpace)
            return trailing - leading > 0.5 ? leading...trailing : nil
        }
    }
}

final class CarouselMetricsTests: XCTestCase {
    private let multiBrowse = CarouselMetrics.onPhone(.multiBrowse(preferredItemWidth: 186))
    private let uncontained = CarouselMetrics.onPhone(.uncontained(itemWidth: 186))
    private let hero = CarouselMetrics.onPhone(.centeredHero())

    private func assertEdges(
        _ metrics: CarouselMetrics,
        at offset: CGFloat,
        _ expected: [ClosedRange<CGFloat>],
        accuracy: CGFloat = 0.75,
        line: UInt = #line
    ) {
        let edges = metrics.visibleEdges(at: offset)
        guard edges.count == expected.count else { return XCTFail("\(edges)", line: line) }
        for (edge, expectation) in zip(edges, expected) {
            XCTAssertEqual(edge.lowerBound, expectation.lowerBound, accuracy: accuracy, line: line)
            XCTAssertEqual(edge.upperBound, expectation.upperBound, accuracy: accuracy, line: line)
        }
    }

    // MARK: Against the phone

    func testMultiBrowseRestsWhereItDoesOnAndroid() {
        assertEdges(multiBrowse, at: 0, [16...199, 207...343.5, 351...402])
        assertEdges(multiBrowse, at: multiBrowse.restingOffset(of: 1), [0...188.5, 196.5...338, 346...402])
    }

    func testUncontainedRestsWhereItDoesOnAndroid() {
        assertEdges(uncontained, at: 0, [16...205, 212.5...401.5])
        assertEdges(uncontained, at: uncontained.maxScrollOffset, [0...13, 21...190, 198...387])
    }

    func testCenteredHeroRestsWhereItDoesOnAndroid() {
        assertEdges(hero, at: 0, [16...316.5, 324.5...359.5, 367...402])
        assertEdges(hero, at: hero.restingOffset(of: 2), [0...40, 48...354, 362...402])
    }

    // MARK: Padding

    /// The padding belongs to the two ends of the list. In between, items run to the edge.
    func testPaddingIsAppliedOnceAndOnlyAtTheEnds() {
        for metrics in [multiBrowse, uncontained, hero] {
            XCTAssertEqual(metrics.visibleEdges(at: 0).first!.lowerBound, 16, accuracy: 0.01)
            XCTAssertEqual(metrics.visibleEdges(at: metrics.maxScrollOffset).last!.upperBound, 386, accuracy: 1)
        }
        XCTAssertEqual(multiBrowse.visibleEdges(at: multiBrowse.restingOffset(of: 2)).first!.lowerBound, 0, accuracy: 0.01)
    }

    // MARK: Positions

    func testEveryItemRestsWhereItSaysItDoes() {
        for metrics in [multiBrowse, hero, .onPhone(.multiBrowse(preferredItemWidth: 186), itemCount: 30)] {
            for item in 0..<metrics.itemCount {
                let position = metrics.position(at: metrics.restingOffset(of: item))
                XCTAssertEqual(position.item, item)
                XCTAssertEqual(position.fraction, 0, accuracy: 0.0001)
            }
        }
    }

    /// The end of the list is where dividing the offset by the item size goes wrong: the last item
    /// never gets as far as its own multiple of it.
    func testTheLastItemIsTheCurrentOneAtTheEnd() {
        XCTAssertEqual(multiBrowse.position(at: multiBrowse.maxScrollOffset).item, 4)
        XCTAssertEqual(hero.position(at: hero.maxScrollOffset).item, 4)
        XCTAssertEqual(multiBrowse.restingOffset(of: 4), multiBrowse.maxScrollOffset, accuracy: 0.01)
    }

    /// The keylines put the last item of the contained layouts there by themselves, and the last of a row of
    /// uncontained ones up to a whole item short of it.
    func testTheLastItemRestsAtTheEndInFullView() {
        for width in [CGFloat(186), 208, 215, 300] {
            let metrics = CarouselMetrics.onPhone(.uncontained(itemWidth: width))
            XCTAssertEqual(metrics.position(at: metrics.maxScrollOffset), CarouselPosition(item: 4))
            XCTAssertTrue(metrics.isInFull(4, at: metrics.restingOffset(of: 4)), "\(width)")
        }
        for metrics in [multiBrowse, hero] {
            let byKeylines = 4 * metrics.stride - metrics.strategy.snapPositionOffset(itemIndex: 4, itemCount: 5)
            XCTAssertEqual(metrics.restingOffset(of: 4), byKeylines, accuracy: 0.001)
        }
    }

    func testAPositionLeadsBackToItsOffset() {
        for metrics in [multiBrowse, uncontained, hero] {
            for offset in stride(from: 0, through: metrics.maxScrollOffset, by: 3.7) {
                XCTAssertEqual(metrics.offset(at: metrics.position(at: offset)), offset, accuracy: 0.001)
            }
        }
    }

    func testAnotherWidthKeepsTheItemInFocus() {
        let portrait = CarouselMetrics.onPhone(.multiBrowse(preferredItemWidth: 186), itemCount: 20)
        let landscape = CarouselMetrics.onPhone(.multiBrowse(preferredItemWidth: 186), itemCount: 20, width: 750)
        let position = portrait.position(at: portrait.restingOffset(of: 8))
        XCTAssertEqual(landscape.offset(at: position), landscape.restingOffset(of: 8), accuracy: 0.001)
    }

    // MARK: Which items

    func testOnlyItemsNearTheViewportAreBuilt() {
        let metrics = CarouselMetrics.onPhone(.multiBrowse(preferredItemWidth: 186), itemCount: 10_000)
        let built = metrics.builtItems(at: metrics.restingOffset(of: 5000))
        XCTAssertTrue(built.contains(4998) && built.contains(5004))
        XCTAssertLessThan(built.count, 10)
        XCTAssertEqual(metrics.builtItems(at: 0).lowerBound, 0)
        XCTAssertEqual(metrics.builtItems(at: metrics.maxScrollOffset).upperBound, 10_000)
    }

    /// If the range were short, a gap would open at one of the edges halfway between two items.
    func testNothingInViewIsLeftOut() {
        for metrics in [multiBrowse, uncontained, hero] {
            for offset in stride(from: 0, through: metrics.maxScrollOffset, by: 7.3) {
                let keylines = metrics.keylines(at: offset)
                for item in 0..<metrics.itemCount where !metrics.builtItems(at: offset).contains(item) {
                    let placement = metrics.placement(of: item, at: offset, keylines: keylines, currentItem: 0)
                    let center = placement.origin + metrics.strategy.itemMainAxisSize / 2
                    let isOut = center + placement.maskSize / 2 <= 0.01 || center - placement.maskSize / 2 >= 401.99
                    XCTAssertTrue(isOut, "item \(item) at \(offset)")
                }
            }
        }
    }

    func testWhichItemsAreShownInFull() {
        XCTAssertEqual((0..<5).filter { multiBrowse.isInFull($0, at: 0) }, [0])
        XCTAssertEqual((0..<5).filter { uncontained.isInFull($0, at: 0) }, [0, 1])
        XCTAssertEqual((0..<5).filter { hero.isInFull($0, at: hero.restingOffset(of: 2)) }, [2])
        let wide = CarouselMetrics.onPhone(.multiBrowse(preferredItemWidth: 186), itemCount: 20, width: 750)
        XCTAssertEqual((0..<20).filter { wide.isInFull($0, at: wide.restingOffset(of: 8)) }, [8, 9, 10])
    }

    func testTheCurrentItemIsInFront() {
        let offset = hero.restingOffset(of: 2)
        let keylines = hero.keylines(at: offset)
        let order = (0..<5).map { hero.placement(of: $0, at: offset, keylines: keylines, currentItem: 2).zIndex }
        XCTAssertEqual(order, [1.0 / 3, 0.5, 1, 0.5, 1.0 / 3])
    }

    // MARK: Snapping

    func testAFlingGoesOnToTheNextItemAndNoFurther() {
        let first = multiBrowse.restingOffset(of: 1)
        let second = multiBrowse.restingOffset(of: 2)
        XCTAssertEqual(multiBrowse.snapOffset(from: first + 40, velocity: 8000, dragged: 40), second)
        XCTAssertEqual(multiBrowse.snapOffset(from: first + 40, velocity: 400, dragged: 40), second)
        XCTAssertEqual(multiBrowse.snapOffset(from: second - 40, velocity: -8000, dragged: -40), first)
    }

    /// Under 400 points per second it is the distance that counts: past half an item, on it goes.
    func testASlowDragGoesOnPastHalfAnItem() {
        let first = multiBrowse.restingOffset(of: 1)
        let second = multiBrowse.restingOffset(of: 2)
        XCTAssertEqual(multiBrowse.snapOffset(from: first + 100, velocity: 0, dragged: 100), second)
        XCTAssertEqual(multiBrowse.snapOffset(from: first + 80, velocity: 399, dragged: 80), first)
        XCTAssertEqual(multiBrowse.snapOffset(from: second - 100, velocity: 0, dragged: -100), first)
        XCTAssertEqual(multiBrowse.snapOffset(from: second - 80, velocity: 0, dragged: -80), second)
    }

    /// Let go of again without having been moved, it goes to whichever is closer.
    func testAnItemCaughtHalfwayGoesToTheCloserOne() {
        let first = multiBrowse.restingOffset(of: 1)
        XCTAssertEqual(multiBrowse.snapOffset(from: first + 30, velocity: 0, dragged: 0), first)
        XCTAssertEqual(multiBrowse.snapOffset(from: first + 150, velocity: 0, dragged: 0), multiBrowse.restingOffset(of: 2))
    }

    func testTheEndsStayWhereTheyAre() {
        for metrics in [multiBrowse, hero] {
            let end = metrics.maxScrollOffset
            XCTAssertEqual(metrics.snapOffset(from: end, velocity: 3000, dragged: 200), end)
            XCTAssertEqual(metrics.snapOffset(from: end, velocity: 0, dragged: 0), end)
            XCTAssertEqual(metrics.snapOffset(from: 0, velocity: -3000, dragged: -200), 0)
        }
    }

    /// 2000 points per second is 647 points of travel, three items' worth, and the last of them is
    /// left to the spring.
    func testAMultiBrowseFlingRunsPastSeveralItems() {
        let metrics = CarouselMetrics.onPhone(.multiBrowse(preferredItemWidth: 186), itemCount: 20)
        let start = metrics.restingOffset(of: 5)
        XCTAssertEqual(metrics.approachDistance(from: start, velocity: 2000), 2 * metrics.stride, accuracy: 0.01)
        XCTAssertEqual(metrics.approachDistance(from: start, velocity: -2000), -2 * metrics.stride, accuracy: 0.01)
        XCTAssertEqual(metrics.approachDistance(from: start, velocity: 500), 0)
        let end = metrics.restingOffset(of: 19)
        XCTAssertEqual(metrics.approachDistance(from: end, velocity: 8000), metrics.stride, accuracy: metrics.stride * 3)
    }

    // MARK: Edges

    func testNothingToShow() {
        for metrics in [CarouselMetrics.empty, .onPhone(.multiBrowse(), itemCount: 0), .onPhone(.multiBrowse(), width: 0), .onPhone(.multiBrowse(), width: .nan)] {
            XCTAssertTrue(metrics.isEmpty)
            XCTAssertTrue(metrics.builtItems(at: 0).isEmpty)
            XCTAssertEqual(metrics.offset(at: CarouselPosition(item: 3)), 0)
            XCTAssertEqual(metrics.snapOffset(from: 0, velocity: 1000, dragged: 100), 0)
        }
    }

    /// A split view closing takes the carousel through every width on the way, its padding wider than
    /// itself among them.
    func testNoSizeBreaksIt() {
        let lengths: [CGFloat] = [0, 8, 16, 400, -8, .nan, .infinity]
        for width in [CGFloat(1), 12, 79, 129, 402] {
            for (length, count) in lengths.flatMap({ length in [1, 2, 3, 5].map { (length, $0) } }) {
                for layout in [
                    ExpressiveCarouselLayout.multiBrowse(minSmallItemWidth: length),
                    .uncontained(itemWidth: 186),
                    .centeredHero(minSmallItemWidth: length, maxSmallItemWidth: length),
                ] {
                    for (spacing, padding) in [(length, 0), (8, length), (length, length)] {
                        let metrics = CarouselMetrics(
                            layout,
                            width: width,
                            itemSpacing: spacing,
                            leadingPadding: padding,
                            trailingPadding: padding,
                            itemCount: count
                        )
                        for item in 0..<(metrics.isEmpty ? 0 : count) {
                            let offset = metrics.restingOffset(of: item)
                            let placement = metrics.placement(
                                of: item,
                                at: offset,
                                keylines: metrics.keylines(at: offset),
                                currentItem: item
                            )
                            XCTAssertTrue(placement.origin.isFinite && placement.maskSize.isFinite, "\(metrics)")
                        }
                    }
                }
            }
        }
    }

    func testOneItemFillsTheRowAndDoesNotScroll() {
        for layout in [ExpressiveCarouselLayout.multiBrowse(), .centeredHero(), .uncontained(itemWidth: 186)] {
            let metrics = CarouselMetrics.onPhone(layout, itemCount: 1)
            XCTAssertEqual(metrics.maxScrollOffset, 0, "\(layout)")
            XCTAssertEqual(metrics.restingOffset(of: 0), 0)
            XCTAssertEqual(metrics.visibleEdges(at: 0).count, 1)
        }
    }
}

final class CarouselParallaxTests: XCTestCase {
    private func effect(at offset: CGFloat, itemSize: CGFloat = 200, crossSize: CGFloat = 400) -> CarouselParallax {
        CarouselParallax(itemOffset: offset, itemSize: itemSize, crossSize: crossSize, viewportSize: 400)
    }

    func testAnItemInFullViewIsLeftAlone() {
        for offset in [CGFloat(0), 100, 200] {
            XCTAssertEqual(effect(at: offset).mask, 0...200)
            XCTAssertEqual(effect(at: offset).translation, 0)
        }
    }

    /// A tall item is left with a quarter of itself, and its content has drifted by the other quarter.
    func testAnItemIsMaskedOnTheSideItLeavesBy() {
        let leading = effect(at: -100)
        XCTAssertEqual(leading.mask, 75...200)
        XCTAssertEqual(leading.translation, 25)

        let trailing = effect(at: 300)
        XCTAssertEqual(trailing.mask, 0...125)
        XCTAssertEqual(trailing.translation, -25)
    }

    func testTheEffectStopsOnceTheItemIsGone() {
        XCTAssertEqual(effect(at: -200).mask, 150...200)
        XCTAssertEqual(effect(at: -900).mask, 150...200)
        XCTAssertEqual(effect(at: 900).mask, 0...50)
    }

    func testWiderItemsKeepMoreOfThemselves() {
        XCTAssertEqual(CarouselParallax.intensity(itemSize: 100, crossSize: 205), 0.25)
        XCTAssertEqual(CarouselParallax.intensity(itemSize: 205, crossSize: 205), 1.0 / 3, accuracy: 1e-6)
        XCTAssertEqual(CarouselParallax.intensity(itemSize: 25.0 / 18 * 180, crossSize: 180), 5.0 / 12, accuracy: 1e-6)
        XCTAssertEqual(CarouselParallax.intensity(itemSize: 400, crossSize: 205), 0.5)
    }

    func testSizesThatAreNotSizesHaveNoEffect() {
        XCTAssertEqual(effect(at: -100, itemSize: 0).mask, 0...0)
        XCTAssertEqual(effect(at: .nan).mask, 0...200)
        XCTAssertEqual(CarouselParallax.intensity(itemSize: 100, crossSize: 0), 0.25)
    }
}
