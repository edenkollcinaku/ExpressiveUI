import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveExtendedFABTests: XCTestCase {
    private typealias Geometry = ExpressiveExtendedFABGeometry

    // MARK: - Geometry

    /// The reference app draws "Extended FAB" 165.3 wide at the small size, which leaves 109.3 for
    /// the text and the 8 before it once the padding and the icon are off.
    func testExpandedWidths() {
        let small = Geometry(size: .small, icon: 24, text: 109.3, isExpanded: true, progress: 1)
        XCTAssertEqual(small.width, 165.3, accuracy: 0.001)
        XCTAssertEqual(small.iconX, 16)
        XCTAssertEqual(small.textX, 40)
        let baseline = Geometry(size: .baseline, icon: 24, text: 100.3, isExpanded: true, progress: 1)
        XCTAssertEqual(baseline.width, 160.3, accuracy: 0.001)
    }

    func testCollapsedItIsAPlainFAB() {
        for size in ExpressiveExtendedFABSize.allCases {
            let shut = Geometry(size: size, icon: size.icon, text: size == .baseline ? 0 : 100, isExpanded: false, progress: 0)
            XCTAssertEqual(shut.width, size.height, "\(size)")
        }
        // The large icon starts at the padding and is 36 wide in 96, so Compose has it 2 off the middle.
        XCTAssertEqual(Geometry(size: .large, icon: 36, text: 100, isExpanded: false, progress: 0).iconX, 28)
        XCTAssertEqual(Geometry(size: .baseline, icon: 24, text: 0, isExpanded: false, progress: 0).iconX, 16)
    }

    /// The spring takes the width past both ends: 47 on the way in to 56, 175 on the way out to 165.
    func testTheWidthFollowsTheSpringPastBothEnds() {
        func width(_ progress: CGFloat) -> CGFloat {
            Geometry(size: .small, icon: 24, text: 109.3, isExpanded: true, progress: progress).width
        }
        XCTAssertLessThan(width(-0.08), 56)
        XCTAssertGreaterThan(width(1.08), 165.3)
        XCTAssertEqual(width(0.5), (56 + 165.3) / 2, accuracy: 0.001)
        XCTAssertEqual(width(-2), 0, "never negative")
    }

    /// The baseline size drops its padding in one frame, which moves the icon to the edge.
    func testTheBaselineSizeJumpsAsItStartsToClose() {
        let open = Geometry(size: .baseline, icon: 24, text: 100, isExpanded: true, progress: 1)
        let closing = Geometry(size: .baseline, icon: 24, text: 100, isExpanded: false, progress: 1)
        XCTAssertEqual(open.width - closing.width, 36)
        XCTAssertEqual(open.iconX, 16)
        XCTAssertEqual(closing.iconX, 0)
        let opening = Geometry(size: .baseline, icon: 24, text: 0, isExpanded: true, progress: 0)
        XCTAssertEqual(opening.width, 80, "`ExtendedFabMinimumWidth`")
    }

    // MARK: - Layout

    func testHeights() {
        for size in ExpressiveExtendedFABSize.allCases {
            XCTAssertEqual(fabSize(of: labelled.buttonStyle(.expressiveExtendedFAB(size))).height, size.height)
            XCTAssertEqual(fabSize(of: text.buttonStyle(.expressiveExtendedFAB(size))).height, size.height)
        }
    }

    /// The same title takes the icon and the gap less without one.
    func testATextOnItsOwnGetsItsOwnPadding() {
        for size in ExpressiveExtendedFABSize.allCases {
            let withIcon = fabSize(of: labelled.buttonStyle(.expressiveExtendedFAB(size))).width
            let without = fabSize(of: text.buttonStyle(.expressiveExtendedFAB(size))).width
            let expected = size.iconPadding + size.icon + size.iconSpacing - size.padding
            XCTAssertEqual(withIcon - without, expected, accuracy: 1, "\(size)")
        }
    }

    /// A label that is not a `Label` is a row, as Compose's `RowScope` content is.
    func testAnImageAndATextSitSideBySide() {
        let word = fabSize(of: Button("Compose") {}.buttonStyle(.expressiveExtendedFAB)).width
        let row = Button {} label: { Color.red.frame(width: 24, height: 24); Text("Compose") }
        for isExpanded in [true, false] {
            let size = fabSize(of: row.buttonStyle(.expressiveExtendedFAB(isExpanded: isExpanded)))
            XCTAssertEqual(size.width, word + 24 + 8, accuracy: 0.5)
            XCTAssertEqual(size.height, 56)
        }
    }

    func testCollapsedLayoutMeasuresAsThePlainFAB() {
        for size in ExpressiveExtendedFABSize.allCases {
            let fab = labelled.buttonStyle(.expressiveExtendedFAB(size, isExpanded: false))
            XCTAssertEqual(fabSize(of: fab), CGSize(width: size.height, height: size.height), "\(size)")
        }
    }

    /// As with the largest text sizes, where one line is taller than the button is.
    func testCollapsedItMakesNoRoomForItsText() {
        var typography = ExpressiveTypography()
        for role in [\ExpressiveTypography.titleMedium, \.titleLarge, \.headlineSmall, \.labelLarge] {
            typography[keyPath: role] = ExpressiveTextStyle(size: 90, lineHeight: 120)
        }
        for size in ExpressiveExtendedFABSize.allCases {
            let fab = labelled.buttonStyle(.expressiveExtendedFAB(size, isExpanded: false)).expressiveTypography(typography)
            XCTAssertEqual(fabSize(of: fab), CGSize(width: size.height, height: size.height), "\(size)")
            let open = labelled.buttonStyle(.expressiveExtendedFAB(size)).expressiveTypography(typography)
            XCTAssertEqual(fabSize(of: open).height, 120, "\(size)")
            let mirrored = fab.environment(\.layoutDirection, .rightToLeft)
            XCTAssertEqual(fabSize(of: mirrored), CGSize(width: size.height, height: size.height), "\(size)")
        }
    }

    func testAShortTextKeepsTheMinimumWidth() {
        XCTAssertEqual(fabSize(of: Button("I") {}.buttonStyle(.expressiveExtendedFAB)).width, 56)
        XCTAssertEqual(fabSize(of: Button("I") {}.buttonStyle(.expressiveExtendedFAB(.baseline))).width, 80)
    }

    func testALongTextWrapsAndTheButtonGrows() {
        let title: LocalizedStringKey = "An extended FAB with far more to say than anyone should put in one of these"
        let narrow = CGSize(width: 200, height: 1000)
        for style in [ExpressiveExtendedFABStyle(), ExpressiveExtendedFABStyle(.baseline)] {
            let labelled = fabSize(of: Button(title, systemImage: "plus") {}.buttonStyle(style), in: narrow)
            XCTAssertEqual(labelled.width, 200, "a wrapped text takes all the width there is")
            XCTAssertGreaterThan(labelled.height, 56)
            let text = fabSize(of: Button(title) {}.buttonStyle(style), in: narrow)
            XCTAssertEqual(text.width, 200)
            XCTAssertGreaterThan(text.height, 56)
        }
    }

    /// Three lines of `titleMedium` are 72 high, with an icon beside them and without.
    func testEveryLineIsAsTallAsItsRole() {
        for button in [AnyView(Button("One\nTwo\nThree", systemImage: "plus") {}), AnyView(Button("One\nTwo\nThree") {})] {
            XCTAssertEqual(fabSize(of: button.buttonStyle(.expressiveExtendedFAB)).height, 72)
        }
    }

    // MARK: - Motion

    /// Half the padding goes in one frame, and the container has to go with it. A tap closes the button
    /// inside an animation of SwiftUI's own, and so may an app: neither is for the container to follow.
    func testTheContainerJumpsWithItsContent() throws {
        for (size, alignment) in [(ExpressiveExtendedFABSize.baseline, Alignment.leading), (.baseline, .trailing), (.small, .trailing)] {
            let model = Model()
            let log = FrameLog()
            let window = offscreenWindow(
                Closing(model: model, log: log, size: size, alignment: alignment), size: CGSize(width: 300, height: 100)
            )
            defer { window.close() }
            let open = log["fab"].width
            withAnimation(.linear(duration: 20)) { model.isExpanded = false }
            settle(0.05)
            let laidOut = log["fab"], drawn = try container(in: window)
            if size == .baseline { XCTAssertLessThan(laidOut.width, open - 34) }
            XCTAssertEqual(drawn.lowerBound, laidOut.minX, accuracy: 1.5)
            XCTAssertEqual(drawn.upperBound, laidOut.maxX, accuracy: 1.5)
        }
    }

    private final class Model: ObservableObject {
        @Published var isExpanded = true
    }

    private struct Closing: View {
        @ObservedObject var model: Model
        let log: FrameLog
        let size: ExpressiveExtendedFABSize
        let alignment: Alignment
        var body: some View {
            Button("Extended FAB", systemImage: "plus") {}
                .buttonStyle(
                    .expressiveExtendedFAB(
                        size, isExpanded: model.isExpanded, color: .init(container: .red, content: .clear)
                    )
                )
                .logFrame("fab", to: log)
                .frame(width: 300, height: 100, alignment: alignment)
                .background(.white)
        }
    }

    /// Where the red begins and ends, a little above the middle.
    private func container(in window: NSWindow) throws -> ClosedRange<CGFloat> {
        let host = try XCTUnwrap(window.contentView)
        let picture = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: picture)
        let red = (0..<picture.pixelsWide).filter { x in
            let color = picture.colorAt(x: x, y: picture.pixelsHigh / 2)?.usingColorSpace(.sRGB)
            return color.map { $0.redComponent > 0.8 && $0.greenComponent < 0.5 } ?? false
        }
        let scale = host.bounds.width / CGFloat(picture.pixelsWide)
        return try CGFloat(XCTUnwrap(red.first)) * scale...CGFloat(XCTUnwrap(red.last) + 1) * scale
    }

    private var labelled: some View { Button("Extended FAB", systemImage: "plus") {} }
    private var text: some View { Button("Extended FAB") {} }
}

