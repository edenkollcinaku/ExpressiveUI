#if os(macOS)
import SwiftUI
import XCTest
@testable import ExpressiveUI

/// Against the frames a phone lays the same snackbars out with, at the 370 there is between margins of
/// 16 on a screen of 402. The buttons are stand-ins of the sizes Compose's have.
@MainActor
final class ExpressiveSnackbarTests: XCTestCase {
    private let long = "Snackbar with a longer message that needs two lines of text"

    private func lay(
        _ message: String, action: CGFloat? = nil, hasClose: Bool = false, isStacked: Bool = false,
        in width: CGFloat = 370, direction: LayoutDirection = .leftToRight
    ) -> FrameLog {
        layOut(in: CGSize(width: width, height: 400), direction: direction) { log in
            ExpressiveSnackbarLayout(isStacked: isStacked) {
                Text(verbatim: message).expressiveTextStyle(\.bodyMedium)
                    .logFrame("text", to: log)
                    .layoutValue(key: ExpressiveSnackbarPartKey.self, value: .content)
                if let action {
                    Color.clear.frame(width: action, height: 48).logFrame("action", to: log)
                        .layoutValue(key: ExpressiveSnackbarPartKey.self, value: .action)
                }
                if hasClose {
                    Color.clear.frame(width: 48, height: 48).logFrame("close", to: log)
                        .layoutValue(key: ExpressiveSnackbarPartKey.self, value: .dismissAction)
                }
            }
            .logFrame("snackbar", to: log)
        }
    }

    func testOneLine() {
        let log = lay("Snackbar")
        XCTAssertEqual(log["snackbar"].size, CGSize(width: 370, height: 48))
        XCTAssertEqual(log["text"].minX - log["snackbar"].minX, 16)
        XCTAssertEqual(log["text"].midY, log["snackbar"].midY, accuracy: 0.5)
    }

    func testTwoLinesAreSixtyEightWithTheFirstBaselineAtThirty() {
        let log = lay(long, action: 66)
        XCTAssertEqual(log["snackbar"].height, 68, accuracy: 0.5)
        XCTAssertEqual(log["text"].height, 40, accuracy: 0.5)
        XCTAssertEqual(log["text"].minY - log["snackbar"].minY, 15, accuracy: 1)
        XCTAssertEqual(log["action"].midY, log["snackbar"].midY, accuracy: 0.5)
        XCTAssertEqual(log["snackbar"].maxX - log["action"].maxX, 8, accuracy: 0.5)
    }

    /// A close button is a 48pt target around a 24pt icon, and needs no padding outside that.
    func testACloseButtonIsFlushWithTheEnd() {
        let alone = lay("Snackbar", hasClose: true)
        XCTAssertEqual(alone["close"].maxX, alone["snackbar"].maxX, accuracy: 0.5)
        let both = lay("Snackbar", action: 66, hasClose: true)
        XCTAssertEqual(both["close"].maxX, both["snackbar"].maxX, accuracy: 0.5)
        XCTAssertEqual(both["action"].maxX, both["close"].minX, accuracy: 0.5)
    }

    func testTheActionOnALineOfItsOwn() {
        let one = lay("Snackbar", action: 66, isStacked: true)
        XCTAssertEqual(one["snackbar"].height, 92, accuracy: 1)
        XCTAssertEqual(one["snackbar"].maxX - one["action"].maxX, 8, accuracy: 0.5)
        XCTAssertEqual(one["snackbar"].maxY - one["action"].maxY, 2, accuracy: 0.5)

        let two = lay(long, action: 66, hasClose: true, isStacked: true)
        XCTAssertEqual(two["snackbar"].height, 112, accuracy: 1)
        XCTAssertLessThanOrEqual(two["text"].width, 346)
        XCTAssertEqual(two["close"].maxX, two["snackbar"].maxX, accuracy: 0.5)
    }

