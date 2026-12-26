#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import ExpressiveUI

/// Sliders in a window: under a mouse, and part of the way through an animation of the page's.
@MainActor
final class ExpressiveSliderLiveTests: XCTestCase {
    private final class Page: ObservableObject {
        @Published var width: CGFloat = 300
    }

    private struct Content: View {
        @ObservedObject var page: Page
        var body: some View {
            ExpressiveSlider(
                value: .constant(0.6),
                colors: ExpressiveSliderColors(handle: .black, activeTrack: .black, inactiveTrack: .black)
            )
            .frame(width: page.width)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    /// The track used to be at its new width at once, with the handle still on its way there.
    func testAHandleStaysInItsGapWhileTheSliderIsMadeNarrower() throws {
        let page = Page()
        let window = offscreenWindow(Content(page: page), size: CGSize(width: 320, height: 48))
        defer { window.close() }
        let before = try XCTUnwrap(handleAndGap(in: window))
        XCTAssertEqual(before.handle, before.gap, accuracy: 1)

        withAnimation(.linear(duration: 0.8)) { page.width = 120 }
        var stops: [CGFloat] = []
        for _ in 0..<60 where stops.last.map({ $0 > 72.5 }) ?? true {
            settle(0.05)
            let now = try XCTUnwrap(handleAndGap(in: window))
            XCTAssertEqual(now.handle, now.gap, accuracy: 1)
            stops.append(now.handle)
        }
        XCTAssertEqual(try XCTUnwrap(stops.last), 2 + 116 * 0.6, accuracy: 1)
        XCTAssertTrue(stops.contains { $0 > 80 && $0 < before.handle - 5 }, "nothing was seen on the way")
    }

    // MARK: Under a mouse

    private final class Values: ObservableObject {
        @Published var value = 0.5
        @Published var range = 0.2...0.6
        var edits: [Bool] = []
        var held: [ExpressiveRangeSlider.Handle?] = []
        var isOnScreen = false
    }

    private struct Sliders: View {
        @ObservedObject var values: Values
        var body: some View {
            VStack(spacing: 0) {
                ExpressiveSlider(value: $values.value) { values.edits.append($0) }.frame(height: 48)
                ExpressiveRangeSlider(range: $values.range) { values.edits.append($0) }
                    .onHeldHandleChange { values.held.append($0) }
                    .frame(height: 48)
            }
            // A turn after the sliders have been told, which is when they take what follows the mouse.
            .onAppear { DispatchQueue.main.async { DispatchQueue.main.async { values.isOnScreen = true } } }
        }
    }

    private func sliders(_ values: Values) -> NSWindow {
        let window = offscreenWindow(Sliders(values: values), size: CGSize(width: 304, height: 96))
        wait { values.isOnScreen }
        return window
    }

    /// Until something has happened, however busy the machine is, and then until it has been drawn.
    private func wait(for condition: () -> Bool) {
        let end = Date().addingTimeInterval(10)
        while !condition(), Date() < end { settle(0.01) }
        for _ in 0..<5 { settle(0.01) }
    }

    /// Presses at the first point, goes through the others and lets go at the last. The handles run
    /// from 2 to 302, so a value is a point's `x` less 2, over 300.
    private func press(_ points: [CGPoint], in window: NSWindow, before lifting: () -> Void = {}) {
        func send(_ type: NSEvent.EventType, at point: CGPoint) {
            let event = NSEvent.mouseEvent(
                with: type, location: CGPoint(x: point.x, y: 96 - point.y), modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1
            )
            event.map(window.sendEvent)
            wait { true }
        }
        guard let first = points.first, let last = points.last else { return }
        send(.leftMouseDown, at: first)
        points.dropFirst().forEach { send(.leftMouseDragged, at: $0) }
        lifting()
        send(.leftMouseUp, at: last)
    }

    func testAClickMovesTheHandleWhenItIsLetGo() {
        let values = Values()
        let window = sliders(values)
        defer { window.close() }
        press([CGPoint(x: 77, y: 24)], in: window) { XCTAssertEqual(values.value, 0.5) }
        XCTAssertEqual(values.value, 0.25, accuracy: 0.001)
        XCTAssertEqual(values.edits, [true, false])
    }

    func testADragMovesTheHandleAsItGoes() {
        let values = Values()
        let window = sliders(values)
        defer { window.close() }
        press([77, 120, 180, 227].map { CGPoint(x: $0, y: 24) }, in: window) {
            XCTAssertEqual(values.value, 0.75, accuracy: 0.001)
            XCTAssertEqual(values.edits, [true])
        }
        XCTAssertEqual(values.value, 0.75, accuracy: 0.001)
        XCTAssertEqual(values.edits, [true, false])
    }

    func testAPressThatSlidesOffChangesNothing() {
        let values = Values()
        let window = sliders(values)
        defer { window.close() }
        press([CGPoint(x: 77, y: 24), CGPoint(x: 77, y: 70)], in: window)
        XCTAssertEqual(values.value, 0.5)
        XCTAssertEqual(values.edits, [])
    }

    /// The handle at 182 is the nearer, and it stops at the other one.
    func testADragTakesTheNearerEndOfARange() {
        let values = Values()
        let window = sliders(values)
        defer { window.close() }
        press([180, 200, 242].map { CGPoint(x: $0, y: 72) }, in: window)
        XCTAssertEqual(values.range.lowerBound, 0.2)
        XCTAssertEqual(values.range.upperBound, 0.8, accuracy: 0.001)
        press([242, 150, 20].map { CGPoint(x: $0, y: 72) }, in: window)
        XCTAssertEqual(values.range, 0.2...0.2)
        XCTAssertEqual(values.edits, [true, false, true, false])
    }

    /// From the press on, which is when Compose's `startThumbInteractionSource` hears of it.
    func testTheCallerIsToldWhichHandleIsHeld() {
        let values = Values()
        let window = sliders(values)
        defer { window.close() }
        press([CGPoint(x: 64, y: 72)], in: window) {
            XCTAssertEqual(values.held, [.start])
            XCTAssertEqual(values.edits, [], "a press is not an edit yet")
        }
        XCTAssertEqual(values.held, [.start, nil])
        press([180, 200, 242].map { CGPoint(x: $0, y: 72) }, in: window) { XCTAssertEqual(values.held.last, .end) }
        XCTAssertEqual(values.held, [.start, nil, .end, nil])
    }

    /// One on top of the other, the way it is dragged says which it was. A mouse has next to no slop, so the
    /// press is right on them.
    func testAHandleUnderTheOtherIsHeldOnceItIsDragged() {
        let values = Values()
        values.range = 0.5...0.5
        let window = sliders(values)
        defer { window.close() }
        press([152, 130, 100].map { CGPoint(x: $0, y: 72) }, in: window)
        XCTAssertEqual(values.held, [.end, .start, nil])
        XCTAssertLessThan(values.range.lowerBound, 0.4)
        XCTAssertEqual(values.range.upperBound, 0.5)
    }

    // MARK: Its label

    private final class Pages: ObservableObject {
        @Published var shown = 0
    }

    private struct TwoPages: View {
        @ObservedObject var pages: Pages
        var body: some View {
            ScrollViewReader { reader in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 0) {
                        Color.clear.frame(width: 304, height: 96).id(0)
                        ExpressiveSlider(value: .constant(1))
                            .expressiveSliderValueLabel(isPersistent: true) { Text(verbatim: "\($0) kilometres") }
                            .padding(.top, 48)
                            .frame(width: 304, height: 96)
                            .id(1)
                    }
                }
                .onReceive(pages.$shown) { reader.scrollTo($0, anchor: .leading) }
            }
        }
    }

