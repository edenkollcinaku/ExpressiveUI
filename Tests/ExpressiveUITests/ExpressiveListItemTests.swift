import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveListItemTests: XCTestCase {
    private typealias Geometry = ExpressiveListItemGeometry

    // MARK: - Lines

    func testLinesCountTheSlotsNotTheText() {
        func lines(_ overline: Bool, _ supporting: Bool, _ multiline: Bool = false) -> Geometry.Lines {
            Geometry.Lines(hasOverline: overline, hasSupporting: supporting, isSupportingMultiline: multiline)
        }
        XCTAssertEqual(lines(false, false), .one)
        XCTAssertEqual(lines(true, false), .two)
        XCTAssertEqual(lines(false, true), .two)
        XCTAssertEqual(lines(true, true), .three)
        XCTAssertEqual(lines(false, true, true), .three)
    }

    // MARK: - Height

    func testHeightIsAMinimum() {
        let one = Geometry(layout: .expressive, lines: .one)
        XCTAssertEqual(one.height(leading: 24, text: 24, trailing: 0), 56)
        XCTAssertEqual(one.height(leading: 24, text: 48, trailing: 0), 68, "a headline that wraps")
        XCTAssertEqual(one.height(leading: 100, text: 24, trailing: 0), 120)
        XCTAssertEqual(one.height(leading: 0, text: 24, trailing: 60), 80)

        let three = Geometry(layout: .expressive, lines: .three)
        XCTAssertEqual(three.height(leading: 24, text: 60, trailing: 16), 88)
    }

    func testAnItemOfNothingStillHasItsHeight() {
        XCTAssertEqual(Geometry(layout: .expressive, lines: .one).height(leading: 0, text: 0, trailing: 0), 56)
    }

    // MARK: - Alignment

    /// 60pt of room inside the padding is where a list stops reading from the middle.
    func testTallItemsReadFromTheTop() {
        let item = Geometry(layout: .expressive, lines: .two)
        XCTAssertEqual(item.alignment(in: 72), .center)
        XCTAssertEqual(item.alignment(in: 79.9), .center)
        XCTAssertEqual(item.alignment(in: 80), .top)
        XCTAssertEqual(item.alignment(in: 88), .top)
    }

    func testPlacesEachSlotByItself() {
        let two = Geometry(layout: .expressive, lines: .two)
        XCTAssertEqual(two.y(of: 24, in: 72), 24)
        XCTAssertEqual(two.y(of: 44, in: 72), 14)

        let three = Geometry(layout: .expressive, lines: .three)
        XCTAssertEqual(three.y(of: 24, in: 88), 10)
        XCTAssertEqual(three.y(of: 60, in: 88), 10)
    }

    func testAlignmentCanBeChosen() {
        let bottom = Geometry(layout: ExpressiveListItemLayout(verticalAlignment: .bottom), lines: .three)
        XCTAssertEqual(bottom.y(of: 24, in: 88), 54)
        let center = Geometry(layout: ExpressiveListItemLayout(verticalAlignment: .center), lines: .three)
        XCTAssertEqual(center.y(of: 24, in: 88), 32)
    }

    /// The breakpoint is the room, so more padding moves it.
    func testAlignmentGoesByWhatThePaddingLeaves() {
        let padding = EdgeInsets(top: 20, leading: 16, bottom: 20, trailing: 16)
        let item = Geometry(layout: ExpressiveListItemLayout(contentPadding: padding), lines: .three)
        XCTAssertEqual(item.alignment(in: 88), .center)
        XCTAssertEqual(item.alignment(in: 100), .top)
    }

    func testBaselineGoesByLines() {
        let two = Geometry(layout: .baseline, lines: .two)
        XCTAssertEqual(two.padding.top, 8)
        XCTAssertEqual(two.spacing, 16)
        XCTAssertEqual(two.alignment(in: 300), .center)

        let three = Geometry(layout: .baseline, lines: .three)
        XCTAssertEqual(three.padding.top, 12)
        XCTAssertEqual(three.padding.bottom, 12)
        XCTAssertEqual(three.alignment(in: 88), .top)
    }

    // MARK: - Segments

    func testSegmentsRoundTheListsEnds() {
        func shape(_ index: Int, of count: Int) -> ExpressiveCornerShape {
            ExpressiveListItemShapes.segmented(index: index, count: count)
                .resolved(ExpressiveListItemShapeState(), corners: ExpressiveCornerScale(), segment: nil)
        }
        let corners = ExpressiveCornerScale()
        XCTAssertEqual(
            shape(0, of: 3),
            ExpressiveCornerShape(
                topLeading: corners.large, topTrailing: corners.large,
                bottomLeading: corners.extraSmall, bottomTrailing: corners.extraSmall
            )
        )
        XCTAssertEqual(shape(1, of: 3), ExpressiveCornerShape(corners.extraSmall))
        XCTAssertEqual(shape(2, of: 3).topLeading, corners.extraSmall)
        XCTAssertEqual(shape(2, of: 3).bottomTrailing, corners.large)
        XCTAssertEqual(shape(0, of: 1), ExpressiveCornerShape(corners.large))
    }

    func testASegmentLeavesTheOtherStatesAlone() {
        let corners = ExpressiveCornerScale()
        let hovered = ExpressiveListItemShapes.segmented(index: 0, count: 3)
            .resolved(ExpressiveListItemShapeState(isHovered: true), corners: corners, segment: nil)
        XCTAssertEqual(hovered, ExpressiveCornerShape(corners.medium))
    }

    func testARowsOwnSegmentWinsOverItsLists() {
        let corners = ExpressiveCornerScale()
        let shape = ExpressiveListItemShapes.segmented(index: 1, count: 3).resolved(
            ExpressiveListItemShapeState(), corners: corners,
            segment: ExpressiveListSegment(isFirst: true, isLast: true)
        )
        XCTAssertEqual(shape, ExpressiveCornerShape(corners.extraSmall))
    }

    // MARK: - States

    func testTheStrongestStateDecidesTheShape() {
        let shapes = ExpressiveListItemShapes(
            resting: ExpressiveCornerShape(1), selected: ExpressiveCornerShape(2),
            pressed: ExpressiveCornerShape(3), focused: ExpressiveCornerShape(4),
            hovered: ExpressiveCornerShape(5), dragged: ExpressiveCornerShape(6)
        )
        var state = ExpressiveListItemShapeState(
            isPressed: true, isDragged: true, isSelected: true, isFocused: true, isHovered: true
        )
        func radius() -> ExpressiveCornerShape {
            shapes.resolved(state, corners: ExpressiveCornerScale(), segment: nil)
        }
        XCTAssertEqual(radius(), ExpressiveCornerShape(3))
        state.isPressed = false
        XCTAssertEqual(radius(), ExpressiveCornerShape(6))
        state.isDragged = false
        XCTAssertEqual(radius(), ExpressiveCornerShape(2))
        state.isSelected = false
        XCTAssertEqual(radius(), ExpressiveCornerShape(4))
        state.isFocused = false
        XCTAssertEqual(radius(), ExpressiveCornerShape(5))
        state.isHovered = false
        XCTAssertEqual(radius(), ExpressiveCornerShape(1))
    }

    func testDisabledHidesEveryOtherState() {
        let theme = ExpressiveColors.baseline(for: .light)
        let colors = ExpressiveListItemColors(container: theme.surfaceContainer)
        let state = ExpressiveListItemColorState(isEnabled: false, isSelected: true, isDragged: true)
        let palette = colors.resolved(state, in: theme)
        XCTAssertEqual(palette.container, theme.surface, "the resting container is not the disabled one")
        XCTAssertEqual(palette.headline, theme.onSurface.opacity(0.38))
        XCTAssertEqual(palette.leading, theme.onSurface.opacity(0.38))
    }

    func testDraggedIsStrongerThanSelected() {
        let theme = ExpressiveColors.baseline(for: .light)
        let colors = ExpressiveListItemColors()
        func container(_ isSelected: Bool, _ isDragged: Bool) -> Color {
            let state = ExpressiveListItemColorState(isSelected: isSelected, isDragged: isDragged)
            return colors.resolved(state, in: theme).container
        }
        XCTAssertEqual(container(true, true), theme.tertiaryContainer)
        XCTAssertEqual(container(true, false), theme.secondaryContainer)
        XCTAssertEqual(container(false, false), theme.surface)
    }

    func testAnOverrideOnlyChangesItsOwnState() {
        let theme = ExpressiveColors.baseline(for: .light)
        let colors = ExpressiveListItemColors(
            headline: .red, selected: ExpressiveListItemColors.Palette(leading: .green)
        )
        let resting = colors.resolved(ExpressiveListItemColorState(), in: theme)
        XCTAssertEqual(resting.headline, .red)
        XCTAssertEqual(resting.overline, theme.onSurfaceVariant)
        let selected = colors.resolved(ExpressiveListItemColorState(isSelected: true), in: theme)
        XCTAssertEqual(selected.headline, theme.onSecondaryContainer)
        XCTAssertEqual(selected.leading, .green)
    }
}

