import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveSegmentedButtonsTests: XCTestCase {
    private let theme = ExpressiveColors.baselineLight

    // MARK: Widths

    private func frames(
        _ count: Int, widest: CGFloat, overlap: CGFloat = 1, fills: Bool = false, in available: CGFloat? = nil,
        pixel: CGFloat = 0
    ) -> [CGRect] {
        ExpressiveSegmentedRow.frames(
            count: count, widest: widest, overlap: overlap, fillsWidth: fills, available: available, pixel: pixel
        )
    }

    func testEverySegmentIsAsWideAsTheWidest() {
        XCTAssertEqual(frames(3, widest: 91).map(\.width), [91, 91, 91])
        XCTAssertEqual(frames(3, widest: 91).map(\.minX), [0, 90, 180], "one border lies on the next")
        XCTAssertEqual(frames(2, widest: 20).map(\.width), [58, 58], "ButtonDefaults.MinWidth")
    }

    func testARowNeverTakesMoreThanThereIs() {
        XCTAssertEqual(frames(3, widest: 200, in: 301).map(\.width), [101, 101, 101])
        XCTAssertEqual(frames(3, widest: 91, in: 1000).last?.maxX, 271)
        XCTAssertEqual(frames(3, widest: 91, in: .infinity).last?.maxX, 271)
        XCTAssertEqual(frames(3, widest: 91, fills: true, in: 370).last?.maxX, 370)
        XCTAssertEqual(frames(3, widest: 91, fills: true).last?.maxX, 271, "there is nothing to fill")
        XCTAssertEqual(frames(0, widest: 91), [])
        XCTAssertTrue(frames(4, widest: 91, in: 0).allSatisfy { $0.width >= 0 })
    }

    /// The thirds of 370 are no whole number of pixels. The borders have to be, and to meet.
    func testSegmentsBeginAndEndOnAPixel() {
        let frames = frames(3, widest: 91, fills: true, in: 370, pixel: 1 / 3)
        for (one, next) in zip(frames, frames.dropFirst()) {
            XCTAssertEqual(one.maxX - next.minX, 1, accuracy: 0.0001)
            XCTAssertEqual((next.minX * 3).rounded(), next.minX * 3, accuracy: 0.0001)
        }
        XCTAssertEqual(frames.last?.maxX ?? 0, 370, accuracy: 0.0001)
        XCTAssertEqual(self.frames(1, widest: 91.1, pixel: 1 / 3)[0].width, 91 + 1 / 3, accuracy: 0.0001)
    }

    // MARK: Corners

    func testOnlyTheEndsOfARowAreRound() {
        let base = ExpressiveCornerShape(8)
        func corners(_ index: Int, _ count: Int) -> [CGFloat] {
            let radii = base.segment(index, of: count).radii(in: CGSize(width: 90, height: 40))
            return [radii.topLeading, radii.topTrailing, radii.bottomLeading, radii.bottomTrailing]
        }
        XCTAssertEqual(corners(0, 3), [8, 0, 8, 0])
        XCTAssertEqual(corners(1, 3), [0, 0, 0, 0])
        XCTAssertEqual(corners(2, 3), [0, 8, 0, 8])
        XCTAssertEqual(corners(0, 1), [8, 8, 8, 8])
    }

    /// A border that is not mirrored has its round corners where the container has its square ones.
    func testTheBorderIsMirroredWithTheContainer() {
        guard #available(iOS 17.0, macOS 14.0, *) else { return }
        let shape = ExpressiveCornerShape(leading: .full)
        XCTAssertEqual(ExpressiveButtonBorder(shape: shape, width: 1).layoutDirectionBehavior, shape.layoutDirectionBehavior)
    }

    func testATallRowIsNotSoRoundThatItCutsIntoItsLabel() {
        let shape = ExpressiveSegmentLook(colors: .init(), borderWidth: 1, contentPadding: nil).base(nil)
        XCTAssertEqual(shape.radii(in: CGSize(width: 90, height: 40)).topLeading, 20)
        let radius = shape.radii(in: CGSize(width: 200, height: 160)).topLeading
        XCTAssertLessThan(radius, 80)
        // The corner of the label, 12 in and 8 down, is inside the curve.
        XCTAssertLessThanOrEqual(hypot(radius - 12, radius - 8), radius + 0.001)
    }

    // MARK: Colours

    func testColoursAreTheTokens() {
        let colors = ExpressiveSegmentedButtonColors()
        let active = colors.palette(in: theme, isEnabled: true, isSelected: true)
        XCTAssertEqual(active.container, theme.secondaryContainer)
        XCTAssertEqual(active.content, theme.onSecondaryContainer)
        XCTAssertEqual(active.border, theme.outline)
        let inactive = colors.palette(in: theme, isEnabled: true, isSelected: false)
        XCTAssertEqual(inactive.container, .clear)
        XCTAssertEqual(inactive.content, theme.onSurface)
        XCTAssertEqual(inactive.border, theme.outline)
        let disabled = colors.palette(in: theme, isEnabled: false, isSelected: true)
        XCTAssertEqual(disabled.container, theme.secondaryContainer, "it is still the choice")
        XCTAssertEqual(disabled.content, theme.onSurface.opacity(0.38))
        XCTAssertEqual(disabled.border, theme.outline.opacity(0.12))
        XCTAssertEqual(colors.palette(in: theme, isEnabled: false, isSelected: false).container, .clear)
    }

    func testEveryColourCanBeReplacedByItself() {
        let colors = ExpressiveSegmentedButtonColors(
            activeContainer: .red, inactiveContent: .green, disabledActiveBorder: .blue, disabledInactiveContainer: .yellow
        )
        XCTAssertEqual(colors.palette(in: theme, isEnabled: true, isSelected: true).container, .red)
        XCTAssertEqual(colors.palette(in: theme, isEnabled: true, isSelected: true).border, theme.outline)
        XCTAssertEqual(colors.palette(in: theme, isEnabled: true, isSelected: false).content, .green)
        XCTAssertEqual(colors.palette(in: theme, isEnabled: false, isSelected: true).border, .blue)
        XCTAssertEqual(colors.palette(in: theme, isEnabled: false, isSelected: false).container, .yellow)
    }

    // MARK: Content

    /// 13 to the side of where it is with an icon: half of the 18 and the 8 that are kept for one.
    func testTheLabelStandsInTheMiddleUntilThereIsAnIcon() {
        XCTAssertEqual(ExpressiveSegmentContentLayout.labelOffset(icon: 26, share: 1), 26)
        XCTAssertEqual(ExpressiveSegmentContentLayout.labelOffset(icon: 26, share: 0), 13)
    }

    private func options(_ labels: String...) -> [ExpressiveSegmentedButtonOption<Int>] {
        labels.enumerated().map { .init(value: $0, label: LocalizedStringKey($1)) }
    }

    func testARowIsNoWiderSelectedThanNot() {
        let size = laidOut(ExpressiveSegmentedButtons(selection: .constant(Set<Int>()), options: options("Day", "Month")))
        let selected = laidOut(ExpressiveSegmentedButtons(selection: .constant([0, 1]), options: options("Day", "Month")))
        XCTAssertEqual(size, selected)
        XCTAssertEqual(size.height, 48, "40 to look at and 48 to touch")
    }

    func testARowHugsItsLabelsUnlessItIsToldToFill() {
        let offered = ProposedViewSize(width: 600, height: nil)
        let narrow = options("A", "B").map { $0.labelContent { Color.red.frame(width: 4, height: 20) } }
        let row = ExpressiveSegmentedButtons(selection: .constant(0), options: narrow)
        XCTAssertEqual(laidOut(row, offered: offered).width, 115, "58 twice, less the border they share")
        let filling = ExpressiveSegmentedButtons(selection: .constant(0), fillsWidth: true, options: narrow)
        XCTAssertEqual(laidOut(filling, offered: offered).width, 600)
    }

    func testALongLabelMakesTheRowTaller() {
        let row = ExpressiveSegmentedButtons(
            selection: .constant(0), options: options("A", "A label that does not fit on one line")
        )
        XCTAssertGreaterThan(laidOut(row, offered: ProposedViewSize(width: 240, height: nil)).height, 56)
    }

    func testNoOptionsTakeNoRoom() {
        XCTAssertEqual(laidOut(ExpressiveSegmentedButtons(selection: .constant(0), options: [])).width, 0)
    }

    func testOnlyASegmentWithAnIconShowsOneUnselected() {
        XCTAssertNil(options("A")[0].restingIconView)
        XCTAssertNotNil(options("A")[0].selectedIconView)
        XCTAssertNotNil(ExpressiveSegmentedButtonOption(value: 0, label: "A", systemImage: "star").restingIconView)
        XCTAssertNil(ExpressiveSegmentedButtonOption(value: 0, label: "A", selectedSystemImage: nil).selectedIconView)
        XCTAssertNotNil(options("A")[0].iconContent { Color.red }.restingIconView)
    }

    #if os(macOS)
    func testARightToLeftRowStartsAtTheRight() {
        let frames = layOut(in: CGSize(width: 400, height: 100), direction: .rightToLeft) { log in
            ExpressiveSegmentedButtons(selection: .constant(0), options: [
                ExpressiveSegmentedButtonOption(value: 0, label: "").labelContent {
                    Color.red.frame(width: 40, height: 20).logFrame("first", to: log)
                }
                .selectedIconContent { Color.blue.frame(width: 18, height: 18).logFrame("icon", to: log) },
                ExpressiveSegmentedButtonOption(value: 1, label: "").labelContent {
                    Color.red.frame(width: 40, height: 20).logFrame("second", to: log)
                },
            ])
        }
        XCTAssertGreaterThan(frames["first"].minX, frames["second"].maxX)
        XCTAssertEqual(frames["icon"].minX - frames["first"].maxX, 8, accuracy: 0.01)
        XCTAssertEqual(frames["icon"].midY, frames["first"].midY, accuracy: 0.01)
    }

    /// The label is on its way for as long as `fastSpatial` takes, and does not start there.
    func testTheLabelMakesWayForTheCheckmark() {
        let (log, model) = (FrameLog(), Model())
        let window = offscreenWindow(Choice(model: model, log: log), size: CGSize(width: 300, height: 100))
        defer { window.close() }
        let start = log["label"].minX
        model.selection = 0
        settle(0.03)
        XCTAssertLessThan(log["label"].minX - start, 13)
        settle(0.8)
        XCTAssertEqual(log["label"].minX - start, 13, accuracy: 0.01)
    }

    private final class Model: ObservableObject {
        @Published var selection = 1
    }

    private struct Choice: View {
        @ObservedObject var model: Model
        let log: FrameLog

        var body: some View {
            ExpressiveSegmentedButtons(selection: $model.selection, options: [
                ExpressiveSegmentedButtonOption(value: 0, label: "").labelContent {
                    Color.red.frame(width: 40, height: 20).logFrame("label", to: log)
                },
                ExpressiveSegmentedButtonOption(value: 1, label: "B"),
            ])
        }
    }
    #endif
}
