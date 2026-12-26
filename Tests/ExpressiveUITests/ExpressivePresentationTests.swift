#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import ExpressiveUI

/// Real windows, off the screen: what these check is whether a layer comes, sits where it should,
/// and goes.
@MainActor
final class ExpressivePresentationTests: XCTestCase {
    private final class Model: ObservableObject {
        @Published var isPresented = false
        @Published var isInnerPresented = false
        @Published var showsAnchor = true
        @Published var leading: CGFloat = 30
        var popupFrame = CGRect.zero
        var geometry: ExpressivePopupGeometry?
        var visibility: [Bool] = []
        var direction: LayoutDirection?
        var scheme: ColorScheme?
    }

    private struct Harness: View {
        @ObservedObject var model: Model

        var body: some View {
            VStack {
                if model.showsAnchor {
                    Color.gray
                        .frame(width: 100, height: 40)
                        .expressivePopup(
                            isPresented: $model.isPresented, exitDuration: 0.1,
                            placement: { [model] geometry in
                                model.geometry = geometry
                                return .init(
                                    origin: CGPoint(x: geometry.anchor.minX, y: geometry.anchor.maxY),
                                    transformOrigin: .top
                                )
                            },
                            popup: { Popup(model: model) }
                        )
                        .padding(.top, 50)
                        .padding(.leading, model.leading)
                }
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    private struct Popup: View {
        @Environment(\.expressivePresentationIsVisible) private var isVisible
        @Environment(\.layoutDirection) private var direction
        @Environment(\.colorScheme) private var scheme
        @ObservedObject var model: Model

        var body: some View {
            Color.red
                .frame(width: 120, height: 80)
                .background(
                    GeometryReader { proxy -> Color in
                        model.popupFrame = proxy.frame(in: .global)
                        model.direction = direction
                        model.scheme = scheme
                        if model.visibility.last != isVisible { model.visibility.append(isVisible) }
                        return Color.clear
                    }
                )
                .expressivePresentation(isPresented: $model.isInnerPresented, exitDuration: 0.05) {
                    Color.blue
                }
        }
    }

    private func window(_ model: Model, direction: LayoutDirection = .leftToRight, scheme: ColorScheme = .light) -> NSWindow {
        let window = NSWindow(
            contentRect: CGRect(x: -3000, y: -3000, width: 400, height: 300),
            styleMask: [.titled, .resizable], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(
            rootView: Harness(model: model).environment(\.layoutDirection, direction).environment(\.colorScheme, scheme)
        )
        window.orderFrontRegardless()
        wait(0.1)
        return window
    }

    private func wait(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    func testAPopupComesAndGoes() throws {
        let model = Model()
        let window = window(model)
        defer { window.close() }
        XCTAssertTrue(window.childWindows?.isEmpty ?? true)

        model.isPresented = true
        wait(0.2)
        let panel = try XCTUnwrap(window.childWindows?.first)
        let content = try XCTUnwrap(window.contentView)
        XCTAssertEqual(panel.frame, window.convertToScreen(content.convert(content.bounds, to: nil)))
        XCTAssertEqual(model.visibility, [false, true], "the content needs a first frame to arrive from")

        let geometry = try XCTUnwrap(model.geometry)
        XCTAssertEqual(geometry.anchor.size, CGSize(width: 100, height: 40))
        XCTAssertEqual(geometry.popup, CGSize(width: 120, height: 80))
        XCTAssertEqual(model.popupFrame.minX, geometry.anchor.minX, accuracy: 0.5)
        XCTAssertEqual(model.popupFrame.minY, geometry.anchor.maxY, accuracy: 0.5)

        model.isPresented = false
        wait(0.05)
        XCTAssertEqual(window.childWindows?.count, 1, "it is given time to leave")
        XCTAssertEqual(model.visibility.last, false)
        wait(0.15)
        XCTAssertTrue(window.childWindows?.isEmpty ?? true)
    }

    func testTheEnvironmentComesAlong() {
        let model = Model()
        let window = window(model, direction: .rightToLeft, scheme: .dark)
        defer { window.close() }
        model.isPresented = true
        wait(0.2)
        XCTAssertEqual(model.direction, .rightToLeft)
        XCTAssertEqual(model.scheme, .dark)
        // Placement is in window coordinates, so the popup is still under the anchor's left edge.
        XCTAssertEqual(model.popupFrame.minX, model.geometry?.anchor.minX ?? -1, accuracy: 0.5)
    }

    func testAskedForAgainWhileLeavingItStays() {
        let model = Model()
        let window = window(model)
        defer { window.close() }
        model.isPresented = true
        wait(0.2)
        model.isPresented = false
        wait(0.05)
        model.isPresented = true
        wait(0.3)
        XCTAssertEqual(window.childWindows?.count, 1)
        XCTAssertEqual(model.visibility.last, true)
    }

    func testOneLayerCanOpenAnother() {
        let model = Model()
        let window = window(model)
        defer { window.close() }
        model.isPresented = true
        wait(0.2)
        model.isInnerPresented = true
        wait(0.2)
        XCTAssertEqual(window.childWindows?.first?.childWindows?.count, 1)
        model.isPresented = false
        model.isInnerPresented = false
        wait(0.3)
        XCTAssertTrue(window.childWindows?.isEmpty ?? true)
    }

    func testTheLayerGoesWithTheViewThatPresentedIt() {
        let model = Model()
        let window = window(model)
        defer { window.close() }
        model.isPresented = true
        wait(0.2)
        model.showsAnchor = false
        wait(0.2)
        XCTAssertTrue(window.childWindows?.isEmpty ?? true)
    }

    func testTheLayerFollowsAResize() throws {
        let model = Model()
        let window = window(model)
        defer { window.close() }
        model.isPresented = true
        wait(0.2)
        window.setContentSize(CGSize(width: 520, height: 360))
        wait(0.2)
        XCTAssertEqual(try XCTUnwrap(window.childWindows?.first).frame.size, CGSize(width: 520, height: 360))
        XCTAssertEqual(try XCTUnwrap(model.geometry).window, CGSize(width: 520, height: 360))
    }

    /// Its size is the same afterwards, so nothing tells the platform view that it moved.
    func testThePopupFollowsItsAnchor() {
        let model = Model()
        let window = window(model)
        defer { window.close() }
        model.isPresented = true
        wait(0.2)
        XCTAssertEqual(model.popupFrame.minX, 30, accuracy: 0.5)
        model.leading = 90
        wait(0.2)
        XCTAssertEqual(model.popupFrame.minX, 90, accuracy: 0.5)
    }

    /// A phone that is turned moves everything on the page a frame at a time.
    func testThePopupFollowsAnAnchorThatIsAnimated() {
        let model = Model()
        let window = window(model)
        defer { window.close() }
        model.isPresented = true
        wait(0.2)
        withAnimation(.linear(duration: 0.4)) { model.leading = 90 }
        wait(1)
        XCTAssertEqual(model.geometry?.anchor.minX ?? 0, 90, accuracy: 0.5)
        XCTAssertEqual(model.popupFrame.minX, 90, accuracy: 0.5)
    }

    /// The direction comes back into the layer each time it is updated, after the popup was placed.
    func testRightToLeftItIsStillOnItsAnchorAfterAnUpdate() throws {
        let model = Model()
        let window = window(model, direction: .rightToLeft)
        defer { window.close() }
        model.isPresented = true
        wait(0.2)
        let before = try XCTUnwrap(model.geometry).anchor.minX
        model.leading = 90
        wait(0.2)
        let after = try XCTUnwrap(model.geometry).anchor.minX
        XCTAssertNotEqual(before, after)
        XCTAssertEqual(model.popupFrame.minX, after, accuracy: 0.5)
    }

    /// The view has no window yet when it asks, so the layer is made later, out of a queue.
    func testALayerThatAViewArrivesWithStillHasAFirstFrame() {
        let model = Model()
        model.showsAnchor = false
        let window = window(model)
        defer { window.close() }
        model.isPresented = true
        model.showsAnchor = true
        wait(0.3)
        XCTAssertEqual(model.visibility, [false, true])
    }

    /// A hosting view that is made in the middle of a view update inherits the place it was made in.
    /// The layer of a `List` row on iOS had buttons that did nothing, because they took themselves for
    /// the row's.
    func testTheLayerIsNotMadeInTheMiddleOfAnUpdate() throws {
        let window = window(Model())
        defer { window.close() }
        let anchor = ExpressiveAnchorView()
        try XCTUnwrap(window.contentView).addSubview(anchor)
        let controller = ExpressivePresentationController()
        func update(isPresented: Bool) {
            controller.update(
                isPresented: isPresented, style: .modal, exitDuration: 0, environment: EnvironmentValues(),
                transaction: Transaction(), onDismissRequest: {}, onOutsidePress: nil, layer: Color.red, anchor: anchor
            )
        }

        update(isPresented: true)
        XCTAssertTrue(window.childWindows?.isEmpty ?? true)
        wait(0.05)
        XCTAssertEqual(window.childWindows?.count, 1)
        controller.tearDown()

        update(isPresented: true)
        update(isPresented: false)
        wait(0.05)
        XCTAssertTrue(window.childWindows?.isEmpty ?? true, "it was not wanted any more by then")
    }

    /// What closes a layer is often what moves the view it goes back to.
    func testTheAnchorIsFollowedWhileTheLayerLeaves() throws {
        final class Report { var anchor = CGRect.zero }
        struct Layer: View {
            @Environment(\.expressivePresentationAnchor) private var anchor
            let report: Report

            var body: some View {
                report.anchor = anchor
                return Color.red
            }
        }
        let window = window(Model())
        defer { window.close() }
        let anchor = ExpressiveAnchorView(frame: CGRect(x: 10, y: 20, width: 30, height: 40))
        try XCTUnwrap(window.contentView).addSubview(anchor)
        let controller = ExpressivePresentationController()
        let report = Report()
        func update(isPresented: Bool, style: ExpressivePresentationStyle = .modal) {
            controller.update(
                isPresented: isPresented, style: style, exitDuration: 0.3, environment: EnvironmentValues(),
                transaction: Transaction(), onDismissRequest: {}, onOutsidePress: nil, layer: Layer(report: report), anchor: anchor
            )
            controller.follow(anchor)
        }

        update(isPresented: true)
        wait(0.1)
        XCTAssertEqual(report.anchor, anchor.frameInWindow)
        let panel = try XCTUnwrap(window.childWindows?.first)
        XCTAssertFalse(panel.ignoresMouseEvents)

        update(isPresented: false, style: .passthrough(isInteractive: false))
        anchor.frame.origin.x = 200
        wait(0.1)
        XCTAssertEqual(report.anchor.minX, 200, "it is on its way out, and still has to know")
        XCTAssertTrue(panel.ignoresMouseEvents)
        XCTAssertFalse(panel.canBecomeKey)

        update(isPresented: true)
        XCTAssertFalse(panel.ignoresMouseEvents, "asked for again, it takes the page over once more")
        XCTAssertTrue(panel.canBecomeKey)
        controller.tearDown()
    }

    /// And the page does not, which is not the key window while the layer is up.
    func testALayerHearsItsOwnShortcuts() throws {
        final class State: ObservableObject { @Published var isPresented = false }
        struct Page: View {
            @ObservedObject var state: State
            let action: () -> Void
            var body: some View {
                Color.clear.expressivePresentation(isPresented: $state.isPresented, exitDuration: 0) {
                    Button("Save", action: action).keyboardShortcut("s")
                }
            }
        }
        let state = State()
        var saves = 0
        let window = NSWindow(
            contentRect: CGRect(x: -4000, y: -4000, width: 400, height: 400), styleMask: [.borderless], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: Page(state: state) { saves += 1 })
        window.orderFrontRegardless()
        defer { window.close() }
        wait(0.1)
        state.isPresented = true
        wait(0.2)
        let save = try XCTUnwrap(
            NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0, windowNumber: window.windowNumber,
                context: nil, characters: "s", charactersIgnoringModifiers: "s", isARepeat: false, keyCode: 1
            )
        )
        XCTAssertFalse(window.performKeyEquivalent(with: save))
        XCTAssertTrue(try XCTUnwrap(window.childWindows?.first).performKeyEquivalent(with: save))
        wait(0.1)
        XCTAssertEqual(saves, 1)
    }

    func testEscapeAsksForDismissal() throws {
        let model = Model()
        let window = window(model)
        defer { window.close() }
        model.isPresented = true
        wait(0.2)
        try XCTUnwrap(window.childWindows?.first).cancelOperation(nil)
        XCTAssertFalse(model.isPresented)
    }
}
#endif