// MARK: - Measured

/// The same numbers off a rendered item, which is where a slot that is not empty after all, or a
/// button's own padding, would show.
@MainActor
final class ExpressiveListItemLayoutTests: XCTestCase {
    private func size<V: View>(_ view: V, width: CGFloat? = 300) -> CGSize {
        let renderer = ImageRenderer(content: view)
        renderer.proposedSize = ProposedViewSize(width: width, height: nil)
        var size = CGSize.zero
        renderer.render { measured, _ in size = measured }
        return size
    }

    private var icon: some View { Color.red.frame(width: 24, height: 24) }

    func testHeightsByLines() {
        XCTAssertEqual(size(ExpressiveListItem("One")), CGSize(width: 300, height: 56))
        XCTAssertEqual(size(ExpressiveListItem("Two", supporting: "Supporting")).height, 72)
        XCTAssertEqual(size(ExpressiveListItem("Two", overline: "Overline")).height, 72)
        XCTAssertEqual(size(ExpressiveListItem("Three", overline: "Over", supporting: "Under")).height, 88)
        XCTAssertEqual(size(ExpressiveListItem("Three", supporting: "Under\nand under")).height, 88)
    }

    func testAnActionChangesNoSize() {
        XCTAssertEqual(size(ExpressiveListItem("One", action: {})), CGSize(width: 300, height: 56))
        XCTAssertEqual(size(ExpressiveListItem("One", isOn: .constant(true))), CGSize(width: 300, height: 56))
    }