    func testRightToLeftTurnsItRound() {
        let log = lay("Snackbar", action: 66, hasClose: true, direction: .rightToLeft)
        XCTAssertEqual(log["snackbar"].maxX - log["text"].maxX, 16, accuracy: 0.5)
        XCTAssertEqual(log["close"].minX, log["snackbar"].minX, accuracy: 0.5)
        XCTAssertEqual(log["action"].minX, log["close"].maxX, accuracy: 0.5)
    }

    /// 600 is the limit of what is inside the padding in one row, and of the whole in two.
    func testItStopsGettingWider() {
        XCTAssertEqual(lay("Snackbar", in: 1000)["snackbar"].width, 624)
        XCTAssertEqual(lay("Snackbar", hasClose: true, in: 1000)["snackbar"].width, 616)
        XCTAssertEqual(lay("Snackbar", action: 66, isStacked: true, in: 1000)["snackbar"].width, 600)
    }

    func testBiggerTextMakesItTallerRatherThanCutOff() {
        let log = layOut(in: CGSize(width: 370, height: 400)) { log in
            ExpressiveSnackbarLayout(isStacked: false) {
                Text(verbatim: "Big").font(.custom("Helvetica", fixedSize: 60)).logFrame("text", to: log)
            }
            .logFrame("snackbar", to: log)
        }
        XCTAssertEqual(log["snackbar"].height, log["text"].height + 12, accuracy: 0.5)
    }

    // MARK: The component

    func testActionOnNewLineWithoutAnActionIsOneRow() {
        let log = layOut(in: CGSize(width: 370, height: 300)) { log in
            VStack {
                ExpressiveSnackbar(message: "Saved", actionOnNewLine: true).logFrame("message", to: log)
                ExpressiveSnackbar(actionOnNewLine: true) { Text(verbatim: "Saved") }.logFrame("slots", to: log)
                ExpressiveSnackbar(actionOnNewLine: true) { Text(verbatim: "Saved") } action: {
                    if log.frames.count > 100 { Button("Undo") {} }
                }
                .logFrame("empty", to: log)
            }
        }
        XCTAssertEqual(log["message"].height, 48)
        XCTAssertEqual(log["slots"].height, 48)
        XCTAssertEqual(log["empty"].height, 48, "the slot is there, and there is nothing in it")
    }

    func testALongActionWrapsRatherThanRunningOff() {
        let words = "The kind of label that belongs on a page and not in a snackbar at all"
        for isStacked in [false, true] {
            let log = layOut(in: CGSize(width: 370, height: 400)) { log in
                ExpressiveSnackbar(actionOnNewLine: isStacked) { Text(verbatim: "Saved") } action: {
                    Button {} label: { Text(verbatim: words) }.logFrame("action", to: log)
                }
                .logFrame("snackbar", to: log)
            }
            XCTAssertGreaterThanOrEqual(log["action"].minX, log["snackbar"].minX + 16)
            XCTAssertLessThanOrEqual(log["action"].maxX, log["snackbar"].maxX - 8)
            XCTAssertGreaterThan(log["action"].height, 48)
        }
    }

    /// The button in an action slot is Compose's `TextButton`, which is not the size of Expressive's own.
    func testTheActionIsAsWideAsItsWordsAndTwelveOnEitherSide() {
        let log = layOut(in: CGSize(width: 370, height: 300)) { log in
            VStack {
                Text(verbatim: "Action").expressiveTextStyle(\.labelLarge).logFrame("words", to: log)
                Button("Action") {}.buttonStyle(ExpressiveSlotButtonStyle()).fixedSize().logFrame("button", to: log)
                Button("OK") {}.buttonStyle(ExpressiveSlotButtonStyle()).fixedSize().logFrame("short", to: log)
            }
        }
        XCTAssertEqual(log["button"].width, log["words"].width + 24, accuracy: 0.5)
        XCTAssertEqual(log["button"].height, 48, "a 40pt button in its 48pt target")
        XCTAssertEqual(log["short"].width, 58)
    }