    /// Scrolling moves a slider without laying it out again.
    func testALabelThatStaysIsKeptInTheWindowAfterItsPageIsScrolledIn() throws {
        let pages = Pages()
        let window = offscreenWindow(TwoPages(pages: pages), size: CGSize(width: 304, height: 96))
        defer { window.close() }
        pages.shown = 1
        settle(0.5)
        let view = try XCTUnwrap(window.contentView)
        let bitmap = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let scale = CGFloat(bitmap.pixelsWide) / view.bounds.width
        // Between the slider's top at 48 and the label's, which is 29pt higher.
        let label = (0..<bitmap.pixelsWide).filter { bitmap.colorAt(x: $0, y: Int(26 * scale))?.alphaComponent ?? 0 > 0.9 }
        XCTAssertEqual(CGFloat(try XCTUnwrap(label.last) + 1) / scale, 304, accuracy: 1)
        XCTAssertLessThan(CGFloat(label.count) / scale, 200)
    }

    // MARK: In a picture

    /// `ImageRenderer` draws a yellow sign in place of a platform view.
    func testAPictureOfASliderHasNoWarningSignInIt() throws {
        for isPersistent in [true, false] {
            let slider = ExpressiveSlider(value: .constant(0.6))
                .expressiveSliderValueLabel(isPersistent: isPersistent) { Text(verbatim: "\($0)") }
                .frame(width: 200, height: 48)
            let picture = try XCTUnwrap(ImageRenderer(content: slider).cgImage)
            let bitmap = NSBitmapImageRep(cgImage: picture)
            for x in 0..<bitmap.pixelsWide {
                let colour = try XCTUnwrap(bitmap.colorAt(x: x, y: 40)?.usingColorSpace(.deviceRGB))
                XCTAssertFalse(colour.alphaComponent > 0.5 && colour.redComponent > 0.9 && colour.blueComponent < 0.3)
            }
        }
    }

    // MARK: Part of the way

    /// The middles of the handle, looked for above the track, and of the gap in the track.
    private func handleAndGap(in window: NSWindow) -> (handle: CGFloat, gap: CGFloat)? {
        guard let view = window.contentView,
              let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return nil }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let scale = CGFloat(bitmap.pixelsWide) / view.bounds.width

        func isDrawn(_ x: Int, _ y: CGFloat) -> Bool {
            guard let colour = bitmap.colorAt(x: x, y: Int(y * scale))?.usingColorSpace(.deviceRGB) else { return false }
            return colour.alphaComponent > 0.5 && colour.redComponent < 0.5
        }
        func middle(_ columns: [Int]) -> CGFloat? {
            guard let first = columns.first, let last = columns.last else { return nil }
            return CGFloat(first + last + 1) / 2 / scale
        }
        let columns = Array(0..<bitmap.pixelsWide)
        // Off the handle's own middle, which is in the gap.
        let track = columns.filter { isDrawn($0, 17) }
        guard let handle = middle(columns.filter { isDrawn($0, 6) }), let start = track.first, let end = track.last,
              let gap = middle((start...end).filter { !isDrawn($0, 17) || abs(CGFloat($0) / scale - handle) < 3 })
        else { return nil }
        return (handle, gap)
    }
}
#endif
