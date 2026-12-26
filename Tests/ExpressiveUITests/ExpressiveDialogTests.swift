#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveDialogTests: XCTestCase {
    private let phone = CGSize(width: 402, height: 874)

    // MARK: Width

    func testAPhoneGivesADialogThePlatformsWidth() {
        let width = ExpressiveDialogWidth()
        XCTAssertEqual(width.limit(in: phone), 320)
        XCTAssertEqual(width.limit(in: CGSize(width: 874, height: 402)), 320, "the smaller side decides")
        XCTAssertEqual(width.limit(in: CGSize(width: 500, height: 900)), 440)
        XCTAssertEqual(width.limit(in: CGSize(width: 820, height: 1180)), 560, "580, and Material stops at 560")
        XCTAssertEqual(width.limit(in: CGSize(width: 300, height: 500)), 300, "never wider than the window")
    }

    func testWithoutThePlatformsWidthOnlyMaterialsLimitIsLeft() {
        let width = ExpressiveDialogWidth(followsPlatform: false)
        XCTAssertEqual(width.limit(in: phone), 402)
        XCTAssertEqual(width.limit(in: CGSize(width: 1000, height: 800)), 560)
    }

    // MARK: Alert

    private func alert(
        _ log: FrameLog, message: String?, hasIcon: Bool = false, actions: [String] = ["Confirm", "Dismiss"]
    ) -> some View {
        ExpressiveDialogPlacement(width: ExpressiveDialogWidth()) {
            alertContent(log, message: message, hasIcon: hasIcon, actions: actions).logFrame("dialog", to: log)
        }
    }

    @ViewBuilder private func alertContent(
        _ log: FrameLog, message: String?, hasIcon: Bool, actions: [String]
    ) -> some View {
        let buttons = ForEach(actions, id: \.self) { Color.clear.frame(width: 76, height: 48).logFrame($0, to: log) }
        ExpressiveDialogContainer {
            ExpressiveAlertLayout(centresTitle: hasIcon) {
                if hasIcon { Color.clear.frame(width: 24, height: 24).logFrame("icon", to: log).alertPart(.icon) }
                Color.clear.frame(width: 48, height: 32).logFrame("title", to: log).alertPart(.title)
                if let message {
                    ScrollView {
                        Text(verbatim: message).expressiveTextStyle(\.bodyMedium)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .logFrame("message", to: log)
                    .alertPart(.message)
                }
                ExpressiveDialogButtonFlow { buttons }.alertPart(.buttons)
            }
        }
    }

    func testTheShortestAlertIsMaterialsLeastWidth() {
        let log = layOut(in: phone) { alert($0, message: "Yes?") }
        XCTAssertEqual(log["dialog"].width, 280)
        XCTAssertEqual(log["dialog"].midX, 201, accuracy: 0.5)
        XCTAssertEqual(log["dialog"].midY, 437, accuracy: 0.5)
    }

    /// The numbers are the ones a phone lays the same dialog out with: 228 tall, the title 24 in, the
    /// text 16 under it, the buttons 24 under that and 24 from the corner.
    func testAnAlertIsSpacedAsOnAndroid() {
        let words = "This area typically contains the supportive text which presents the details regarding the Dialog's purpose."
        let log = layOut(in: phone) { alert($0, message: words) }
        let dialog = log["dialog"]
        XCTAssertEqual(dialog.width, 320, "text that wraps gets all of the width there is")
        XCTAssertEqual(log["title"].minX - dialog.minX, 24, accuracy: 0.5)
        XCTAssertEqual(log["title"].minY - dialog.minY, 24, accuracy: 0.5)
        XCTAssertEqual(log["message"].minY - log["title"].maxY, 16, accuracy: 0.5)
        XCTAssertEqual(log["message"].width, 272, accuracy: 0.5)
        XCTAssertEqual(log["Confirm"].minY - log["message"].maxY, 24, accuracy: 0.5)
        XCTAssertEqual(dialog.maxX - log["Confirm"].maxX, 24, accuracy: 0.5)
        XCTAssertEqual(log["Confirm"].minX - log["Dismiss"].maxX, 8, accuracy: 0.5)
        XCTAssertEqual(dialog.height, 24 + 32 + 16 + log["message"].height + 24 + 48 + 24, accuracy: 0.5)
        XCTAssertEqual(log["message"].height.truncatingRemainder(dividingBy: 20), 0, accuracy: 0.5)
    }

    func testAnIconCentresTheTitleUnderIt() {
        let log = layOut(in: phone) { alert($0, message: "Yes?", hasIcon: true) }
        XCTAssertEqual(log["icon"].midX, log["dialog"].midX, accuracy: 0.5)
        XCTAssertEqual(log["icon"].minY - log["dialog"].minY, 24, accuracy: 0.5)
        XCTAssertEqual(log["title"].midX, log["dialog"].midX, accuracy: 0.5)
        XCTAssertEqual(log["title"].minY - log["icon"].maxY, 16, accuracy: 0.5)
    }

    func testRightToLeftTurnsTheAlertRound() {
        let log = layOut(in: phone, direction: .rightToLeft) { alert($0, message: "Yes?") }
        XCTAssertEqual(log["dialog"].maxX - log["title"].maxX, 24, accuracy: 0.5)
        XCTAssertEqual(log["Confirm"].minX - log["dialog"].minX, 24, accuracy: 0.5)
        XCTAssertEqual(log["Dismiss"].minX - log["Confirm"].maxX, 8, accuracy: 0.5)
    }

    /// The title and the buttons stay, and the message scrolls in what is left between them.
    func testOnlyTheMessageGivesWay() {
        let words = (0..<200).map { "Clause \($0)." }.joined(separator: " ")
        let log = layOut(in: CGSize(width: 402, height: 400)) { alert($0, message: words) }
        XCTAssertEqual(log["dialog"].height, 400, accuracy: 0.5)
        XCTAssertEqual(log["title"].height, 32)
        XCTAssertEqual(log["Confirm"].height, 48)
        XCTAssertEqual(log["dialog"].maxY - log["Confirm"].maxY, 24, accuracy: 0.5)
        XCTAssertEqual(log["message"].height, 400 - 24 - 32 - 16 - 24 - 48 - 24, accuracy: 0.5)
    }

    func testAnAlertWithNoMessageHasNoGapForOne() {
        let log = layOut(in: phone) { alert($0, message: nil) }
        XCTAssertEqual(log["dialog"].height, 24 + 32 + 16 + 48 + 24, accuracy: 0.5)
    }

    /// `if let detail { Text(detail) }` in the slot, with no detail to show.
    func testAMessageThatTurnsOutToBeEmptyLeavesNoGap() {
        func height(_ detail: String?) -> CGFloat {
            layOut(in: phone) { log in
                ExpressiveDialogPlacement(width: ExpressiveDialogWidth()) {
                    ExpressiveAlertContent(
                        title: Text(verbatim: "Title"), message: Group { if let detail { Text(verbatim: detail) } },
                        actions: Button("OK") {}
                    )
                    .logFrame("dialog", to: log)
                }
            }["dialog"].height
        }
        XCTAssertEqual(height("Detail"), 24 + 32 + 16 + 20 + 24 + 48 + 24, accuracy: 0.5)
        XCTAssertEqual(height(nil), 24 + 32 + 16 + 48 + 24, accuracy: 0.5)
    }

    /// The largest text on a phone on its side: the title and the buttons are more than the screen by
    /// themselves, and the last button has to be within reach all the same.
    func testWithTheLargestTextAllOfTheAlertScrolls() throws {
        let log = FrameLog()
        let window = offscreenWindow(
            ExpressiveDialogPlacement(width: ExpressiveDialogWidth()) {
                ExpressiveAlertContent(
                    title: Text(verbatim: "Title"), message: Text(verbatim: "Message"),
                    actions: ForEach(0..<3) { index in
                        Button {} label: { Text(verbatim: "The rather long name of button \(index)") }
                            .logFrame("\(index)", to: log)
                    }
                )
                .logFrame("dialog", to: log)
            }
            .environment(\.dynamicTypeSize, .accessibility3),
            size: CGSize(width: 740, height: 160)
        )
        defer { window.close() }
        XCTAssertEqual(log["dialog"].height, 160, accuracy: 0.5)
        XCTAssertGreaterThan(log["2"].minY, 160)

        func scrollView(in view: NSView) -> NSScrollView? {
            view as? NSScrollView ?? view.subviews.lazy.compactMap(scrollView).first
        }
        let scroll = try XCTUnwrap(window.contentView.flatMap(scrollView))
        let content = try XCTUnwrap(scroll.documentView)
        scroll.contentView.scroll(to: CGPoint(x: 0, y: content.frame.height - scroll.contentView.bounds.height))
        scroll.reflectScrolledClipView(scroll.contentView)
        settle(0.1)
        XCTAssertEqual(log["2"].maxY, 160 - 24, accuracy: 0.5)
    }

    // MARK: Buttons

    private func buttons(widths: [CGFloat], in width: CGFloat, direction: LayoutDirection = .leftToRight) -> FrameLog {
        layOut(in: CGSize(width: width, height: 300), direction: direction) { log in
            ExpressiveDialogButtonFlow(rowSpacing: 4) {
                ForEach(widths.indices, id: \.self) { index in
                    Color.clear.frame(width: widths[index], height: 48).logFrame("\(index)", to: log)
                }
            }
            .logFrame("row", to: log)
        }
    }

    func testTheFirstButtonIsLastInARowAndOnTopOfAStack() {
        let row = buttons(widths: [100, 80], in: 272)
        XCTAssertEqual(row["0"].maxX, row["row"].maxX, accuracy: 0.5)
        XCTAssertEqual(row["1"].maxX, row["0"].minX - 8, accuracy: 0.5)
        XCTAssertEqual(row["0"].minY, row["1"].minY, accuracy: 0.5)

        let stack = buttons(widths: [180, 120], in: 272)
        XCTAssertEqual(stack["1"].minY, stack["0"].maxY + 4, accuracy: 0.5)
        XCTAssertEqual(stack["0"].maxX, stack["1"].maxX, accuracy: 0.5, "both at the trailing edge")
    }

    func testTwoButtonsThatJustFitStayInOneRow() {
        let row = buttons(widths: [132, 132], in: 272)
        XCTAssertEqual(row["0"].minY, row["1"].minY, accuracy: 0.5)
    }

    func testTheGapBetweenRowsIsWhatTheTargetsDoNotAlreadyMake() {
        typealias Buttons = ExpressiveDialogButtons<EmptyView>
        XCTAssertEqual(Buttons.rowSpacing(minimumSize: 48), 0)
        XCTAssertEqual(Buttons.rowSpacing(minimumSize: 44), 4)
        XCTAssertEqual(Buttons.rowSpacing(minimumSize: 0), 8)
        XCTAssertEqual(Buttons.rowSpacing(minimumSize: 60), 0)
    }

    // MARK: The window

    private final class Model: ObservableObject {
        @Published var isPresented = false
        var requests = 0
        var log: [String] = []
    }

    private struct Page<Shown: View>: View {
        @ObservedObject var model: Model
        let show: (Model, AnyView) -> Shown
        var body: some View { show(model, AnyView(Color.gray.frame(width: 100, height: 40))) }
    }

    private func panel(over window: NSWindow) throws -> NSWindow { try XCTUnwrap(window.childWindows?.first) }

    func testEscapeSendsItAwayUnlessToldNotTo() throws {
        let model = Model()
        let window = offscreenWindow(
            Page(model: model) { model, page in
                page.expressiveAlert("Title", isPresented: Binding(get: { model.isPresented }, set: { model.isPresented = $0 })) {
                    Button("OK") {}
                }
            }, size: phone
        )
        defer { window.close() }
        model.isPresented = true
        settle(0.2)
        try panel(over: window).cancelOperation(nil)
        XCTAssertFalse(model.isPresented)
        settle(0.4)
        XCTAssertTrue(window.childWindows?.isEmpty ?? true)
    }

    func testAnAlertThatHasToBeAnsweredIgnoresEscape() throws {
        let model = Model()
        let window = offscreenWindow(
            Page(model: model) { model, page in
                page.expressiveAlert(
                    "Title", isPresented: Binding(get: { model.isPresented }, set: { model.isPresented = $0 }), dismissal: .outsideTap
                ) { Button("OK") {} }
            }, size: phone
        )
        defer { window.close() }
        model.isPresented = true
        settle(0.2)
        try panel(over: window).cancelOperation(nil)
        XCTAssertTrue(model.isPresented)
    }

    func testARequestToGoIsAskedForAndNotTaken() throws {
        let model = Model()
        let window = offscreenWindow(
            Page(model: model) { model, page in
                page.expressiveFullScreenDialog(
                    "New event", isPresented: Binding(get: { model.isPresented }, set: { model.isPresented = $0 }),
                    onDismissRequest: { model.requests += 1 }
                ) { Color.clear }
            }, size: phone
        )
        defer { window.close() }
        model.isPresented = true
        settle(0.2)
        try panel(over: window).cancelOperation(nil)
        XCTAssertEqual(model.requests, 1)
        XCTAssertTrue(model.isPresented)
    }

    private final class Shortcuts: ObservableObject {
        @Published var isPresented = false
        @Published var isEnabled = true
        var log: [String] = []
    }

    private struct ShortcutPage: View {
        @ObservedObject var model: Shortcuts

        var body: some View {
            Color.clear.expressiveAlert("Title", isPresented: $model.isPresented, onDismissRequest: { model.log.append("dismiss") }) {
                Button("Confirm") { model.log.append("confirm") }.keyboardShortcut(.defaultAction).disabled(!model.isEnabled)
                Button("Cancel") { model.log.append("cancel") }.keyboardShortcut(.cancelAction)
            }
        }
    }

    /// A shortcut presses the button in the slot, as VoiceOver does, and not the one its style draws. More
    /// than once, since only the first alert of a page used to hear the keyboard.
    func testAShortcutRunsTheButtonAndClosesTheAlert() throws {
        let model = Shortcuts()
        let page = offscreenWindow(ShortcutPage(model: model), size: phone)
        defer { page.close() }
        for (key, answer) in [("\r", "confirm"), ("\u{1b}", "cancel"), ("\r", "confirm")] {
            model.log = []
            model.isPresented = true
            settle(0.3)
            XCTAssertTrue(pressKey(key, in: try XCTUnwrap(page.childWindows?.first)))
            settle(0.4)
            XCTAssertEqual(model.log, [answer])
            XCTAssertFalse(model.isPresented)
        }
    }

    func testAShortcutComesAndGoesWithItsButton() throws {
        let model = Shortcuts()
        model.isEnabled = false
        let page = offscreenWindow(ShortcutPage(model: model), size: phone)
        defer { page.close() }
        model.isPresented = true
        settle(0.3)
        let alert = try XCTUnwrap(page.childWindows?.first)
        _ = pressKey("\r", in: alert)
        settle(0.1)
        XCTAssertEqual(model.log, [])
        model.isEnabled = true
        settle(0.1)
        _ = pressKey("\r", in: alert)
        settle(0.1)
        XCTAssertEqual(model.log, ["confirm"])
    }

    func testAnAlertOnItsWayOutIsNotAnsweredAgain() {
        var log: [String] = []
        let alert = ExpressiveAlertContent(
            title: Text(verbatim: "Title"), message: EmptyView(),
            actions: Button("Confirm") { log.append("confirm") }, close: { log.append("close") }
        )
        _ = pressWithVoiceOver("Confirm", in: alert.environment(\.expressivePresentationIsVisible, false))
        XCTAssertEqual(log, [])
    }

    // MARK: Full screen

    func testTheFullScreenIsForCompactWindows() {
        typealias Layer = ExpressiveFullScreenDialogLayer<EmptyView>
        XCTAssertTrue(Layer.fillsWindow(phone))
        XCTAssertTrue(Layer.fillsWindow(CGSize(width: 874, height: 402)), "a phone on its side is short of height")
        XCTAssertTrue(Layer.fillsWindow(CGSize(width: 599, height: 900)))
        XCTAssertFalse(Layer.fillsWindow(CGSize(width: 600, height: 900)))
    }

    // MARK: VoiceOver

    /// SwiftUI gives VoiceOver the button in the slot, not the one its style draws, so closing has to be
    /// put on from outside or a double tap would leave the alert up.
    func testVoiceOverRunsAButtonOnceAndClosesTheAlert() {
        var log: [String] = []
        let alert = ExpressiveAlertContent(
            title: Text(verbatim: "Title"), message: EmptyView(),
            actions: Group {
                Button("Confirm") { log.append("confirm") }
                Button("Dismiss") { log.append("dismiss") }
                Button("Never") { log.append("never") }.disabled(true)
                Button("Own") { log.append("own") }.buttonStyle(.plain)
            },
            close: { log.append("close") }
        )
        XCTAssertTrue(pressWithVoiceOver("Confirm", in: alert))
        XCTAssertEqual(log, ["confirm", "close"])
        log = []
        XCTAssertTrue(pressWithVoiceOver("Dismiss", in: alert))
        XCTAssertEqual(log, ["dismiss", "close"])
        log = []
        XCTAssertFalse(pressWithVoiceOver("Never", in: alert))
        XCTAssertTrue(pressWithVoiceOver("Own", in: alert))
        XCTAssertEqual(log, ["own"], "a button with a style of its own does its own closing")
    }

    /// Every way of calling these that the documentation shows, so that a change to the parameters
    /// cannot quietly take one away.
    func testTheCallSitesCompile() {
        let shown = Binding.constant(false)
        _ = Color.clear.expressiveAlert("Title", isPresented: shown) { Button("OK") {} }
        _ = Color.clear.expressiveAlert("Title", isPresented: shown) { Button("OK") {} } message: { Text("Message") }
        _ = Color.clear.expressiveAlert("Title", isPresented: shown, icon: Image(systemName: "heart")) { Button("OK") {} } message: { Text("Message") }
        _ = Color.clear.expressiveAlert(Text(verbatim: "Title"), isPresented: shown) { Button("OK") {} }
        _ = Color.clear.expressiveAlert(nil, isPresented: shown) { Button("OK") {} } message: { Text("Message") }
        _ = Color.clear.expressiveDialog(isPresented: shown) { Text("Content") }
        _ = Color.clear.expressiveFullScreenDialog(isPresented: shown) { Text("Content") }
        _ = Color.clear.expressiveFullScreenDialog("Title", isPresented: shown) { Text("Content") } action: { Button("Save") {} }
        _ = Color.clear.expressiveFullScreenDialog("Title", isPresented: shown) { Text("Content") } action: { Button("Save") {} } bottomBar: { Button("Add") {} }
    }
}

private extension View {
    func alertPart(_ part: ExpressiveAlertPart) -> some View {
        layoutValue(key: ExpressiveAlertPartKey.self, value: part)
    }
}
#endif
