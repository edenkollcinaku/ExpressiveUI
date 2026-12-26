#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import ExpressiveUI

/// Real windows and real clicks: what these check is what opens a menu, what closes it, and what a
/// click reaches.
@MainActor
final class ExpressiveMenuPresentationTests: XCTestCase {
    @MainActor private final class Model: ObservableObject {
        @Published var isPresented = false
        @Published var isOn = false
        var chosen: [String] = []
        var pageClicks = 0
        let frames = FrameLog()
    }

    private struct Harness: View {
        @ObservedObject var model: Model

        var body: some View {
            Color.gray
                .contentShape(Rectangle())
                .onTapGesture { model.pageClicks += 1 }
                .overlay(alignment: .topLeading) {
                    Color.blue
                        .frame(width: 48, height: 48)
                        .expressiveMenu(isPresented: $model.isPresented, groups: [
                            ExpressiveMenuGroup(items: [
                                ExpressiveMenuItem("") { model.chosen.append("do") }
                                    .labelContent { Text("Do").logFrame("do", to: model.frames) },
                                .init("Tick", isOn: $model.isOn),
                                .init("More", submenu: [
                                    ExpressiveMenuGroup(items: [
                                        ExpressiveMenuItem("") { model.chosen.append("inside") }
                                            .labelContent { Text("Inside").logFrame("inside", to: model.frames) },
                                        .init("Stay", dismissesMenu: false) { model.chosen.append("stay") },
                                    ]),
                                ]),
                                .init("Off", isEnabled: false) { model.chosen.append("off") },
                            ]),
                        ])
                        .padding(.leading, 20)
                        .padding(.top, 60)
                }
        }
    }

    // The menu is 120 wide at (20, 108): four rows of 48 after 2 of padding.
    private let action = CGPoint(x: 80, y: 134)
    private let tick = CGPoint(x: 80, y: 182)
    private let more = CGPoint(x: 80, y: 230)
    private let off = CGPoint(x: 80, y: 278)
    /// The submenu's top is at its item's, 206, and it starts where the menu ends.
    private let inside = CGPoint(x: 200, y: 232)
    private let stay = CGPoint(x: 200, y: 280)
    private let outside = CGPoint(x: 400, y: 380)

    private let model = Model()
    private var window: NSWindow!

    /// In the test itself, not in `setUp`: that would hold up the main queue, which is what shows a
    /// layer.
    private func openMenu() {
        window = NSWindow(
            contentRect: CGRect(x: -3000, y: -3000, width: 500, height: 420),
            styleMask: [.borderless], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: Harness(model: model).ignoresSafeArea())
        window.orderFrontRegardless()
        wait(0.1)
        model.isPresented = true
        // The label starts 4 and 12 into the menu, and is there once the menu has stopped growing.
        wait { self.model.frames["do"].minX == 36 && self.model.frames["do"].midY == self.action.y }
    }

    /// For what is not to happen, or takes a time of its own.
    private func wait(_ seconds: TimeInterval) { settle(seconds) }

    /// For what is to happen, however busy the Mac is.
    private func wait(file: StaticString = #filePath, line: UInt = #line, until isDone: () -> Bool) {
        let deadline = Date().addingTimeInterval(20)
        while !isDone(), Date() < deadline { settle(0.02) }
        XCTAssertTrue(isDone(), "it never happened", file: file, line: line)
    }

    private func waitForSubmenu(file: StaticString = #filePath, line: UInt = #line) {
        // It starts where the menu ends, at 140.
        wait(file: file, line: line) {
            self.submenu != nil && self.model.frames["inside"].minX == 156 && self.model.frames["inside"].midY == self.inside.y
        }
    }

    private var menu: NSWindow? { window.childWindows?.first }
    private var submenu: NSWindow? { menu?.childWindows?.first }

    private func send(_ type: NSEvent.EventType, _ point: CGPoint, to window: NSWindow) {
        let height = window.contentView?.bounds.height ?? 0
        window.sendEvent(
            NSEvent.mouseEvent(
                with: type, location: CGPoint(x: point.x, y: height - point.y), modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1
            )!
        )
    }

    private func click(_ point: CGPoint, in window: NSWindow?) throws {
        let window = try XCTUnwrap(window)
        send(.leftMouseDown, point, to: window)
        wait(0.05)
        send(.leftMouseUp, point, to: window)
        wait(0.05)
    }

    func testAnActionRunsAndCloses() throws {
        openMenu()
        defer { window.close() }
        XCTAssertNotNil(menu)
        try click(action, in: menu)
        wait { self.menu == nil }
        XCTAssertEqual(model.chosen, ["do"])
        XCTAssertFalse(model.isPresented)
    }

    func testATickLeavesTheMenuOpen() throws {
        openMenu()
        defer { window.close() }
        try click(tick, in: menu)
        wait { self.model.isOn }
        try click(tick, in: menu)
        wait { !self.model.isOn }
        XCTAssertTrue(model.isPresented)
    }

    func testADisabledItemDoesNothing() throws {
        openMenu()
        defer { window.close() }
        try click(off, in: menu)
        wait(0.3)
        XCTAssertEqual(model.chosen, [])
        XCTAssertTrue(model.isPresented)
    }