    func testTheActionSitsOnTheMessagesLine() {
        var message: CGFloat = 0
        var action: CGFloat = 0
        _ = layOut(in: CGSize(width: 370, height: 300)) { _ in
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: "Saved").expressiveTextStyle(\.bodyMedium)
                    .alignmentGuide(.firstTextBaseline) { message = $0[.firstTextBaseline]; return message }
                Button("Undo") {}.buttonStyle(ExpressiveSlotButtonStyle())
                    .alignmentGuide(.firstTextBaseline) { action = $0[.firstTextBaseline]; return action }
            }
            .fixedSize()
        }
        // 4 for the target and 10 to a 20pt line in the middle of the 40pt button. The two roles are the
        // same size, so their baselines are too.
        XCTAssertEqual(action, message + 14, accuracy: 0.5)
    }

    func testTheHostKeepsMaterialsMargin() async {
        let state = ExpressiveSnackbarHostState()
        let log = FrameLog()
        let showing = Task { await state.showSnackbar("Saved", duration: .indefinite) }
        await Task.yield()
        let window = offscreenWindow(
            Color.clear.overlay(alignment: .bottom) {
                ExpressiveSnackbarHost(state) { ExpressiveSnackbar($0).logFrame("snackbar", to: log) }.padding(12)
            }, size: CGSize(width: 402, height: 400)
        )
        settle(0.5)
        window.close()
        XCTAssertEqual(log["snackbar"].minX, 12, accuracy: 0.5)
        XCTAssertEqual(log["snackbar"].width, 378, accuracy: 0.5)
        XCTAssertEqual(log["snackbar"].maxY, 388, accuracy: 0.5)
        state.dismissCurrent()
        _ = await showing.value
    }

    /// A white snackbar on a white page is white the whole way in, or its shadow is showing through it.
    func testItFadesAsOnePicture() async throws {
        let state = ExpressiveSnackbarHostState()
        let white = CGRect(x: 100, y: 100, width: 200, height: 48)
        let window = offscreenWindow(
            Color.white.overlay(alignment: .topLeading) {
                ExpressiveSnackbarHost(state) { _ in
                    Rectangle().fill(.white).expressiveElevation(.level3).frame(width: white.width, height: white.height)
                }
                .offset(x: white.minX, y: white.minY)
            }
            .expressiveMotion(.slow), size: CGSize(width: 402, height: 400)
        )
        defer { window.close() }
        let showing = Task { await state.showSnackbar("Saved", duration: .indefinite) }
        for _ in 0..<4 { await Task.yield() }
        // A quarter of the way, on the slow springs.
        settle(0.5)
        let below = try (0..<12).map {
            try colour(at: CGRect(x: white.midX, y: white.maxY - 6 + CGFloat($0), width: 0, height: 0), in: window).redComponent
        }
        XCTAssertLessThan(try XCTUnwrap(below.min()), 0.995, "there is no shadow yet")
        XCTAssertEqual(try colour(at: white, in: window).redComponent, 1, accuracy: 0.002)
        state.dismissCurrent()
        _ = await showing.value
    }

    func testTheCallSitesCompile() {
        let state = ExpressiveSnackbarHostState()
        _ = ExpressiveSnackbar(message: "Saved")
        _ = ExpressiveSnackbar(message: "Saved", actionLabel: "Undo", withDismissAction: true, actionOnNewLine: true, action: {}, onDismiss: {})
        _ = ExpressiveSnackbar { Text(verbatim: "Saved") }
        _ = ExpressiveSnackbar { Text(verbatim: "Saved") } action: { Button("Undo") {} }
        _ = ExpressiveSnackbar { Text(verbatim: "Saved") } action: { Button("Undo") {} } dismissAction: { Button("Close") {} }
        _ = ExpressiveSnackbarHost(state)
        _ = ExpressiveSnackbarHost(state) { ExpressiveSnackbar($0, actionOnNewLine: true) }
        _ = Color.clear.expressiveSnackbarHost(state)
        _ = Color.clear.expressiveSnackbarHost(state, alignment: .bottomLeading).expressiveSnackbarTimeoutScale(2)
    }
}
#endif