    /// In a stack with too little room the rows go over its edge, and not over each other.
    func testACrowdedRowKeepsItsHeight() {
        for item in [
            AnyView(ExpressiveListItem("One")),
            AnyView(ExpressiveListItem("One", action: {})),
            AnyView(ExpressiveListItem("One", isOn: .constant(true))),
        ] {
            let renderer = ImageRenderer(content: item)
            renderer.proposedSize = ProposedViewSize(width: 300, height: 30)
            renderer.render { size, _ in XCTAssertEqual(size.height, 56) }
        }
    }

    func testEmptySlotsTakeNoRoom() {
        let empty = size(ExpressiveListItem("One", leading: { EmptyView() }, trailing: { EmptyView() }), width: nil)
        let none = size(ExpressiveListItem("One"), width: nil)
        XCTAssertEqual(empty, none)
    }

    /// A `Toggle` takes all the width it is offered. The text should not have to give up its own.
    func testAGreedyEndLeavesTheTextItsRoom() {
        let greedy = ExpressiveListItem("One", supporting: "Supporting", trailing: {
            HStack { Spacer(minLength: 0); icon }
        })
        XCTAssertEqual(size(greedy).height, 72)
    }

    /// Too wide for the item, an end is given what there is, and wraps.
    func testAWideEndGivesWay() {
        let wide = ExpressiveListItem("One", trailing: {
            Text(verbatim: "A trailing text that is a good deal longer than three hundred points are wide")
        })
        XCTAssertEqual(size(wide).width, 300)
        XCTAssertGreaterThan(size(wide).height, 56)
    }

    /// The closure with nothing in front of it is what a tap does.
    func testATrailingClosureIsTheAction() {
        var taps = 0
        XCTAssertTrue(ExpressiveListItem("One") { taps += 1 }.isInteractive)
        // Swift would rather give an empty closure to the last parameter, which is a view.
        XCTAssertTrue(ExpressiveListItem("One") {}.isInteractive)
        XCTAssertTrue(ExpressiveListItem(Text(verbatim: "One")) {}.isInteractive)
        XCTAssertTrue((ExpressiveListItem("One", isSelected: false) { taps += 1 } leading: { icon }).isInteractive)
        XCTAssertTrue((ExpressiveListItem("One") { taps += 1 } trailing: { icon }).isInteractive)
        XCTAssertFalse(ExpressiveListItem("One", leading: { icon }).isInteractive)
        XCTAssertFalse((ExpressiveListItem { Text(verbatim: "One") } supporting: { icon }).isInteractive)
        XCTAssertEqual(taps, 0)
    }

    /// Offered no width, an item is as wide as what is in it.
    func testWidthOfItsOwn() {
        let bare = size(ExpressiveListItem("One"), width: nil).width
        let both = size(ExpressiveListItem("One", leading: { icon }, trailing: { icon }), width: nil).width
        XCTAssertEqual(both - bare, 2 * (24 + 12), accuracy: 0.01)
        let baseline = size(
            ExpressiveListItem("One", leading: { icon }, trailing: { icon }).expressiveListItemLayout(.baseline),
            width: nil
        ).width
        XCTAssertEqual(baseline - bare, 2 * (24 + 16), accuracy: 0.01)
    }

