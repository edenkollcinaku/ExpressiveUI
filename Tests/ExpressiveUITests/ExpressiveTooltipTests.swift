#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveTooltipTests: XCTestCase {
    // MARK: VoiceOver

    func testVoiceOverRunsTheActionOnceAndClosesTheTooltip() {
        var log: [String] = []
        let tooltip = ExpressiveRichTooltip(
            title: Text(verbatim: "Permissions"), text: Text(verbatim: "Words"), dismiss: { log.append("close") },
            action: Button("Request") { log.append("request") }
        )
        XCTAssertTrue(pressWithVoiceOver("Request", in: tooltip))
        XCTAssertEqual(log, ["request", "close"])
    }

    // MARK: Position

    private func place(
        _ position: ExpressiveTooltipPosition, anchor: CGRect, tooltip: CGSize = CGSize(width: 100, height: 24),
        direction: LayoutDirection = .leftToRight, safeArea: CGRect = CGRect(x: 0, y: 0, width: 400, height: 800)
    ) -> ExpressivePopupPlacement {
        position.placement(
            in: ExpressivePopupGeometry(
                anchor: anchor, popup: tooltip, window: CGSize(width: 400, height: 800),
                safeArea: safeArea, layoutDirection: direction
            ),
            spacing: 4
        )
    }

    private let middle = CGRect(x: 176, y: 376, width: 48, height: 48)

    func testEachPositionIsFourAwayAndCentred() {
        XCTAssertEqual(place(.above, anchor: middle).origin, CGPoint(x: 150, y: 348))
        XCTAssertEqual(place(.below, anchor: middle).origin, CGPoint(x: 150, y: 428))
        XCTAssertEqual(place(.left, anchor: middle).origin, CGPoint(x: 72, y: 388))
        XCTAssertEqual(place(.right, anchor: middle).origin, CGPoint(x: 228, y: 388))
    }

    func testLeadingAndTrailingFollowTheText() {
        XCTAssertEqual(place(.leading, anchor: middle), place(.left, anchor: middle))
        XCTAssertEqual(place(.trailing, anchor: middle), place(.right, anchor: middle))
        XCTAssertEqual(place(.leading, anchor: middle, direction: .rightToLeft), place(.right, anchor: middle))
        XCTAssertEqual(place(.trailing, anchor: middle, direction: .rightToLeft), place(.left, anchor: middle))
    }

    func testEachPositionTurnsRoundAtItsOwnEdge() {
        XCTAssertEqual(place(.above, anchor: CGRect(x: 176, y: 20, width: 48, height: 48)).origin.y, 72)
        XCTAssertEqual(place(.below, anchor: CGRect(x: 176, y: 740, width: 48, height: 48)).origin.y, 712)
        XCTAssertEqual(place(.left, anchor: CGRect(x: 20, y: 376, width: 48, height: 48)).origin.x, 72)
        XCTAssertEqual(place(.right, anchor: CGRect(x: 332, y: 376, width: 48, height: 48)).origin.x, 228)
    }

    /// The top of a phone is not all there. Compose goes by the window alone.
    func testAboveKeepsOutOfTheStatusBar() {
        let safe = CGRect(x: 0, y: 62, width: 400, height: 704)
        XCTAssertEqual(place(.above, anchor: CGRect(x: 176, y: 66, width: 48, height: 48), safeArea: safe).origin.y, 118)
    }

    func testItStopsAtTheSidesAndTheCaretGoesOnToTheAnchor() {
        let left = place(.above, anchor: CGRect(x: 8, y: 376, width: 48, height: 48))
        XCTAssertEqual(left.origin.x, 0)
        XCTAssertEqual(left.transformOrigin.x * 100, 32, accuracy: 0.01)
        let right = place(.above, anchor: CGRect(x: 344, y: 376, width: 48, height: 48))
        XCTAssertEqual(right.origin.x, 300)
        XCTAssertEqual(right.transformOrigin.x * 100, 68, accuracy: 0.01)
    }

    func testTheCaretStaysOnTheTooltip() {
        let placed = place(.above, anchor: CGRect(x: 0, y: 376, width: 4, height: 48))
        XCTAssertEqual(placed.transformOrigin.x * 100, 8, accuracy: 0.01)
    }

    func testTheCaretIsOnTheEdgeThatFacesTheAnchor() {
        XCTAssertEqual(place(.above, anchor: middle).transformOrigin, UnitPoint(x: 0.5, y: 1))
        XCTAssertEqual(place(.below, anchor: middle).transformOrigin, UnitPoint(x: 0.5, y: 0))
        XCTAssertEqual(place(.left, anchor: middle).transformOrigin, UnitPoint(x: 1, y: 0.5))
        XCTAssertEqual(place(.right, anchor: middle).transformOrigin, UnitPoint(x: 0, y: 0.5))
        let flipped = place(.above, anchor: CGRect(x: 176, y: 20, width: 48, height: 48))
        XCTAssertEqual(flipped.transformOrigin.y, 0, "it had to go under, so it points up")
    }

    func testATooltipAsWideAsTheWindowStartsAtItsEdge() {
        let placed = place(.above, anchor: middle, tooltip: CGSize(width: 500, height: 24))
        XCTAssertEqual(placed.origin.x, 0)
        XCTAssertEqual(placed.transformOrigin.x * 500, 200, accuracy: 0.01)
        XCTAssertEqual(place(.above, anchor: middle, tooltip: .zero).transformOrigin.x, 0.5, "not measured yet")
    }

    // MARK: Shape

    func testTheCaretStandsOutsideTheContainer() {
        let rect = CGRect(x: 0, y: 0, width: 100, height: 24)
        func bounds(_ tip: UnitPoint, caret: ExpressiveTooltipCaret? = .standard) -> CGRect {
            let path = ExpressiveTooltipShape(container: ExpressiveCornerShape(4), caret: caret, tip: tip).path(in: rect)
            let box = path.boundingRect
            return CGRect(x: box.minX.rounded(), y: box.minY.rounded(), width: box.width.rounded(), height: box.height.rounded())
        }
        XCTAssertEqual(bounds(.bottom, caret: nil), rect)
        XCTAssertEqual(bounds(.bottom), CGRect(x: 0, y: 0, width: 100, height: 32))
        XCTAssertEqual(bounds(.top), CGRect(x: 0, y: -8, width: 100, height: 32))
        XCTAssertEqual(bounds(.leading), CGRect(x: -8, y: 0, width: 108, height: 24))
        XCTAssertEqual(bounds(.trailing), CGRect(x: 0, y: 0, width: 108, height: 24))
    }

    // MARK: Size

    private func size<Tooltip: View>(_ tooltip: Tooltip) -> CGSize {
        layOut(in: CGSize(width: 402, height: 400)) { tooltip.fixedSize().logFrame("tooltip", to: $0) }["tooltip"].size
    }

    func testAPlainTooltipIsAsWideAsItsWordsUpToTwoHundred() {
        XCTAssertEqual(size(ExpressivePlainTooltip(text: Text(verbatim: "A"))), CGSize(width: 40, height: 24))
        let long = size(ExpressivePlainTooltip(text: Text(verbatim: "A tooltip that has rather more to say than it should")))
        XCTAssertEqual(long.width, 200)
        XCTAssertEqual(long.height, 40, accuracy: 0.5, "two lines of 16 and 4 on either side")
    }

    func testARichTooltipIsMeasuredFromItsBaselines() {
        let words = Text(verbatim: "Rich tooltips support multiple lines of informational text and an action.")
        let whole = size(
            ExpressiveRichTooltip(title: Text(verbatim: "Permissions"), text: words, action: Color.clear.frame(height: 48))
        )
        XCTAssertEqual(whole.width, 320)
        // 28 to the title's baseline and 24 to the text's, 16 under it, and a 48pt button with 8 below.
        XCTAssertEqual(whole.height, 154, accuracy: 1.5)

        let bare = size(ExpressiveRichTooltip(title: Text?.none, text: Text(verbatim: "Short"), action: EmptyView()))
        XCTAssertEqual(bare.height, 28, accuracy: 0.5, "a text by itself is padded as a plain one is")
    }

    // MARK: State

    func testOneShownFromCodeLeavesByItself() {
        let state = ExpressiveTooltipState()
        state.show()
        XCTAssertTrue(state.isVisible)
        settle(1.3)
        XCTAssertTrue(state.isPresented)
        settle(0.4)
        XCTAssertFalse(state.isPresented)
        XCTAssertTrue(state.isVisible, "it is still on its way out")
        settle(0.3)
        XCTAssertFalse(state.isVisible)
    }

    func testAPersistentOneStays() {
        let state = ExpressiveTooltipState(isPersistent: true)
        state.show()
        settle(1.7)
        XCTAssertTrue(state.isPresented)
        state.dismiss()
        XCTAssertFalse(state.isPresented)
    }

    func testHeldPastItsTimeItLeavesWithTheFinger() {
        let state = ExpressiveTooltipState()
        state.show(.longPress)
        settle(1.7)
        XCTAssertTrue(state.isPresented, "the finger is still down")
        state.release()
        XCTAssertFalse(state.isPresented)
    }

    func testLetGoOfEarlyItStaysForItsTime() {
        let state = ExpressiveTooltipState()
        state.show(.longPress)
        state.release()
        settle(1.3)
        XCTAssertTrue(state.isPresented)
        settle(0.4)
        XCTAssertFalse(state.isPresented)
    }

    func testAPointerAndTheFocusKeepItForAsLongAsTheyAreThere() {
        for trigger in [ExpressiveTooltipState.Trigger.hover, .focus] {
            let state = ExpressiveTooltipState()
            state.show(trigger)
            settle(1.7)
            XCTAssertTrue(state.isPresented)
            state.dismiss()
        }
    }

    func testOnlyOneShowsAtATime() {
        let first = ExpressiveTooltipState(isPersistent: true)
        let second = ExpressiveTooltipState(isPersistent: true)
        first.show()
        second.show()
        XCTAssertFalse(first.isPresented)
        XCTAssertTrue(second.isPresented)
        second.dismiss()
    }

    func testWhatAFingerAskedForIsNotTakenAway() {
        let held = ExpressiveTooltipState()
        let other = ExpressiveTooltipState()
        held.show(.longPress)
        other.show()
        other.show(.hover)
        XCTAssertTrue(held.isPresented)
        XCTAssertFalse(other.isPresented)
        other.show(.longPress)
        XCTAssertFalse(held.isPresented)
        XCTAssertTrue(other.isPresented)
        other.dismiss()
        held.show()
        XCTAssertTrue(held.isPresented, "one that has gone is in nobody's way")
        held.dismiss()
    }

    func testShownAgainWhileLeavingItStays() {
        let state = ExpressiveTooltipState(isPersistent: true)
        state.show()
        state.dismiss()
        state.show()
        settle(0.4)
        XCTAssertTrue(state.isVisible)
        state.dismiss()
    }

    func testARequestToGoIsAskedForAndNotTaken() {
        var requests = 0
        let state = ExpressiveTooltipState(isPersistent: true, onDismissRequest: { requests += 1 })
        state.show()
        state.requestDismissal()
        XCTAssertEqual(requests, 1)
        XCTAssertTrue(state.isPresented)
        state.dismiss()
    }

    // MARK: Views in place of the texts

    /// The frame of the tooltip that `view` has, and of what is in it.
    private func shown(_ state: ExpressiveTooltipState, _ log: FrameLog, _ view: some View) throws -> CGRect {
        let window = offscreenWindow(view, size: CGSize(width: 402, height: 400))
        defer { window.close() }
        state.show()
        // Until it has done growing, near enough.
        settle(0.6)
        XCTAssertEqual(window.childWindows?.count, 1)
        return log["content"]
    }

    /// `PlainTooltip`'s content is a composable, padded as a text is.
    func testAPlainTooltipHoldsAnyView() throws {
        let plain = size(ExpressivePlainTooltip(text: Color.red.frame(width: 90, height: 50)))
        XCTAssertEqual(plain, CGSize(width: 90 + 2 * 8, height: 50 + 2 * 4))

        var said: [String] = []
        ExpressiveAnnouncement.observer = { said.append($0) }
        defer { ExpressiveAnnouncement.observer = nil }
        let state = ExpressiveTooltipState(isPersistent: true), log = FrameLog()
        let content = try shown(state, log, Color.gray.frame(width: 48, height: 48)
            .expressiveTooltip(announcement: Text(verbatim: "Save, Command S"), state: state) {
                Color.red.frame(width: 90, height: 20)
                Color.red.frame(width: 30, height: 20).logFrame("content", to: log)
            })
        XCTAssertEqual(content.height, 20, accuracy: 0.5)
        // The control is from 176 to 224 of 400, and the tooltip 4 over it with 4 of padding of its own.
        XCTAssertEqual(content.maxY, 176 - 4 - 4, accuracy: 0.5, "the second is under the first")
        XCTAssertEqual(content.minX, 201 - 45, accuracy: 0.5)
        XCTAssertEqual(said, ["Save, Command S"])
    }

    /// `paddingFromBaseline` gives all of its space to what has no baseline.
    func testARichTooltipHoldsAnyViews() throws {
        let picture = Color.red.frame(width: 100, height: 50)
        XCTAssertEqual(
            size(ExpressiveRichTooltip(title: picture, text: picture, action: EmptyView())),
            CGSize(width: 100 + 2 * 16, height: 28 + 50 + 24 + 50 + 16)
        )

        var said: [String] = []
        ExpressiveAnnouncement.observer = { said.append($0) }
        defer { ExpressiveAnnouncement.observer = nil }
        func content(isTitled: Bool) throws -> CGRect {
            let state = ExpressiveTooltipState(isPersistent: true), log = FrameLog()
            return try shown(state, log, Color.gray.frame(width: 48, height: 48).expressiveRichTooltip(state: state) {
                picture.logFrame("content", to: log)
            } title: {
                if isTitled { Text(verbatim: "Title") }
            })
        }
        XCTAssertEqual(try content(isTitled: true).maxY, 176 - 4 - 16, accuracy: 0.5)
        XCTAssertEqual(try content(isTitled: false).maxY, 176 - 4 - 4, accuracy: 0.5, "a title that is not there is none")
        XCTAssertEqual(said, ["Tooltip", "Tooltip"])
    }

    // MARK: On screen

    func testItComesUpOverItsAnchorAndSaysSo() throws {
        let state = ExpressiveTooltipState(isPersistent: true)
        var said: [String] = []
        ExpressiveAnnouncement.observer = { said.append($0) }
        defer { ExpressiveAnnouncement.observer = nil }
        let window = offscreenWindow(
            Color.gray.frame(width: 48, height: 48).expressiveRichTooltip("Permissions", text: "Off for this app.", state: state),
            size: CGSize(width: 402, height: 400)
        )
        defer { window.close() }
        state.show()
        settle(0.2)
        XCTAssertEqual(window.childWindows?.count, 1)
        XCTAssertEqual(said, ["Permissions, Off for this app."])
        state.dismiss()
        settle(0.5)
        XCTAssertTrue(window.childWindows?.isEmpty ?? true)
    }

    /// The shadow of a rich tooltip, which is black all the way across, does not show through it.
    func testItFadesAsOnePicture() throws {
        let state = ExpressiveTooltipState(isPersistent: true)
        let window = offscreenWindow(
            Color.gray.frame(width: 48, height: 48)
                .expressiveRichTooltip(text: "Off for this app.", state: state, colors: .init(container: .white, content: .white))
                .expressiveMotion(.slow),
            size: CGSize(width: 402, height: 400)
        )
        defer { window.close() }
        state.show()
        settle(0.6)
        let popup = try XCTUnwrap(window.childWindows?.first)
        let tooltip = try colour(at: CGRect(x: 201, y: 156, width: 0, height: 0), in: popup)
        XCTAssertGreaterThan(tooltip.alphaComponent, 0.05, "there is no tooltip yet")
        XCTAssertLessThan(tooltip.alphaComponent, 0.95, "the tooltip is all there already")
        XCTAssertEqual(tooltip.redComponent, 1, accuracy: 0.02)
        state.dismiss()
    }

    func testTheCallSitesCompile() {
        let state = ExpressiveTooltipState()
        _ = Color.clear.expressiveTooltip("Add to favourites")
        _ = Color.clear.expressiveTooltip(Text(verbatim: "Name"), position: .below, caret: .standard, state: state)
        _ = Color.clear.expressiveRichTooltip(text: "Text")
        _ = Color.clear.expressiveRichTooltip("Title", text: "Text")
        _ = Color.clear.expressiveRichTooltip("Title", text: "Text") { Button("Action") {} }
        _ = Color.clear.expressiveRichTooltip(title: nil, text: Text(verbatim: "Text")) { Button("Action") {} }
        _ = Color.clear.expressiveTooltip { Image(systemName: "heart") }
        _ = Color.clear.expressiveRichTooltip { Text("Text") }
        _ = Color.clear.expressiveRichTooltip { Text("Text") } action: { Button("Action") {} }
        _ = Color.clear.expressiveRichTooltip(caret: .standard) { Text("Text") } title: { Text("Title") } action: {
            Button("Action") {}
        }
    }
}
#endif