/// What is inside something that is opening or closing is laid out as if it were open.
@MainActor
final class ExpressiveRevealLayoutTests: XCTestCase {
    /// Many a parent places a view with the size the view answered, so half open the text is offered
    /// half of what it needs. It must not wrap.
    func testTheContentKeepsItsLinesWhileItOpens() {
        for progress in [0, 0.1, 0.5, 0.9, 1, 1.1] {
            let reveal = ExpressiveRevealLayout(progress: progress, from: .leading) { ReportsHeight(text: "Two words") }
            XCTAssertEqual(placedHeight(of: AnswersOnce { reveal }), oneLine, "\(progress), stack")
            XCTAssertEqual(placedHeight(of: reveal.fixedSize()), oneLine, "\(progress), fixed size")
        }
    }

    private var oneLine: CGFloat { placedHeight(of: ReportsHeight(text: "Two words")) }

    func testTheFrameOpensAndTheContentDoesNot() {
        let full = fabSize(of: ExpressiveRevealLayout(progress: 1, from: .leading) { Text("Two words") })
        let half = fabSize(of: ExpressiveRevealLayout(progress: 0.5, from: .leading) { Text("Two words") })
        XCTAssertEqual(half.width, full.width / 2, accuracy: 0.6)
        XCTAssertEqual(half.height, full.height)
        XCTAssertEqual(fabSize(of: ExpressiveRevealLayout(progress: -0.1, from: .leading) { Text("Two words") }).width, 0)
    }