    /// An `if` between two icons makes neither of them a view of some other kind.
    func testAnIconIsAnIconWhicheverWayAnIfGoes() {
        for isOn in [true, false] {
            let item = ExpressiveListItem("One", trailing: {
                if isOn { Image(systemName: "chevron.up") } else { Image(systemName: "ellipsis") }
            })
            let bare = size(ExpressiveListItem("One"), width: nil).width
            XCTAssertEqual(size(item, width: nil).width - bare, 24 + 12, accuracy: 0.01)
        }
        let text = ExpressiveListItem("One", supporting: "Supporting", trailing: {
            if true { Text(verbatim: "100+") } else { Text(verbatim: "") }
        })
        XCTAssertEqual(size(text).height, 72)
    }

    /// The padding around an end counts towards the 48pt a control has to have: 16 and 12 of it.
    func testAControlInARowNeedsLessRoom() {
        let control = Color.red.frame(width: 18, height: 18).expressiveInteractiveSize()
        XCTAssertEqual(size(control, width: nil), CGSize(width: 48, height: 48))

        let bare = size(ExpressiveListItem("One"), width: nil).width
        let item = ExpressiveListItem("One", trailing: { control })
        XCTAssertEqual(size(item).height, 56)
        XCTAssertEqual(size(item, width: nil).width - bare, 20 + 12, accuracy: 0.01)
        XCTAssertEqual(size(item.expressiveMinimumInteractiveSize(0), width: nil).width - bare, 18 + 12, accuracy: 0.01)
        XCTAssertEqual(size(item.expressiveListItemLayout(.baseline)).height, 48 + 8 + 8)
    }

    func testASmallControlCanStillBeTouchedAllAround() {
        let small = CGRect(x: 100, y: 10, width: 20, height: 30)
        XCTAssertEqual(ExpressiveTouchTarget(size: 48).path(in: small).boundingRect, CGRect(x: 86, y: 1, width: 48, height: 48))
        XCTAssertEqual(ExpressiveTouchTarget(size: 0).path(in: small).boundingRect, small)
        let large = CGRect(x: 0, y: 0, width: 60, height: 40)
        XCTAssertEqual(
            ExpressiveTouchTarget(size: 48).path(in: large).boundingRect, CGRect(x: 0, y: -4, width: 60, height: 48)
        )
    }

    func testSegmentedListSpacesItsRows() {
        let list = ExpressiveSegmentedList {
            ExpressiveListItem("One")
            if true { ExpressiveListItem("Two") }
            ForEach(0..<2) { _ in ExpressiveListItem("More") }
        }
        XCTAssertEqual(size(list).height, 4 * 56 + 3 * 2)
        XCTAssertEqual(size(ExpressiveSegmentedList { ExpressiveListItem("One") }).height, 56)
        XCTAssertEqual(size(ExpressiveSegmentedList { EmptyView() }).height, 0)
    }

    /// How far in from the left the first line of a view is drawn, and the last.
    private func insets<V: View>(_ view: V) throws -> [Int] {
        let page = view
            .expressiveListItemColors(ExpressiveListItemColors(container: .black))
            .frame(width: 200)
            .background(Color.white)
        let image = try XCTUnwrap(ImageRenderer(content: page).cgImage)
        var pixels = [UInt8](repeating: 0, count: image.width * image.height)
        let context = try XCTUnwrap(CGContext(
            data: &pixels, width: image.width, height: image.height, bitsPerComponent: 8,
            bytesPerRow: image.width, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0
        ))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return [0, image.height - 1].map { line in
            (0..<image.width).first { pixels[line * image.width + $0] < 128 } ?? image.width
        }
    }

    /// A row that is raised is drawn last, and is not the last for that.
    func testTheEndsOfAListAreRound() throws {
        let square = try insets(ExpressiveListItem(Text(verbatim: "")))
        let round = try insets(ExpressiveSegmentedList { ExpressiveListItem(Text(verbatim: "")) })
        XCTAssertLessThan(square[0], 4)
        XCTAssertGreaterThan(round[0], 8)
        XCTAssertEqual(round[0], round[1])

        let raised = ExpressiveSegmentedList {
            ExpressiveListItem(Text(verbatim: ""))
            ExpressiveListItem(Text(verbatim: ""), isDragged: true)
            ExpressiveListItem(Text(verbatim: ""))
        }
        XCTAssertEqual(try insets(raised), round)

        for isExpanded in [false, true] {
            let opening = ExpressiveExpandableListItem(isExpanded: isExpanded) {
                ExpressiveListItem(Text(verbatim: ""))
            } rows: {
                ExpressiveListItem(Text(verbatim: ""))
                ExpressiveListItem(Text(verbatim: ""))
            }
            XCTAssertEqual(try insets(opening), round)
            XCTAssertEqual(try insets(ExpressiveSegmentedList { opening }), round)
            XCTAssertEqual(
                try insets(ExpressiveSegmentedList { opening; ExpressiveListItem(Text(verbatim: "")) }), round
            )
            XCTAssertEqual(
                try insets(ExpressiveSegmentedList { ExpressiveListItem(Text(verbatim: "")); opening }), round
            )
        }
    }

