import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveSwipeToDismissAnchorsTests: XCTestCase {
    private let both = ExpressiveSwipeToDismissAnchors(width: 400)
    private let threshold: (CGFloat) -> CGFloat = { _ in 56 }

    private func target(
        _ offset: CGFloat, _ velocity: CGFloat, in anchors: ExpressiveSwipeToDismissAnchors? = nil
    ) -> ExpressiveSwipeToDismissValue {
        (anchors ?? both).target(offset: offset, velocity: velocity, threshold: threshold)
    }

    func testAFingerAtRestGoesByTheNearerEnd() {
        XCTAssertEqual(target(199, 0), .settled)
        XCTAssertEqual(target(200, 0), .startToEnd, "the later of two that are equally near")
        XCTAssertEqual(target(-201, 0), .endToStart)
    }

    func testASlowSwipeGoesByTheThreshold() {
        XCTAssertEqual(target(55, 50), .settled)
        XCTAssertEqual(target(56, 50), .startToEnd)
        XCTAssertEqual(target(-55, -50), .settled)
        XCTAssertEqual(target(-56, -50), .endToStart)
    }

    /// Going back, it is measured from the end the row was going to.
    func testChangingOnesMindCountsFromTheOtherEnd() {
        XCTAssertEqual(target(345, -50), .startToEnd)
        XCTAssertEqual(target(344, -50), .settled)
        XCTAssertEqual(target(-344, 50), .settled)
    }

    func testAFlickGoesOnToTheNextEnd() {
        XCTAssertEqual(target(1, 125), .startToEnd)
        XCTAssertEqual(target(1, 124), .settled)
        XCTAssertEqual(target(-1, -125), .endToStart)
        XCTAssertEqual(target(300, -125), .settled)
        XCTAssertEqual(target(0, 2000), .settled, "it is already at one")
    }

    func testADirectionThatIsOffIsNeverTheTarget() {
        let onlyForwards = ExpressiveSwipeToDismissAnchors(width: 400, dismissesEndToStart: false)
        XCTAssertEqual(onlyForwards.range, 0...400)
        XCTAssertNil(onlyForwards.position(of: .endToStart))
        XCTAssertEqual(target(0, -2000, in: onlyForwards), .settled)
        let neither = ExpressiveSwipeToDismissAnchors(
            width: 400, dismissesStartToEnd: false, dismissesEndToStart: false
        )
        XCTAssertEqual(neither.range, 0...0)
        XCTAssertEqual(target(0, 2000, in: neither), .settled)
    }
}

@MainActor
final class ExpressiveSwipeToDismissStateTests: XCTestCase {
    private func makeState(
        _ value: ExpressiveSwipeToDismissValue = .settled, width: CGFloat = 400
    ) -> ExpressiveSwipeToDismissState {
        let state = ExpressiveSwipeToDismissState(initialValue: value)
        state.setVisible(true)
        state.updateAnchors(ExpressiveSwipeToDismissAnchors(width: width))
        return state
    }

    private func release(
        _ state: ExpressiveSwipeToDismissState, velocity: CGFloat = 0,
        confirm: (ExpressiveSwipeToDismissValue) -> Bool = { _ in true }
    ) {
        state.endDrag(velocity: velocity, threshold: { _ in 56 }, confirm: confirm)
    }

    /// Runs an animation at 60 frames a second and returns how many it took.
    @discardableResult
    private func run(_ state: ExpressiveSwipeToDismissState) -> Int {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        var frame = 0
        while state.movement != nil, frame < 1000 {
            state.advance(to: start.addingTimeInterval(Double(frame) / 60))
            frame += 1
        }
        return frame
    }

    func testASwipe() {
        let state = makeState()
        state.beginDrag()
        state.drag(to: 60)
        XCTAssertEqual(state.offset, 60)
        XCTAssertEqual(state.dismissDirection, .startToEnd)
        XCTAssertEqual(state.targetValue, .settled)
        XCTAssertEqual(state.progress, 1, "there and back are the same place")

        state.drag(to: 220)
        XCTAssertEqual(state.currentValue, .startToEnd, "it changes halfway")
        XCTAssertEqual(state.targetValue, .startToEnd)
        XCTAssertEqual(state.settledValue, .settled)
        XCTAssertEqual(state.progress, 0.55, accuracy: 0.001)

        release(state, velocity: 10)
        XCTAssertEqual(state.settledValue, .settled, "not before it is there")
        XCTAssertEqual(run(state), 19, "300ms, and the frame it starts on")
        XCTAssertEqual(state.offset, 400)
        XCTAssertEqual(state.settledValue, .startToEnd)
        XCTAssertEqual(state.takeDismissal(), .startToEnd)
        XCTAssertNil(state.takeDismissal(), "once")
    }

