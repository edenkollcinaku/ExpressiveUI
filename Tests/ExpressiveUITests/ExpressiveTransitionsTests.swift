import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveTransitionsTests: XCTestCase {
    private typealias Frame = ExpressiveTransitionFrame

    private func frame(
        _ presence: Double, _ isArriving: Bool, _ pattern: ExpressiveTransitionPattern,
        _ direction: ExpressiveTransitionDirection = .forward, reducesMotion: Bool = false
    ) -> Frame {
        Frame.at(presence, isArriving: isArriving, pattern: pattern, direction: direction, reducesMotion: reducesMotion)
    }

    private let patterns: [ExpressiveTransitionPattern] = [
        .topLevel, .sharedAxis(.horizontal), .sharedAxis(.vertical), .sharedAxis(.depth), .lateral,
    ]

    // MARK: All of them

    func testAScreenInItsPlaceIsLeftAlone() {
        for pattern in patterns {
            for direction in [ExpressiveTransitionDirection.forward, .backward] {
                XCTAssertEqual(frame(1, true, pattern, direction), Frame())
                XCTAssertEqual(frame(1, false, pattern, direction), Frame())
            }
        }
    }

    func testReduceMotionIsACrossFade() {
        for pattern in patterns {
            for isArriving in [true, false] {
                XCTAssertEqual(frame(0.3, isArriving, pattern, reducesMotion: true), Frame(opacity: 0.3))
            }
        }
        XCTAssertEqual(frame(1.2, true, .topLevel, reducesMotion: true).opacity, 1)
    }

    /// Going back is going forward played the other way: what arrives comes from where it left to.
    func testBackwardIsForwardFromTheOtherSide() {
        for pattern in patterns where pattern != .topLevel {
            let left = frame(0, false, pattern, .forward)
            let back = frame(0, true, pattern, .backward)
            XCTAssertEqual(left.offset, back.offset)
            XCTAssertEqual(left.travel, back.travel)
            XCTAssertEqual(left.scale, back.scale)
        }
    }

    // MARK: The curve

    /// `M 0,0 C 0.05, 0, 0.133333, 0.06, 0.166666, 0.4 C 0.208333, 0.82, 0.25, 1, 1, 1`, solved for y.
    func testTheEmphasizedCurveIsThatOfAndroidsViews() {
        for (time, position) in [
            (0, 0), (0.1, 0.093), (0.16, 0.341), (1.0 / 6, 0.4), (0.18, 0.520), (0.24, 0.754), (0.5, 0.951), (1, 1),
        ] {
            XCTAssertEqual(ExpressiveEmphasizedCurve.position(at: time), position, accuracy: 0.001, "at \(time)")
        }
    }

    // MARK: Fade through

    /// One screen is gone at 35%, and the other has not started before it.
    func testTheTwoScreensAreNeverSeenTogether() {
        XCTAssertEqual(Frame.fadeThrough(1 - 0.175, isArriving: false), 0.5, accuracy: 1e-9)
        XCTAssertEqual(Frame.fadeThrough(1 - 0.35, isArriving: false), 0, accuracy: 1e-9)
        XCTAssertEqual(Frame.fadeThrough(0.35, isArriving: true), 0, accuracy: 1e-9)
        XCTAssertEqual(Frame.fadeThrough(0.675, isArriving: true), 0.5, accuracy: 1e-9)
        for step in 0...100 {
            let progress = Double(step) / 100
            let leaving = Frame.fadeThrough(1 - progress, isArriving: false)
            let arriving = Frame.fadeThrough(progress, isArriving: true)
            XCTAssertEqual(min(leaving, arriving), 0, accuracy: 1e-9)
            XCTAssertTrue((0...1).contains(leaving) && (0...1).contains(arriving))
        }
    }

    func testOnlyTheArrivingScreenIsScaledAtTheTopLevel() {
        XCTAssertEqual(frame(0, true, .topLevel).scale, 0.92, accuracy: 1e-9)
        XCTAssertEqual(frame(0.5, true, .topLevel).scale, 0.96, accuracy: 1e-9)
        XCTAssertEqual(frame(0.5, false, .topLevel).scale, 1)
    }

    // MARK: Shared axis

    func testForwardComesFromTheTrailingEdge() {
        XCTAssertEqual(frame(0, true, .sharedAxis(.horizontal)).offset, CGSize(width: 30, height: 0))
        XCTAssertEqual(frame(0, false, .sharedAxis(.horizontal)).offset, CGSize(width: -30, height: 0))
        XCTAssertEqual(frame(0.5, true, .sharedAxis(.horizontal), .backward).offset, CGSize(width: -15, height: 0))
    }

    func testForwardGoesUp() {
        XCTAssertEqual(frame(0, true, .sharedAxis(.vertical)).offset, CGSize(width: 0, height: 30))
        XCTAssertEqual(frame(0, false, .sharedAxis(.vertical)).offset, CGSize(width: 0, height: -30))
    }

    func testForwardGoesIn() {
        XCTAssertEqual(frame(0, true, .sharedAxis(.depth)).scale, 0.8, accuracy: 1e-9)
        XCTAssertEqual(frame(0, false, .sharedAxis(.depth)).scale, 1.1, accuracy: 1e-9)
        XCTAssertEqual(frame(0, true, .sharedAxis(.depth), .backward).scale, 1.1, accuracy: 1e-9)
        XCTAssertEqual(frame(0, false, .sharedAxis(.depth), .backward).scale, 0.8, accuracy: 1e-9)
    }

    /// The two pages touch all the way across.
    func testPeersSlideAsOne() {
        for step in 0...10 {
            let progress = Double(step) / 10
            let arriving = frame(progress, true, .lateral)
            let leaving = frame(1 - progress, false, .lateral)
            XCTAssertEqual(arriving.travel.width - leaving.travel.width, 1, accuracy: 1e-9)
            XCTAssertEqual(arriving.opacity, 1)
            XCTAssertEqual(leaving.opacity, 1)
        }
    }

    // MARK: Direction

    func testAScreenKeepsTheDirectionItSetOffIn() {
        let course = ExpressiveCourse()
        XCTAssertEqual(course.direction(.forward, isUnderWay: false), .forward)
        XCTAssertEqual(course.direction(.backward, isUnderWay: false), .backward)
        XCTAssertEqual(course.direction(.backward, isUnderWay: true), .backward)
        XCTAssertEqual(course.direction(.forward, isUnderWay: true), .backward, "turned round on the way")
        XCTAssertEqual(course.direction(.forward, isUnderWay: false), .forward)
    }

    func testTheOrderOfTheStepsIsTheDirection() {
        let order = ExpressiveStepOrder<Int>()
        XCTAssertEqual(order.direction(to: 2), .forward)
        XCTAssertEqual(order.direction(to: 5), .forward)
        XCTAssertEqual(order.direction(to: 5), .forward)
        XCTAssertEqual(order.direction(to: 3), .backward)
        XCTAssertEqual(order.direction(to: 3), .backward, "drawing it again is not a step")
        XCTAssertEqual(order.direction(to: 4), .forward)
    }

    // MARK: Expanding

    private let box = CGRect(x: 0, y: 0, width: 100, height: 64)

    /// Half open is half of the 64 and the 16 its shadow takes up.
    func testItOpensOutOfItsEdge() {
        func open(_ edge: CGRectEdge, _ fraction: CGFloat) -> CGRect {
            ExpressiveRevealShape(edge: edge, corner: .none, fraction: fraction).path(in: box).boundingRect
        }
        XCTAssertEqual(open(.minYEdge, 0.5), CGRect(x: 0, y: 0, width: 100, height: 40))
        XCTAssertEqual(open(.maxYEdge, 0.5), CGRect(x: 0, y: 24, width: 100, height: 40))
        XCTAssertEqual(open(.minXEdge, 0.25), CGRect(x: 0, y: 0, width: 29, height: 64))
        XCTAssertEqual(open(.maxXEdge, 0.25), CGRect(x: 71, y: 0, width: 29, height: 64))
        XCTAssertTrue(ExpressiveRevealShape(edge: .minYEdge, corner: .none, fraction: 0).path(in: box).isEmpty)
        XCTAssertTrue(ExpressiveRevealShape(edge: .minYEdge, corner: 16, fraction: -0.1).path(in: box).isEmpty)
    }

    /// A shadow reaches outside the container and must not be cut off at the end of it, nor arrive
    /// all at once.
    func testOpenItCutsNothingOff() {
        func reach(_ fraction: CGFloat) -> CGRect {
            ExpressiveRevealShape(edge: .minYEdge, corner: 16, fraction: fraction).path(in: box).boundingRect
        }
        XCTAssertEqual(reach(0.8), box, "all of it is open, and none of the shadow")
        XCTAssertEqual(reach(0.9).minX, -8, accuracy: 1e-6)
        XCTAssertEqual(reach(0.9).maxY, 72, accuracy: 1e-6)
        XCTAssertTrue(reach(1).contains(box.insetBy(dx: -500, dy: -500)))
    }

    func testLeadingIsOnTheRightInArabic() {
        XCTAssertEqual(Edge.leading.cgRectEdge(.leftToRight), .minXEdge)
        XCTAssertEqual(Edge.leading.cgRectEdge(.rightToLeft), .maxXEdge)
        XCTAssertEqual(Edge.trailing.cgRectEdge(.rightToLeft), .minXEdge)
        XCTAssertEqual(Edge.top.cgRectEdge(.rightToLeft), .minYEdge)
    }

    // MARK: Sliding

    func testItSlidesOutOverTheSafeAreaToo() {
        let size = CGSize(width: 402, height: 64)
        let safeArea = EdgeInsets(top: 62, leading: 0, bottom: 34, trailing: 0)
        XCTAssertEqual(Edge.bottom.offset(1, size: size, safeArea: safeArea), CGSize(width: 0, height: 98))
        XCTAssertEqual(Edge.top.offset(0.5, size: size, safeArea: safeArea), CGSize(width: 0, height: -63))
        XCTAssertEqual(Edge.leading.offset(1, size: size, safeArea: safeArea), CGSize(width: -402, height: 0))
        XCTAssertEqual(Edge.trailing.offset(1, size: size, safeArea: safeArea), CGSize(width: 402, height: 0))
        XCTAssertEqual(Edge.bottom.offset(0, size: size, safeArea: safeArea), .zero)
    }
}