    func testTheMostOfferedIsTheRoomThereIs() {
        var room = ExpressiveOfferedWidth()
        XCTAssertEqual(room.resolve(300, isResting: false), 300)
        XCTAssertEqual(room.resolve(40, isResting: false), 300, "its own size, coming back")
        XCTAssertNil(room.resolve(nil, isResting: false))
        XCTAssertEqual(room.resolve(.infinity, isResting: false), .infinity)
        XCTAssertEqual(room.resolve(40, isResting: false), 300, "infinity is a question and not room")
        XCTAssertEqual(room.resolve(200, isResting: true), 200, "at rest it takes what it is offered")
        XCTAssertEqual(room.resolve(150, isResting: false), 200)
    }

    /// The height the text ends up with once it has been placed, which measuring alone does not show.
    private func placedHeight(of view: some View) -> CGFloat {
        var placed: CGFloat = 0
        let host = NSHostingView(rootView: view.onPreferenceChange(Height.self) { placed = $0 })
        host.frame = CGRect(x: 0, y: 0, width: 400, height: 400)
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        XCTAssertGreaterThan(placed, 0)
        return placed
    }

    /// Measures a view with the room there is, and places it with the size it answered.
    private struct AnswersOnce: Layout {
        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            subviews[0].sizeThatFits(proposal)
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            let size = subviews[0].sizeThatFits(ProposedViewSize(width: 400, height: 400))
            subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(size))
        }
    }

    private struct ReportsHeight: View {
        let text: String
        var body: some View {
            Text(verbatim: text).background {
                GeometryReader { Color.clear.preference(key: Height.self, value: $0.size.height) }
            }
        }
    }

    private struct Height: PreferenceKey {
        static let defaultValue: CGFloat = 0
        static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
    }
}