    /// The row below comes later, and would cut off the shadow.
    func testADraggedItemIsAboveTheNext() throws {
        func heightOfTheFirst(isDragged: Bool) throws -> Int {
            // The next row reaches halfway up this one.
            let page = VStack(spacing: -28) {
                ExpressiveListItem(Text(verbatim: ""), isDragged: isDragged)
                    .expressiveListItemColors(
                        ExpressiveListItemColors(container: .black, dragged: .init(container: .black, headline: .black))
                    )
                    .expressiveListItemElevation(dragged: .level0)
                ExpressiveListItem(Text(verbatim: ""))
                    .expressiveListItemColors(ExpressiveListItemColors(container: .white))
            }
            .frame(width: 40)
            let image = try XCTUnwrap(ImageRenderer(content: page).cgImage)
            var pixels = [UInt8](repeating: 0, count: image.width * image.height)
            let context = try XCTUnwrap(CGContext(
                data: &pixels, width: image.width, height: image.height, bitsPerComponent: 8,
                bytesPerRow: image.width, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0
            ))
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return (0..<image.height).filter { pixels[$0 * image.width + image.width / 2] < 128 }.count
        }
        XCTAssertEqual(try heightOfTheFirst(isDragged: false), 28)
        XCTAssertEqual(try heightOfTheFirst(isDragged: true), 56)
    }

    /// An icon that becomes another one with the state does so at once. Only its colour takes time.
    func testOnlyTheColourOfASlotIsAnimated() throws {
        guard #available(macOS 14.0, *) else { return }
        let probe = Probe(), selection = Selection()
        let window = NSWindow(
            contentRect: CGRect(x: -3000, y: -3000, width: 300, height: 80),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: ProbedItem(selection: selection, probe: probe))
        window.orderFrontRegardless()
        defer { window.close() }
        wait(0.1)
        XCTAssertEqual(Set(probe.colors).count, 1)

        probe.animations = []
        selection.isOn = true
        wait(0.5)
        XCTAssertEqual(probe.animations, [false])
        XCTAssertGreaterThan(Set(probe.colors).count, 3, "the colour did not go by steps")

        probe.animations = []
        withAnimation(.linear(duration: 0.1)) { selection.isOn = false }
        wait(0.3)
        XCTAssertEqual(probe.animations, [true], "the caller's own animation did not reach the slot")

        probe.animations = []
        selection.isDragged = true
        wait(0.3)
        XCTAssertEqual(probe.animations, [false], "the animation that raises the row is for its rank alone")
    }

    private func wait(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    private final class Selection: ObservableObject {
        @Published var isOn = false
        @Published var isDragged = false
    }

    private final class Probe {
        var animations: [Bool] = []
        var colors: [Color] = []
    }

    private struct ProbedItem: View {
        @ObservedObject var selection: Selection
        let probe: Probe

        var body: some View {
            ExpressiveListItem("Item", isSelected: selection.isOn, isDragged: selection.isDragged, action: {}, leading: {
                Glyph(isOn: selection.isOn || selection.isDragged, probe: probe)
            })
        }
    }

    private struct Glyph: View {
        @Environment(\.expressiveContentColor) private var color
        let isOn: Bool
        let probe: Probe

        var body: some View {
            let _ = probe.colors.append(color)
            Image(systemName: isOn ? "circle.fill" : "circle")
                .transaction(value: isOn) { probe.animations.append($0.animation != nil) }
        }
    }

    func testExpandableItemMeasuresItsRows() {
        func item(_ isExpanded: Bool) -> some View {
            ExpressiveExpandableListItem(isExpanded: isExpanded) {
                ExpressiveListItem("Header")
            } rows: {
                ExpressiveListItem("One")
                ExpressiveListItem("Two")
            }
        }
        XCTAssertEqual(size(item(false)).height, 56)
        XCTAssertEqual(size(item(true)).height, 3 * 56 + 2 * 2)
    }
}