#if os(macOS)
import AppKit

/// In a real window, off the screen: what is really drawn on the way from one screen to the next.
@MainActor
final class ExpressiveTransitionWindowTests: XCTestCase {
    private final class Model: ObservableObject {
        @Published var step = 0
    }

    private struct Harness: View {
        @ObservedObject var model: Model

        var body: some View {
            ExpressiveSharedAxis(value: model.step) { $0 == 0 ? Color(.sRGB, red: 1, green: 0, blue: 0) : Color(.sRGB, red: 0, green: 0, blue: 1) }
                .background(.white)
        }
    }

    /// One look at the window, which is white behind the two screens.
    private struct Look {
        var time: TimeInterval
        var red: CGFloat
        var blue: CGFloat
        /// How far each side of the screen is from the window's.
        var leftGap: CGFloat
        var rightGap: CGFloat

        /// Screen 0 is red, so what it takes from the white is blue. The display's own colours come
        /// between, and leave a pure red at 0.95.
        var showsFirst: Bool { blue < 0.9 }
        var showsSecond: Bool { red < 0.9 }
    }

    /// Half faded over white, something white is white, whatever it covers.
    func testWhatIsCoveredDoesNotShowThroughAFade() throws {
        func brightness<V: View>(_ view: V) throws -> CGFloat {
            let host = NSHostingView(rootView: view.frame(width: 100, height: 100).background(.white))
            host.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
            host.layoutSubtreeIfNeeded()
            let image = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: image)
            return try XCTUnwrap(image.colorAt(x: image.pixelsWide / 2, y: image.pixelsHigh / 2)?.brightnessComponent)
        }
        let covered = ZStack { Color.black; Color.white }
        for pattern in [ExpressiveTransitionPattern.topLevel, .sharedAxis(.horizontal), .sharedAxis(.depth)] {
            let screen = covered.modifier(ExpressiveScreenModifier(presence: 0.8, isArriving: false, pattern: pattern))
            XCTAssertEqual(try brightness(screen), 1, accuracy: 0.01)
        }
        let panel = covered.modifier(ExpressiveExpandModifier(presence: 0.6, isArriving: false, edge: .top, corner: 0))
        XCTAssertEqual(try brightness(panel), 1, accuracy: 0.01)
        let container = ExpressiveContainerTransformStage(
            openness: 0.125, fixedCourse: .entering, anchor: CGRect(x: 0, y: 0, width: 100, height: 100),
            container: ExpressiveTransformedContainer(color: .white), source: Color.white, page: covered
        )
        XCTAssertEqual(try brightness(container), 1, accuracy: 0.01)
    }

    /// An offset in points, a share of the view's size and SwiftUI's own offset are three ways to
    /// move something, and all of them have to know which side is the leading one.
    func testWhatSlidesGoesToItsOwnSideReadEitherWay() throws {
        /// Where the middle of a 40pt square is drawn, in the middle of 100pt to begin with.
        func middle<V: View>(_ view: V, _ direction: LayoutDirection) throws -> CGFloat {
            let host = NSHostingView(
                rootView: view.frame(width: 100, height: 40).background(.white).environment(\.layoutDirection, direction)
            )
            host.frame = CGRect(x: 0, y: 0, width: 100, height: 40)
            host.layoutSubtreeIfNeeded()
            let image = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: image)
            let drawn = (0..<image.pixelsWide).filter {
                image.colorAt(x: $0, y: image.pixelsHigh / 2)?.greenComponent ?? 1 < 0.8
            }
            return CGFloat(try XCTUnwrap(drawn.first) + XCTUnwrap(drawn.last) + 1) / 2 * 100 / CGFloat(image.pixelsWide)
        }
        let square = Color.red.frame(width: 40, height: 40)
        for (direction, trailing) in [(LayoutDirection.leftToRight, CGFloat(1)), (.rightToLeft, -1)] {
            for (edge, side) in [(Edge.leading, CGFloat(-1)), (.trailing, 1)] {
                let slid = square.modifier(ExpressiveSlideModifier(presence: 0.5, edge: edge))
                XCTAssertEqual(try middle(slid, direction), 50 + 20 * side * trailing, accuracy: 1, "\(edge) \(direction)")
            }
            let page = square.modifier(ExpressiveScreenModifier(presence: 0.5, isArriving: true, pattern: .lateral))
            XCTAssertEqual(try middle(page, direction), 50 + 20 * trailing, accuracy: 1)
            let step = square.modifier(ExpressiveScreenModifier(presence: 0.8, isArriving: false, pattern: .sharedAxis(.horizontal)))
            XCTAssertEqual(try middle(step, direction), 50 - 6 * trailing, accuracy: 1)
        }
    }

    private func window(_ model: Model, direction: LayoutDirection = .leftToRight) -> NSWindow {
        let window = NSWindow(
            contentRect: CGRect(x: -3000, y: -3000, width: 200, height: 20),
            styleMask: [.borderless], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(
            rootView: Harness(model: model).environment(\.layoutDirection, direction)
        )
        window.orderFrontRegardless()
        wait(0.1)
        return window
    }

    private func wait(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    private func look(at window: NSWindow, since start: Date) throws -> Look {
        let view = try XCTUnwrap(window.contentView)
        let image = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        let time = Date().timeIntervalSince(start)
        view.cacheDisplay(in: view.bounds, to: image)
        let row = try (0..<image.pixelsWide).map {
            try XCTUnwrap(image.colorAt(x: $0, y: image.pixelsHigh / 2)?.usingColorSpace(.sRGB))
        }
        let scale = CGFloat(image.pixelsWide) / view.bounds.width
        let middle = row[row.count / 2]
        let left = row.firstIndex { $0.greenComponent < 0.97 } ?? 0
        let right = row.lastIndex { $0.greenComponent < 0.97 } ?? row.count - 1
        return Look(
            time: time, red: middle.redComponent, blue: middle.blueComponent,
            leftGap: CGFloat(left) / scale, rightGap: CGFloat(row.count - 1 - right) / scale
        )
    }

    private func go(_ model: Model, to step: Int, in window: NSWindow, for seconds: TimeInterval = 0.6) throws -> [Look] {
        let start = Date()
        model.step = step
        var looks: [Look] = []
        while Date().timeIntervalSince(start) < seconds {
            wait(0.01)
            looks.append(try look(at: window, since: start))
        }
        return looks
    }

    func testBothScreensGoTheSameWay() throws {
        let model = Model()
        let window = window(model)
        defer { window.close() }

        let there = try go(model, to: 1, in: window)
        XCTAssertTrue(there.filter(\.showsFirst).allSatisfy { $0.leftGap < 1 })
        XCTAssertTrue(there.filter(\.showsSecond).allSatisfy { $0.rightGap < 1 })
        XCTAssertTrue(there.contains { $0.showsSecond && $0.leftGap > 1 })

        let back = try go(model, to: 0, in: window)
        XCTAssertTrue(back.filter(\.showsSecond).allSatisfy { $0.rightGap < 1 }, "it leaves by the way it came")
        XCTAssertTrue(back.filter(\.showsFirst).allSatisfy { $0.leftGap < 1 })
        XCTAssertTrue(back.contains { $0.showsFirst && $0.rightGap > 1 })
    }

    func testForwardIsRightwardsReadRightToLeft() throws {
        let model = Model()
        let window = window(model, direction: .rightToLeft)
        defer { window.close() }
        let there = try go(model, to: 1, in: window)
        XCTAssertTrue(there.filter(\.showsSecond).allSatisfy { $0.leftGap < 1 })
        XCTAssertTrue(there.contains { $0.showsSecond && $0.rightGap > 1 })
    }

    func testOneScreenIsGoneBeforeTheNextIsThere() throws {
        let model = Model()
        let window = window(model)
        defer { window.close() }
        let looks = try go(model, to: 1, in: window)
        XCTAssertFalse(looks.contains { $0.showsFirst && $0.showsSecond })
        XCTAssertTrue(looks.contains(where: \.showsSecond))
    }

    /// An opacity that is animated towards each frame's value, rather than given it, is far behind.
    func testTheFadeKeepsUpWithTheCurve() throws {
        let model = Model()
        let window = window(model)
        defer { window.close() }
        for look in try go(model, to: 1, in: window) where look.time > 0.15 {
            // A busy machine draws late, so this is where it should have been a while ago.
            let progress = ExpressiveEmphasizedCurve.position(at: min((look.time - 0.08) / 0.45, 1))
            let opacity = ExpressiveTransitionFrame.fadeThrough(progress, isArriving: true)
            XCTAssertGreaterThan(1 - look.red, opacity - 0.05, "after \(look.time)")
        }
    }

    func testTurnedRoundOnTheWayNothingJumps() throws {
        let model = Model()
        let window = window(model)
        defer { window.close() }
        for delay in [0.03, 0.1, 0.2] {
            _ = try go(model, to: 1, in: window, for: delay)
            let back = try go(model, to: 0, in: window, for: 0.7)
            XCTAssertTrue(back.filter(\.showsSecond).allSatisfy { $0.rightGap < 1 }, "never to the other side")
            let last = try XCTUnwrap(back.last)
            XCTAssertTrue(last.showsFirst && !last.showsSecond)
            XCTAssertLessThan(last.leftGap + last.rightGap, 1)
        }
    }
}
#endif