    /// `Popup` goes on the way down, and the page never hears of it.
    func testAPressOutsideClosesBeforeItIsLetGo() throws {
        openMenu()
        defer { window.close() }
        let menu = try XCTUnwrap(menu)
        send(.leftMouseDown, outside, to: menu)
        wait { !self.model.isPresented }
        send(.leftMouseUp, outside, to: menu)
        wait { self.menu == nil }
        XCTAssertEqual(model.pageClicks, 0)
    }

    func testEscapeCloses() throws {
        openMenu()
        defer { window.close() }
        try XCTUnwrap(menu).cancelOperation(nil)
        XCTAssertFalse(model.isPresented)
    }

    func testASubmenuOpensAndItsActionClosesBoth() throws {
        openMenu()
        defer { window.close() }
        try click(more, in: menu)
        waitForSubmenu()
        XCTAssertTrue(model.isPresented)
        try click(more, in: menu)
        wait(0.4)
        XCTAssertNotNil(submenu, "a second press leaves it open")
        try click(stay, in: submenu)
        wait { self.model.chosen == ["stay"] }
        XCTAssertNotNil(submenu)
        try click(inside, in: submenu)
        wait { self.menu == nil }
        XCTAssertEqual(model.chosen, ["stay", "inside"])
        XCTAssertFalse(model.isPresented)
    }

    func testAnythingElseInTheMenuClosesTheSubmenu() throws {
        openMenu()
        defer { window.close() }
        try click(more, in: menu)
        waitForSubmenu()
        try click(tick, in: menu)
        wait { self.submenu == nil }
        XCTAssertTrue(model.isPresented)
    }

    func testClosingTheMenuTakesItsSubmenuAlong() throws {
        openMenu()
        defer { window.close() }
        try click(more, in: menu)
        waitForSubmenu()
        model.isPresented = false
        wait { self.menu == nil }
        XCTAssertEqual(NSApp.windows.filter { $0.isVisible && $0 is NSPanel }.count, 0)
    }

    /// Moves the pointer to `point`, or out of the window, as the window's tracking area would report it.
    private func movePointer(to point: CGPoint?, in window: NSWindow?) throws {
        let window = try XCTUnwrap(window)
        let content = try XCTUnwrap(window.contentView)
        let area = try XCTUnwrap(content.trackingAreas.first)
        let location = point.map { CGPoint(x: $0.x, y: content.bounds.height - $0.y) } ?? CGPoint(x: -50, y: -50)
        func crossing(_ type: NSEvent.EventType) -> NSEvent {
            NSEvent.enterExitEvent(
                with: type, location: location, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, trackingNumber: Int(bitPattern: ObjectIdentifier(area)),
                userData: nil
            )!
        }
        if point == nil {
            content.mouseExited(with: crossing(.mouseExited))
        } else {
            content.mouseEntered(with: crossing(.mouseEntered))
        }
        wait(0.05)
    }

    func testAPointerOpensASubmenuAndCanCrossIntoIt() throws {
        openMenu()
        defer { window.close() }
        try movePointer(to: action, in: menu)
        XCTAssertNil(submenu)
        try movePointer(to: more, in: menu)
        waitForSubmenu()
        try movePointer(to: nil, in: menu)
        try movePointer(to: inside, in: submenu)
        wait(0.4)
        XCTAssertNotNil(submenu, "it is in the submenu")
        try movePointer(to: nil, in: submenu)
        wait { self.submenu == nil }
        XCTAssertTrue(model.isPresented)
    }

    /// Where the menu is on every frame of its way in, in a layout that runs `direction`.
    private func arrival(_ direction: LayoutDirection, style: ExpressivePresentationStyle) -> [CGRect] {
        final class Log { var frames: [CGRect] = [] }
        let log = Log()
        let anchor = Color.blue
            .frame(width: 48, height: 48)
            .expressiveMenuPopup(isPresented: .constant(true), style: style) {
                ExpressiveMenu(groups: [ExpressiveMenuGroup(items: [.init("Do") {}])])
                    .background(
                        GeometryReader { proxy in
                            let _ = log.frames.append(proxy.frame(in: .global))
                            Color.clear
                        }
                    )
            }
            .padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .environment(\.layoutDirection, direction)
        window = NSWindow(
            contentRect: CGRect(x: -3000, y: -3000, width: 500, height: 420),
            styleMask: [.borderless], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: anchor.ignoresSafeArea())
        window.orderFrontRegardless()
        wait { log.frames.last?.width == 120 }
        wait(0.3)
        window.close()
        // The first is from before the menu was measured, when it is not drawn yet.
        return Array(log.frames.dropFirst())
    }

    /// The anchor is 48 wide and 20 from the leading edge, and the menu 120 wide. It grows out of the
    /// middle of the anchor, 24 in from the menu's leading edge.
    func testTheMenuGrowsOutOfItsAnchorWhicheverWayTheTextRuns() throws {
        for style in [ExpressivePresentationStyle.modal, .passthrough(isInteractive: true)] {
            let leftToRight = try XCTUnwrap(arrival(.leftToRight, style: style).last)
            XCTAssertEqual(leftToRight.minX, 20, accuracy: 0.5)

            let frames = arrival(.rightToLeft, style: style)
            XCTAssertEqual(try XCTUnwrap(frames.last).maxX, 480, accuracy: 0.5)
            for frame in frames where frame.width > 0 {
                XCTAssertEqual(frame.minX + frame.width * 0.8, 456, accuracy: 0.5, "\(frame)")
            }
        }
    }
}
#endif
