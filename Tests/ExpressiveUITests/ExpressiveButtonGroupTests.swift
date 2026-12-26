import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveButtonGroupTests: XCTestCase {
    // MARK: Presses

    private func reached(_ values: Double...) -> ExpressivePressProgress { ExpressivePressProgress(values: values) }

    /// A tap is over before the spring has gone anywhere, and still shows.
    func testAQuickTapWidensThreeQuartersOfTheWay() {
        let presses = ExpressiveButtonGroupPresses()
        presses.set(0, isPressed: true)
        presses.reach(reached(0.1))
        presses.set(0, isPressed: false)
        XCTAssertEqual(presses.widened, [0])
        presses.reach(reached(0.75))
        XCTAssertEqual(presses.widened, [0])
        presses.reach(reached(0.76))
        XCTAssertEqual(presses.widened, [])
    }

    func testAHeldButtonTurnsBackAtOnce() {
        let presses = ExpressiveButtonGroupPresses()
        presses.set(1, isPressed: true)
        presses.reach(reached(0, 1.09))
        XCTAssertEqual(presses.widened, [1], "it is held, however far it has come")
        presses.set(1, isPressed: false)
        XCTAssertEqual(presses.widened, [])
    }

    func testANewPressCallsTheReturnOff() {
        let presses = ExpressiveButtonGroupPresses()
        presses.set(0, isPressed: true)
        presses.set(0, isPressed: false)
        presses.set(0, isPressed: true)
        presses.reach(reached(0.9))
        XCTAssertEqual(presses.widened, [0])
    }

    func testEveryFingerHasItsOwnButton() {
        let presses = ExpressiveButtonGroupPresses()
        presses.set(0, isPressed: true)
        presses.set(2, isPressed: true)
        presses.reach(reached(1, 0, 0.2))
        presses.set(0, isPressed: false)
        presses.set(2, isPressed: false)
        XCTAssertEqual(presses.widened, [2])
    }

    /// Without an animation to follow, as when the group is off the screen, it does not wait for ever.
    func testAButtonThatNeverGetsThereGivesUp() {
        let presses = ExpressiveButtonGroupPresses(longestWait: 0.02)
        presses.set(0, isPressed: true)
        presses.set(0, isPressed: false)
        presses.set(1, isPressed: false)
        XCTAssertEqual(presses.widened, [0])
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        XCTAssertEqual(presses.widened, [])
    }

    // MARK: Widths

    /// Only the group's own widths count, and a stack that measures the group again at another width does
    /// not change what the buttons on the screen go by.
    func testAButtonKnowsTheWidthsThatAreItsOwn() {
        let presses = ExpressiveButtonGroupPresses()
        let cell = ExpressiveButtonGroupCell(presses: presses, index: 1, minimumWidth: 48)
        XCTAssertNil(cell.restingWidth(whenGiven: 100))
        presses.widths.measure([100, 100])
        XCTAssertEqual(cell.restingWidth(whenGiven: 100), 100)
        presses.widths.place([115, 85], atRest: [100, 100])
        presses.widths.measure([60, 60])
        XCTAssertEqual(cell.restingWidth(whenGiven: 85), 100)
        XCTAssertEqual(cell.restingWidth(whenGiven: 100), 100)
        XCTAssertNil(cell.restingWidth(whenGiven: 115), "that is the button beside it")
        XCTAssertNil(cell.restingWidth(whenGiven: 370))
        XCTAssertNil(cell.restingWidth(whenGiven: nil))
    }

    // MARK: Items

    func testAnIconBringsTheLabelCloserToTheEdge() {
        XCTAssertEqual(ExpressiveButtonGroupItem(label: "A") {}.padding.leading, 24)
        XCTAssertEqual(ExpressiveButtonGroupItem(label: "A", systemImage: "star") {}.padding.leading, 16)
        XCTAssertEqual(ExpressiveButtonGroupItem(label: "A") {}.iconContent { Color.red }.padding.leading, 16)
    }

    func testAnItemInTheMenuDoesWhatItDoesInTheRow() {
        var (runs, isOn) = (0, false)
        ExpressiveButtonGroupItem(label: "A") { runs += 1 }.menuItem.activate()
        XCTAssertEqual(runs, 1)
        let toggle = ExpressiveButtonGroupItem(label: "A", isEnabled: false, isOn: Binding { isOn } set: { isOn = $0 })
        toggle.menuItem.activate()
        XCTAssertTrue(isOn)
        XCTAssertFalse(toggle.menuItem.isEnabled)
        XCTAssertEqual(toggle.traits.limit, 24)
        let custom = ExpressiveButtonGroupItem.custom(
            weight: 2, compressionLimit: nil, menuItem: .init("B") { runs += 1 }
        ) { Color.red }
        custom.menuItem.activate()
        XCTAssertEqual(runs, 2)
        XCTAssertEqual(custom.traits.weight, 2)
        XCTAssertNil(custom.traits.limit)
    }

    // MARK: Sizes

    private func items(_ labels: String...) -> [ExpressiveButtonGroupItem] {
        labels.map { ExpressiveButtonGroupItem(label: LocalizedStringKey($0)) {} }
    }

    func testAGroupIsAsWideAsItNeedsToBeAndLeavesRoomForAFinger() {
        let digit = ExpressiveButtonStyle.minimumWidth
        let size = laidOut(ExpressiveButtonGroup(items: items("1", "2")), offered: ProposedViewSize(width: 370, height: nil))
        XCTAssertEqual(size.width, 2 * digit + 12, accuracy: 0.5)
        XCTAssertEqual(size.height, 48)
        XCTAssertEqual(laidOut(ExpressiveButtonGroup(items: [])).width, 0)
    }

    func testAWeightTakesTheWholeWidth() {
        let group = ExpressiveButtonGroup(items: [.init(label: "A", weight: 1) {}, .init(label: "B") {}])
        XCTAssertEqual(laidOut(group, offered: ProposedViewSize(width: 370, height: nil)).width, 370, accuracy: 0.01)
        XCTAssertLessThan(laidOut(group).width, 200)
    }

    func testTheMinimumInteractiveSizeIsTheReservedOne() {
        let group = ExpressiveButtonGroup(items: items("A")).expressiveMinimumInteractiveSize(0)
        XCTAssertEqual(laidOut(group).height, 40)
    }

    func testAConnectedGroupFillsTheWidthInEqualParts() {
        let group = ExpressiveConnectedButtonGroup(
            selection: .constant(1), options: (0..<3).map { .init(value: $0, label: "A") }
        )
        XCTAssertEqual(laidOut(group, offered: ProposedViewSize(width: 324, height: nil)), CGSize(width: 324, height: 48))
    }

    /// Five segments of 40 with 2 between them, and the 48 that the first and the last are owed.
    func testAColumnOfSegments() {
        let group = ExpressiveConnectedButtonGroup(
            selection: .constant(1), arrangement: .vertical, options: (0..<5).map { .init(value: $0, label: "A") }
        )
        XCTAssertEqual(laidOut(group).height, 5 * 40 + 4 * 2 + 8, accuracy: 0.01)
    }

    // MARK: Corners

    private func corners(_ shape: ExpressiveButtonShape, pressed: Bool = false, on: Bool = false) -> [CGFloat] {
        let radii = shape.corners(for: .small, isPressed: pressed, isOn: on, in: ExpressiveCornerScale())
            .radii(in: CGSize(width: 100, height: 40))
        return [radii.topLeading, radii.topTrailing, radii.bottomLeading, radii.bottomTrailing]
    }

    func testConnectedCorners() {
        XCTAssertEqual(corners(.connectedLeading), [20, 8, 20, 8])
        XCTAssertEqual(corners(.connectedMiddle), [8, 8, 8, 8])
        XCTAssertEqual(corners(.connectedTrailing), [8, 20, 8, 20])
        XCTAssertEqual(corners(.connectedLeading, pressed: true), [20, 4, 20, 4])
        XCTAssertEqual(corners(.connectedMiddle, on: true), [20, 20, 20, 20])
        XCTAssertEqual(corners(.connectedMiddle, pressed: true, on: true), [4, 4, 4, 4], "a press wins")
    }

    /// `CornerSize(100)` above an 8: the two are scaled down together, 40 and 8 into 40.
    func testTheTopOfAColumnKeepsMoreThanHalf() {
        let top = corners(.connected(bottomLeading: false, bottomTrailing: false))
        XCTAssertEqual(top[0], 40 * 40 / 48, accuracy: 0.001)
        XCTAssertEqual(top[2], 8 * 40 / 48, accuracy: 0.001)
    }

    // MARK: Choosing

    func testChoosingOneAndAnyNumber() {
        var (one, many): (Int, Set<Int>) = (0, [1])
        let single = ExpressiveGroupSelection.single(Binding { one } set: { one = $0 })
        XCTAssertTrue(single.contains(0))
        XCTAssertNil(single.membership(of: 0), "one of several is not a toggle")
        let multiple = ExpressiveGroupSelection.multiple(Binding { many } set: { many = $0 })
        multiple.membership(of: 2)?.wrappedValue = true
        multiple.membership(of: 1)?.wrappedValue = false
        XCTAssertEqual(many, [2])
        XCTAssertFalse(multiple.contains(1))
    }

    #if os(macOS)
    // MARK: On the screen

    /// Where every button is, looked at between one frame and the next.
    @MainActor private final class Film {
        private(set) var frames: [[Int: CGRect]] = []
        var latest: [Int: CGRect] = [:]

        func roll(_ seconds: TimeInterval) {
            let end = Date().addingTimeInterval(seconds)
            while Date() < end {
                settle(0.004)
                if latest != frames.last { frames.append(latest) }
            }
        }
    }

    private struct Filmed: View {
        let presses: ExpressiveButtonGroupPresses
        let film: Film

        var body: some View {
            ExpressiveButtonGroupRow(presses: presses, count: 3, spacing: 2, ratio: 0.15, alignment: .top) {
                ForEach(0..<3, id: \.self) { index in
                    ExpressiveButtonGroupCustomCell {
                        GeometryReader { proxy -> Color in
                            let frame = proxy.frame(in: .global)
                            MainActor.assumeIsolated { film.latest[index] = frame }
                            return Color.clear
                        }
                        .frame(height: 40)
                    }
                    .layoutValue(key: ExpressiveButtonGroupCell.Traits.self, value: .init(weight: 1, limit: 24))
                }
                Color.clear.frame(width: 0, height: 0)
            }
            .frame(width: 304)
        }
    }

    /// The press jumps from one segment to the next while the first is still on its way back.
    func testSegmentsNeitherOverlapNorPart() throws {
        let (presses, film) = (ExpressiveButtonGroupPresses(), Film())
        let window = offscreenWindow(Filmed(presses: presses, film: film), size: CGSize(width: 400, height: 100))
        defer { window.close() }
        presses.set(0, isPressed: true)
        film.roll(0.05)
        presses.set(0, isPressed: false)
        presses.set(1, isPressed: true)
        film.roll(0.12)
        presses.set(1, isPressed: false)
        film.roll(0.6)

        XCTAssertGreaterThan(film.frames.count, 10, "nothing was animated")
        XCTAssertGreaterThan(film.frames.compactMap { $0[1]?.width }.max() ?? 0, 108)
        for frame in film.frames {
            let (first, second, third) = (frame[0]!, frame[1]!, frame[2]!)
            XCTAssertEqual(second.minX - first.maxX, 2, accuracy: 0.01)
            XCTAssertEqual(third.minX - second.maxX, 2, accuracy: 0.01)
            XCTAssertEqual(third.maxX - first.minX, 304, accuracy: 0.01)
        }
        let last = try XCTUnwrap(film.frames.last)
        XCTAssertEqual(last[0]!.width, 100, accuracy: 0.01)
        XCTAssertEqual(last[1]!.width, 100, accuracy: 0.01)
    }

    func testARightToLeftGroupStartsAtTheRight() {
        let frames = layOut(in: CGSize(width: 400, height: 100), direction: .rightToLeft) { log in
            ExpressiveButtonGroup(items: ["a", "b"].map { name in
                .custom(menuItem: .init("A") {}) { Color.red.frame(width: 60, height: 40).logFrame(name, to: log) }
            })
        }
        XCTAssertEqual(frames["a"].minX - frames["b"].maxX, 12, accuracy: 0.01)
    }

    /// A line between two buttons is a point wide. A button is owed the room for a finger.
    func testOnlyAButtonIsOwedRoomForAFinger() {
        let frames = layOut(in: CGSize(width: 400, height: 100), direction: .leftToRight) { log in
            ExpressiveButtonGroup(items: [
                .custom(compressionLimit: nil, menuItem: .init("Line") {}) {
                    Color.red.frame(width: 1, height: 24).logFrame("line", to: log)
                },
                .custom(menuItem: .init("A") {}) {
                    Button("A", systemImage: "star") {}
                        .buttonStyle(.expressiveIcon(.filled, size: .extraSmall)).logFrame("button", to: log)
                }
            ]).logFrame("group", to: log)
        }
        XCTAssertEqual(frames["line"].width, 1, accuracy: 0.01)
        XCTAssertEqual(frames["button"].minX - frames["line"].maxX, 12, accuracy: 0.01)
        XCTAssertEqual(frames["group"].width, 1 + 12 + 48, accuracy: 0.01)
    }

    /// Compose's `Modifier.align`, for one item among others.
    func testAnItemCanBeAlignedOnItsOwn() {
        let frames = layOut(in: CGSize(width: 400, height: 200), direction: .leftToRight) { log in
            ExpressiveButtonGroup(items: [
                .custom(menuItem: .init("Tall") {}) { Color.red.frame(width: 60, height: 100).logFrame("tall", to: log) },
                .custom(menuItem: .init("Low") {}) {
                    Color.red.frame(width: 60, height: 40).logFrame("low", to: log).alignmentGuide(.top) { $0.height - 100 }
                },
                .custom(menuItem: .init("High") {}) { Color.red.frame(width: 60, height: 40).logFrame("high", to: log) }
            ])
        }
        XCTAssertEqual(frames["low"].maxY, frames["tall"].maxY, accuracy: 0.01)
        XCTAssertEqual(frames["high"].minY, frames["tall"].minY, accuracy: 0.01)
    }

    /// Its buttons would be as wide as the dialog, and widen the one that opened it.
    func testADialogFromAButtonIsNotInTheGroup() {
        let log = FrameLog()
        let window = offscreenWindow(
            ExpressiveButtonGroup(items: [
                .custom(menuItem: .init("Ask") {}) {
                    Button("Ask") {}
                        .buttonStyle(.expressive)
                        .expressiveDialog(isPresented: .constant(true)) {
                            VStack {
                                Color.clear.frame(width: 250, height: 10)
                                Button("OK") {}.buttonStyle(.expressive).logFrame("ok", to: log)
                            }
                        }
                }
            ]),
            size: CGSize(width: 400, height: 400)
        )
        defer { window.close() }
        settle(0.3)
        XCTAssertGreaterThan(log["ok"].width, 0, "the dialog is not there")
        XCTAssertLessThan(log["ok"].width, 100)
    }

    /// SwiftUI gives a sheet the environment of the view it is attached to, group and all.
    func testNeitherIsASheet() {
        let log = FrameLog()
        let window = offscreenWindow(
            ExpressiveButtonGroup(items: [
                .custom(menuItem: .init("Ask") {}) {
                    Button("Ask") {}
                        .buttonStyle(.expressive)
                        .sheet(isPresented: .constant(true)) {
                            VStack {
                                Color.clear.frame(width: 250, height: 10)
                                Button("OK") {}.buttonStyle(.expressive).logFrame("ok", to: log)
                            }
                        }
                }
            ]),
            size: CGSize(width: 400, height: 400)
        )
        defer {
            window.sheets.forEach(window.endSheet)
            window.close()
        }
        settle(0.5)
        XCTAssertGreaterThan(log["ok"].width, 0, "the sheet is not there")
        XCTAssertLessThan(log["ok"].width, 100)
    }

    /// Each is as wide as its label, and not half of the item.
    func testTwoButtonsInOnePlace() {
        let frames = layOut(in: CGSize(width: 400, height: 100), direction: .leftToRight) { log in
            ExpressiveButtonGroup(items: [
                .custom(menuItem: .init("Both") {}) {
                    HStack(spacing: 4) {
                        ForEach(["One", "Two, longer"], id: \.self) { name in
                            Button {} label: { Text(name).logFrame(name, to: log) }
                                .buttonStyle(.expressive).logFrame(name + " button", to: log)
                        }
                    }
                }
            ])
        }
        for name in ["One", "Two, longer"] {
            XCTAssertEqual(frames[name + " button"].width - frames[name].width, 32, accuracy: 0.5, name)
        }
    }

    /// The column is as wide as its widest segment, whatever the row was before.
    func testARowThatBecomesAColumn() {
        struct Turning: View {
            let log: FrameLog
            @State private var arrangement = ExpressiveConnectedButtonGroupArrangement.equalWidths

            var body: some View {
                ExpressiveConnectedButtonGroup(
                    selection: .constant(0), arrangement: arrangement,
                    options: ["A", "A longer label"].enumerated().map { index, name in
                        ExpressiveConnectedButtonGroupOption(value: index, label: "")
                            .labelContent { Text(name).logFrame(name, to: log) }
                    }
                )
                .logFrame("group", to: log)
                .onAppear { DispatchQueue.main.async { arrangement = .vertical } }
            }
        }
        let log = FrameLog()
        let window = offscreenWindow(Turning(log: log), size: CGSize(width: 400, height: 200))
        defer { window.close() }
        settle(0.3)
        XCTAssertLessThan(log["group"].width, 200)
        for name in ["A", "A longer label"] {
            XCTAssertEqual(log[name].midX, log["group"].midX, accuracy: 0.5, name)
        }
    }
    #endif
}