    func testTheRowStaysBetweenItsEnds() {
        let state = makeState()
        state.beginDrag()
        state.drag(to: 900)
        XCTAssertEqual(state.offset, 400)
        release(state)
        XCTAssertNil(state.movement, "there is nowhere left to go")
        XCTAssertEqual(state.settledValue, .startToEnd)

        let forwards = makeState()
        forwards.updateAnchors(ExpressiveSwipeToDismissAnchors(width: 400, dismissesEndToStart: false))
        forwards.beginDrag()
        forwards.drag(to: -50)
        XCTAssertEqual(forwards.offset, 0)
    }

    func testTheMovementIsATween() {
        let movement = ExpressiveSwipeToDismissState.Movement(
            from: 100, to: 400, target: .startToEnd, isRequested: false
        )
        XCTAssertEqual(movement.position(at: 0), 100)
        XCTAssertEqual(movement.position(at: 1), 400)
        XCTAssertEqual(movement.position(at: 2), 400)
        XCTAssertGreaterThan(movement.position(at: 0.5), 100 + 300 * 0.7, "FastOutSlowIn, not linear")
    }

    func testARowCanBeKept() {
        let state = makeState()
        state.beginDrag()
        state.drag(to: -300)
        var asked: [ExpressiveSwipeToDismissValue] = []
        release(state, confirm: { asked.append($0); return false })
        run(state)
        XCTAssertEqual(asked, [.endToStart])
        XCTAssertEqual(state.offset, 0)
        XCTAssertEqual(state.settledValue, .settled)
        XCTAssertNil(state.takeDismissal())
    }

    func testGoingBackAsksNobody() {
        let state = makeState()
        state.beginDrag()
        state.drag(to: 20)
        release(state, confirm: { _ in XCTFail("nothing is being dismissed"); return false })
        run(state)
        XCTAssertEqual(state.offset, 0)
    }

    func testAFingerCatchesARowOnItsWay() {
        let state = makeState()
        state.beginDrag()
        state.drag(to: 100)
        release(state, velocity: 500)
        state.advance(to: Date(timeIntervalSinceReferenceDate: 0))
        state.advance(to: Date(timeIntervalSinceReferenceDate: 0.1))
        let caught = state.offset
        XCTAssertGreaterThan(caught, 100)
        state.beginDrag()
        XCTAssertNil(state.movement)
        XCTAssertEqual(state.offset, caught)
    }

    func testFromCode() {
        let state = makeState()
        state.dismiss(.endToStart)
        XCTAssertEqual(state.targetValue, .endToStart, "from the first frame, not from halfway")
        run(state)
        XCTAssertEqual(state.settledValue, .endToStart)
        XCTAssertEqual(state.takeDismissal(), .endToStart)

        state.reset()
        XCTAssertEqual(state.targetValue, .settled)
        run(state)
        XCTAssertEqual(state.offset, 0)

        state.snap(to: .endToStart)
        XCTAssertEqual(state.offset, -400)
        XCTAssertEqual(state.takeDismissal(), .endToStart, "again, because it is another time")
    }

    func testWithoutABoxItOnlyRemembers() {
        let state = ExpressiveSwipeToDismissState()
        state.dismiss(.startToEnd)
        XCTAssertNil(state.movement)
        XCTAssertEqual(state.settledValue, .startToEnd)
        XCTAssertEqual(state.offset, 0)
        state.updateAnchors(ExpressiveSwipeToDismissAnchors(width: 320))
        XCTAssertEqual(state.offset, 320)
    }

    func testARowThatScrollsAwayArrives() {
        let state = makeState()
        state.dismiss(.startToEnd)
        state.setVisible(false)
        XCTAssertNil(state.movement)
        XCTAssertEqual(state.settledValue, .startToEnd)
        XCTAssertEqual(state.offset, 400)
    }

    func testARowTakenAwayUnderAFingerGoesBack() {
        let state = makeState()
        state.beginDrag()
        state.drag(to: 300)
        state.setVisible(false)
        XCTAssertEqual(state.offset, 0)
        XCTAssertEqual(state.targetValue, .settled)
        release(state, velocity: 500)
        XCTAssertNil(state.movement)
        XCTAssertNil(state.takeDismissal())
    }

