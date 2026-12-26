#if os(macOS)
import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveWideNavigationRailTests: XCTestCase {
    private typealias Geometry = ExpressiveNavigationItemGeometry
    private typealias Rail = ExpressiveWideNavigationRailState

    private func rail(
        _ value: ExpressiveWideNavigationRailValue, direction: LayoutDirection = .leftToRight,
        labels: [CGFloat?] = [38, 44, 53], labelHeight: CGFloat = 20,
        arrangement: ExpressiveWideNavigationRailArrangement = .top, hasHeader: Bool = true
    ) -> FrameLog {
        let state = Rail(initialValue: value)
        return layOut(in: CGSize(width: 800, height: 900), direction: direction) { log in
            HStack(spacing: 0) {
                ExpressiveWideNavigationRail(state: state, arrangement: arrangement) {
                    if hasHeader { Color.clear.frame(width: 76, height: 112).logFrame("header", to: log) }
                } content: {
                    MeasuredDestinations(log: log, labels: labels, labelHeight: labelHeight)
                }
                .logFrame("rail", to: log)
                Color.clear.logFrame("page", to: log)
            }
        }
    }

    // MARK: The rail on a phone, as `uiautomator` reports it less the 24dp of the status bar

    func testTheClosedRail() {
        let log = rail(.collapsed, labelHeight: 16)
        XCTAssertEqual(log["rail"], CGRect(x: 0, y: 0, width: 96, height: 900))
        XCTAssertEqual(log["header"].origin, CGPoint(x: 0, y: 44))
        for index in 0..<3 {
            XCTAssertEqual(log["item\(index)"], CGRect(x: 0, y: 196 + CGFloat(index) * 68, width: 96, height: 64))
            XCTAssertEqual(log["icon\(index)"].origin, CGPoint(x: 36, y: log["item\(index)"].minY + 10))
            XCTAssertEqual(log["label\(index)"].minY, log["item\(index)"].minY + 42)
            XCTAssertEqual(log["label\(index)"].midX, 48, accuracy: 0.4)
        }
    }

    func testTheOpenRail() {
        let log = rail(.expanded)
        XCTAssertEqual(log["rail"].width, 220)
        XCTAssertEqual(log["page"].minX, 220)
        for (index, width) in [122.0, 128, 137].enumerated() {
            XCTAssertEqual(log["item\(index)"], CGRect(x: 0, y: 196 + CGFloat(index) * 56, width: width, height: 56))
            XCTAssertEqual(log["icon\(index)"].origin, CGPoint(x: 36, y: log["item\(index)"].minY + 16))
            XCTAssertEqual(log["label\(index)"].origin, CGPoint(x: 68, y: log["item\(index)"].minY + 18))
        }
    }

    func testRightToLeft() {
        let log = rail(.expanded, direction: .rightToLeft)
        XCTAssertEqual(log["rail"].maxX, 800)
        XCTAssertEqual(log["icon0"].maxX, 800 - 36)
        XCTAssertEqual(log["label0"].maxX, 800 - 68)
    }

    /// An open rail is as wide as its widest destination with 20 beyond it, up to 360.
    func testALongLabelWidensTheOpenRail() {
        XCTAssertEqual(rail(.expanded, labels: [38, 160])["rail"].width, 160 + 84 + 20)
        XCTAssertEqual(rail(.expanded, labels: [38, 1000])["rail"].width, 360)
        XCTAssertEqual(rail(.collapsed, labels: [38, 1000])["rail"].width, 96)
    }

    func testArrangement() {
        // 56 high and touching when the rail is open.
        XCTAssertEqual(rail(.expanded, arrangement: .center)["item0"].minY, 450 - 84)
        XCTAssertEqual(rail(.expanded, arrangement: .bottom)["item2"].maxY, 900)
        // 64 high and 4 apart when it is closed.
        XCTAssertEqual(rail(.collapsed, arrangement: .center)["item0"].minY, 450 - 100)
        XCTAssertEqual(rail(.expanded, hasHeader: false)["item0"].minY, 44)
    }

    func testARailWithNothingInIt() {
        XCTAssertEqual(rail(.collapsed, labels: [], hasHeader: false)["rail"].width, 96)
        XCTAssertEqual(rail(.expanded, labels: [])["rail"].width, 220)
    }

    func testOnlyTheDestinationsAreTabs() {
        let rail = ExpressiveWideNavigationRail(
            selection: .constant(0), items: [.init(value: 0, systemImage: "house", label: "Home")]
        ) { Button("Menu") {} }
        XCTAssertEqual(readsAsTab("Home", in: rail), true)
        XCTAssertEqual(readsAsTab("Menu", in: rail), false)
    }

    // MARK: Item

    private func item(_ position: CGFloat, _ selection: CGFloat = 1, isExpanded: Bool = true) -> Geometry {
        .morphing(
            icon: CGSize(width: 24, height: 24), label: CGSize(width: 40, height: 20), height: nil,
            padding: ExpressiveNavigationRailIndicatorPadding(), isExpanded: isExpanded, position: position,
            selection: selection
        )
    }

    func testAnItemOnItsWay() {
        XCTAssertEqual(item(0).stateLayer, CGRect(x: 20, y: 0, width: 56, height: 32))
        XCTAssertEqual(item(0.5).indicator, CGRect(x: 20, y: 0, width: 80, height: 44))
        // The state layer is placed from the item's width instead, and is half a point behind here.
        XCTAssertEqual(item(0.5).stateLayer, CGRect(x: 19.5, y: 0, width: 80, height: 44))
        XCTAssertEqual(item(1).stateLayer, CGRect(x: 20, y: 0, width: 104, height: 56))
        XCTAssertEqual(item(0).size, CGSize(width: 96, height: 56))
        XCTAssertEqual(item(1).size, CGSize(width: 124, height: 56))
        XCTAssertEqual(item(0).icon, CGPoint(x: 36, y: 4))
        XCTAssertEqual(item(1).icon, CGPoint(x: 36, y: 16))
    }

    /// The label is under the icon up to the middle and beside it from there, and not to be seen where
    /// it changes over.
    func testTheLabelChangesPlacesOutOfSight() throws {
        XCTAssertEqual(item(0.49).label?.x, 28)
        XCTAssertEqual(try XCTUnwrap(item(0.5).label).x, (68 - 10) * 0.5)
        XCTAssertEqual(try XCTUnwrap(item(0.5, isExpanded: false).label).x, 34)
        XCTAssertEqual(item(1).label, CGPoint(x: 68, y: 18))
        XCTAssertEqual(Geometry.labelOpacity(at: 0), 1)
        XCTAssertEqual(Geometry.labelOpacity(at: 0.25), 0.25)
        XCTAssertEqual(Geometry.labelOpacity(at: 0.5), 0)
        XCTAssertEqual(Geometry.labelOpacity(at: 1.05), 1)
    }

    /// Unlike the pill of a bar, which grows from its middle.
    func testThePillGrowsFromItsLeadingEdge() {
        XCTAssertEqual(item(1, 0.5).indicator, CGRect(x: 20, y: 0, width: 52, height: 56))
        XCTAssertEqual(item(0, 0.5).indicator, CGRect(x: 20, y: 0, width: 28, height: 32))
    }

    func testAnItemWithoutALabelIsACircleOpenOrClosed() {
        for position in [0, 1] as [CGFloat] {
            let item = Geometry.morphing(
                icon: CGSize(width: 24, height: 24), label: nil, height: 64,
                padding: ExpressiveNavigationRailIndicatorPadding(), isExpanded: position == 1, position: position,
                selection: 1
            )
            XCTAssertEqual(item.indicator, CGRect(x: 20, y: 4, width: 56, height: 56))
        }
    }

    // MARK: On the way

    private struct Fixed: View {
        let width: CGFloat
        var body: some View { Color.clear.frame(width: width, height: 56) }
    }

    /// The width a rail reports with its one item `item` wide, after it was laid out as each of
    /// `before` says.
    private func widths(item: CGFloat, _ steps: [(isExpanded: Bool, progress: CGFloat)]) -> [CGFloat] {
        final class Step: ObservableObject { @Published var value: (isExpanded: Bool, progress: CGFloat) = (true, 1) }
        struct Host: View {
            @ObservedObject var step: Step
            let item: CGFloat
            let log: FrameLog
            var body: some View {
                HStack(spacing: 0) {
                    ExpressiveWideNavigationRailLayout(
                        isExpanded: step.value.isExpanded, isModal: false, width: step.value.progress,
                        arrangement: .top, padding: EdgeInsets(), minimumInteractiveSize: 48
                    ) {
                        ExpressiveWideNavigationRailItems(progress: step.value.progress, minimumInteractiveSize: 48) {
                            Fixed(width: item)
                        }
                    }
                    .logFrame("rail", to: log)
                    Color.clear
                }
            }
        }
        let step = Step(), log = FrameLog()
        let window = offscreenWindow(Host(step: step, item: item, log: log), size: CGSize(width: 800, height: 400))
        defer { window.close() }
        return steps.map {
            step.value = $0
            settle(0.05)
            return log["rail"].width
        }
    }

    func testARailOfTheUsualWidthGoesStraightThere() {
        XCTAssertEqual(
            widths(item: 100, [(false, 0), (true, 0.5), (true, 1), (false, 0.5), (false, 0)]), [96, 158, 220, 158, 96]
        )
    }

    /// `widthFullRange`: a wider rail moves as if it were going the whole 360, and stops on the way. So
    /// it does not jump when it starts to close.
    func testAWiderRailDoesNotJump() {
        XCTAssertEqual(
            widths(item: 260, [(true, 0.5), (true, 1), (false, 0.99), (false, 0.5), (false, 0)]),
            [228, 280, 280, 228, 96]
        )
    }

    /// `labelMedium` under the icon and `labelLarge` beside it, on every frame of the way there and back.
    func testTheLabelChangesItsStyleWhereItChangesPlaces() {
        let state = Rail(), log = FrameLog()
        let window = offscreenWindow(
            HStack(spacing: 0) {
                ExpressiveWideNavigationRail(state: state) {
                    ExpressiveNavigationItem(isSelected: true) {} label: {
                        Text("Home").logFrame("label", to: log)
                    } icon: {
                        Color.clear.logFrame("icon", to: log)
                    }
                }
                Color.clear
            },
            size: CGSize(width: 800, height: 900)
        )
        defer { window.close() }
        var under: Set<CGFloat> = [], beside: Set<CGFloat> = [], places: Set<CGFloat> = []
        for _ in 0..<2 {
            Task { await state.toggle() }
            for _ in 0..<60 {
                settle(0.008)
                let label = log["label"]
                let width = (label.width * 10).rounded() / 10
                if label.minY >= log["icon"].maxY { under.insert(width) } else { beside.insert(width) }
                places.insert(label.minX)
            }
        }
        XCTAssertGreaterThan(places.count, 4, "it was seen on its way")
        XCTAssertEqual(under.count, 1)
        XCTAssertEqual(beside.count, 1)
        XCTAssertLessThan(under.first ?? .infinity, beside.first ?? 0)
    }

    /// A closed rail cuts its header off at its edge, and a `Surface` that cuts something off takes no
    /// touches for it.
    func testWhatAClosedRailCutsOffTakesNoClicks() {
        var header = 0, page = 0
        let window = offscreenWindow(
            HStack(spacing: 0) {
                ExpressiveWideNavigationRail {
                    Color.black.frame(width: 200, height: 56).onTapGesture { header += 1 }
                } content: {
                    EmptyView()
                }
                .zIndex(1) // Or the page, which comes later, would be the one on top.
                Color.white.contentShape(Rectangle()).onTapGesture { page += 1 }
            },
            size: CGSize(width: 400, height: 600)
        )
        defer { window.close() }
        settle(0.1)
        func click(x: CGFloat) {
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                NSEvent.mouseEvent(
                    with: type, location: CGPoint(x: x, y: 600 - 70), modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 0, clickCount: 1, pressure: 1
                ).map(window.sendEvent)
                settle(0.05)
            }
        }
        click(x: 50)
        XCTAssertEqual([header, page], [1, 0])
        click(x: 150)
        XCTAssertEqual([header, page], [1, 1])
    }

    // MARK: State

    func testTheStateSaysWhereItIsGoingAndWhenItIsThere() async {
        let rail = Rail()
        let opening = Task { await rail.expand() }
        try? await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(rail.targetValue, .expanded)
        XCTAssertEqual(rail.currentValue, .collapsed, "not until it is fully open")
        XCTAssertTrue(rail.isAnimating)
        let hasArrived = await opening.value
        XCTAssertTrue(hasArrived)
        XCTAssertEqual(rail.currentValue, .expanded)
        XCTAssertFalse(rail.isAnimating)

        let closing = Task { await rail.toggle() }
        try? await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(rail.targetValue, .collapsed)
        XCTAssertEqual(rail.currentValue, .collapsed, "as soon as it is not fully open any more")
        _ = await closing.value
    }

    func testARailThatIsSentBackNeverArrived() async {
        let rail = Rail()
        let opening = Task { await rail.expand() }
        try? await Task.sleep(nanoseconds: 50_000_000)
        let hasClosed = await rail.collapse()
        let hasOpened = await opening.value
        XCTAssertTrue(hasClosed)
        XCTAssertFalse(hasOpened)
        XCTAssertEqual(rail.currentValue, .collapsed)
        XCTAssertFalse(rail.isAnimating)
    }

    func testSnappingIsAtOnce() async {
        let rail = Rail(initialValue: .expanded)
        XCTAssertEqual(rail.currentValue, .expanded)
        rail.snap(to: .collapsed)
        XCTAssertEqual(rail.currentValue, .collapsed)
        XCTAssertEqual(rail.targetValue, .collapsed)
        let isThere = await rail.collapse()
        XCTAssertTrue(isThere)
        XCTAssertFalse(rail.isAnimating)
    }

    /// What `estimateAnimationDurationMillis` comes to for the same springs at a threshold of 0.01.
    func testDurations() {
        XCTAssertEqual(Rail.duration(of: ExpressiveMotionScheme.expressive.defaultSpatialSpring), 0.328, accuracy: 0.001)
        XCTAssertEqual(Rail.duration(of: ExpressiveMotionScheme.expressive.defaultEffectsSpring), 0.166, accuracy: 0.001)
    }

    // MARK: Modal

    private func modalRail(
        _ value: ExpressiveWideNavigationRailValue, hidesOnCollapse: Bool = false
    ) -> FrameLog {
        let state = Rail(initialValue: value)
        return layOut(in: CGSize(width: 402, height: 800)) { log in
            HStack(spacing: 0) {
                ExpressiveModalWideNavigationRail(
                    state: state, selection: .constant(0),
                    items: [.init(value: 0, systemImage: "house", label: "Home")], hidesOnCollapse: hidesOnCollapse
                )
                Color.clear.logFrame("page", to: log)
            }
        }
    }

    func testThePageKeepsItsPlaceWhenAModalRailOpens() {
        XCTAssertEqual(modalRail(.collapsed)["page"].minX, 96)
        XCTAssertEqual(modalRail(.expanded)["page"].minX, 96)
        XCTAssertEqual(modalRail(.collapsed, hidesOnCollapse: true)["page"].minX, 0)
        XCTAssertEqual(modalRail(.expanded, hidesOnCollapse: true)["page"].minX, 0)
    }

    /// Where the one icon of a modal rail was seen, from when `change` was made. That of the rail beside
    /// the page is there too, and first, unless the rail hides.
    private func places(
        from value: ExpressiveWideNavigationRailValue, hidesOnCollapse: Bool, _ change: (Rail) -> Void = { _ in }
    ) -> [CGPoint] {
        let state = Rail(initialValue: value)
        var places: [CGPoint] = []
        let window = offscreenWindow(
            HStack(spacing: 0) {
                ExpressiveModalWideNavigationRail(state: state, hidesOnCollapse: hidesOnCollapse) {
                    ExpressiveNavigationItem(isSelected: true) {} label: { Text("Home") } icon: {
                        GeometryReader { proxy in
                            let place = proxy.frame(in: .global).origin
                            let _ = MainActor.assumeIsolated { places.append(place) }
                            Color.clear
                        }
                    }
                }
                Color.clear
            },
            size: CGSize(width: 402, height: 800)
        )
        defer { window.close() }
        change(state)
        settle(0.5)
        return places
    }

    /// Compose's rail is open from the first frame when its state is.
    func testARailThatStartsOpenDoesNotSlideIn() {
        XCTAssertEqual(Set(places(from: .expanded, hidesOnCollapse: true).map(\.x)), [36])
        XCTAssertEqual(
            Set(places(from: .collapsed, hidesOnCollapse: true) { $0.snap(to: .expanded) }.map(\.x)), [36]
        )
        let opened = places(from: .collapsed, hidesOnCollapse: true) { state in Task { await state.expand() } }
        XCTAssertGreaterThan(Set(opened.map(\.x)).count, 2)
    }

    /// The rail beside the page has no room for open destinations, so it has closed ones until the open
    /// rail is there to cover it.
    func testTheRailBesideThePageIsClosedUntilItIsCovered() {
        let closed = places(from: .collapsed, hidesOnCollapse: false), open = places(from: .expanded, hidesOnCollapse: false)
        XCTAssertEqual(Set(closed.map(\.y)).count, 1)
        XCTAssertEqual(open.first, closed.first)
        XCTAssertNotEqual(open.last, closed.last)
    }

    /// A rail 300 wide that has come in, dragged by `distance` and let go of at `velocity`.
    private func letGo(after distance: CGFloat, velocity: CGFloat) -> ExpressiveWideNavigationRailValue {
        let clock = ManualClock()
        let slide = ExpressiveRailSlide(clock: clock)
        slide.update(width: 300)
        slide.move(to: .expanded)
        clock.run()
        slide.drag.hold()
        slide.drag.drag(by: distance)
        slide.release(velocity: velocity)
        clock.run()
        return slide.targetValue
    }

    func testWhereADraggedRailGoes() {
        XCTAssertEqual(letGo(after: -149, velocity: 0), .expanded)
        XCTAssertEqual(letGo(after: -151, velocity: 0), .collapsed)
        XCTAssertEqual(letGo(after: -40, velocity: -124), .expanded)
        XCTAssertEqual(letGo(after: -40, velocity: -125), .collapsed)
        XCTAssertEqual(letGo(after: -260, velocity: 125), .expanded)
    }

    func testARailComesInOnceItHasAWidthAndSaysWhenItHasLeft() {
        let clock = ManualClock()
        let slide = ExpressiveRailSlide(clock: clock)
        var arrivals: [ExpressiveWideNavigationRailValue] = []
        slide.drag.onArrive = { arrivals.append($0) }
        slide.move(to: .expanded)
        XCTAssertFalse(clock.isRunning)
        slide.update(width: 300)
        XCTAssertEqual(slide.position.offset, -300)
        XCTAssertEqual(slide.targetValue, .expanded)
        clock.run()
        XCTAssertEqual(slide.position.offset, 0)

        // Caught on its way out, it has not left.
        slide.move(to: .collapsed)
        clock.run(for: 0.05)
        slide.drag.hold()
        XCTAssertEqual(slide.targetValue, .expanded, "it is still nearer to its place")
        XCTAssertEqual(arrivals, [.expanded])
        slide.release(velocity: -500)
        clock.run()
        XCTAssertEqual(slide.position.offset, -300)
        XCTAssertEqual(arrivals, [.expanded, .collapsed])
    }

    /// Larger text makes the rail wider, and it stays where it was.
    func testARailThatChangesItsWidthStaysOpen() {
        let clock = ManualClock()
        let slide = ExpressiveRailSlide(clock: clock)
        slide.update(width: 220)
        slide.move(to: .expanded)
        clock.run()
        slide.update(width: 300)
        XCTAssertEqual(slide.position.offset, 0)
        slide.move(to: .collapsed)
        clock.run()
        XCTAssertEqual(slide.position.offset, -300)
    }
}
#endif