    func testAnotherWidthKeepsTheRowWhereItWas() {
        let state = makeState(.startToEnd)
        XCTAssertEqual(state.offset, 400)
        state.updateAnchors(ExpressiveSwipeToDismissAnchors(width: 800))
        XCTAssertEqual(state.offset, 800)
        state.updateAnchors(ExpressiveSwipeToDismissAnchors(width: 0))
        XCTAssertEqual(state.offset, 800, "a row that is not laid out has no say")
        state.updateAnchors(ExpressiveSwipeToDismissAnchors(width: 800, dismissesStartToEnd: false))
        XCTAssertEqual(state.offset, 0)
        XCTAssertEqual(state.settledValue, .settled)
    }

    func testTurningThePhoneMidwayArrives() {
        let state = makeState()
        state.beginDrag()
        state.drag(to: 100)
        release(state, velocity: 500)
        state.updateAnchors(ExpressiveSwipeToDismissAnchors(width: 800))
        XCTAssertEqual(state.offset, 800)
        XCTAssertEqual(state.settledValue, .startToEnd)
    }

    func testAStrayEndIsIgnored() {
        let state = makeState()
        release(state, velocity: 2000)
        state.drag(to: 100)
        state.advance(to: Date())
        XCTAssertEqual(state.offset, 0)
        XCTAssertNil(state.movement)
    }
}

@MainActor
final class ExpressiveSwipeToDismissBoxTests: XCTestCase {
    /// Which columns of a box 100pt wide show its background, with the row 30pt on its way.
    private func uncovered(_ offset: CGFloat, _ direction: LayoutDirection) throws -> ClosedRange<Int>? {
        let state = ExpressiveSwipeToDismissState()
        state.updateAnchors(ExpressiveSwipeToDismissAnchors(width: 100))
        state.beginDrag()
        state.drag(to: offset)
        let box = ExpressiveSwipeToDismissBox(state: state) {
            Color.black.frame(width: 100, height: 4)
        } background: { _ in
            Color.white
        }
        .clipped()
        .environment(\.layoutDirection, direction)

        let image = try XCTUnwrap(ImageRenderer(content: box).cgImage)
        XCTAssertEqual(image.width, 100)
        var pixels = [UInt8](repeating: 0, count: image.width * image.height)
        let context = try XCTUnwrap(CGContext(
            data: &pixels, width: image.width, height: image.height, bitsPerComponent: 8,
            bytesPerRow: image.width, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0
        ))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let light = pixels[image.width..<image.width * 2].indices.filter { pixels[$0] > 128 }
        guard let first = light.first, let last = light.last else { return nil }
        return first - image.width...last - image.width
    }

    /// The row uncovers the side it sets off from, whichever side that is.
    func testTheRowFollowsTheReadingDirection() throws {
        XCTAssertNil(try uncovered(0, .leftToRight))
        XCTAssertEqual(try uncovered(30, .leftToRight), 0...29)
        XCTAssertEqual(try uncovered(-30, .leftToRight), 70...99)
        XCTAssertEqual(try uncovered(30, .rightToLeft), 70...99)
        XCTAssertEqual(try uncovered(-30, .rightToLeft), 0...29)
    }

    /// A box that is given another state goes on with that one, which knows nothing of the row yet.
    func testAnotherStateTakesOver() {
        let first = ExpressiveSwipeToDismissState(), second = ExpressiveSwipeToDismissState()
        func box(_ state: ExpressiveSwipeToDismissState) -> some View {
            ExpressiveSwipeToDismissBox(state: state) {
                Color.black.frame(width: 100, height: 4)
            } background: { _ in
                Color.white
            }
        }
        let window = NSWindow(
            contentRect: CGRect(x: -3000, y: -3000, width: 100, height: 40),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: box(first))
        window.contentView = host
        window.orderFrontRegardless()
        defer { window.close() }
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        XCTAssertEqual(first.anchors?.width, 100)

        host.rootView = box(second)
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        XCTAssertEqual(second.anchors?.width, 100)
        second.dismiss(.startToEnd)
        XCTAssertNotNil(second.movement, "there is a box on screen to run it")
    }

    func testABoxIsAsBigAsItsRow() {
        let box = ExpressiveSwipeToDismissBox {
            ExpressiveListItem("One")
        } background: { _ in
            Color.red
        }
        let renderer = ImageRenderer(content: box)
        renderer.proposedSize = ProposedViewSize(width: 300, height: nil)
        renderer.render { size, _ in
            XCTAssertEqual(size, CGSize(width: 300, height: 56))
        }
    }
}
