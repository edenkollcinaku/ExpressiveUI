import SwiftUI
import XCTest

@testable import ExpressiveUI

final class ExpressiveWindowSizeClassTests: XCTestCase {
    func testAClassBeginsAtItsLowerBound() {
        let widths: [(CGFloat, ExpressiveWindowSizeClass.Width)] = [
            (0, .compact), (599.9, .compact), (600, .medium), (839.9, .medium), (840, .expanded),
            (1199.9, .expanded), (1200, .large), (1599.9, .large), (1600, .extraLarge), (5000, .extraLarge),
        ]
        for (width, expected) in widths {
            XCTAssertEqual(ExpressiveWindowSizeClass.Width(width), expected, "\(width)")
        }
        let heights: [(CGFloat, ExpressiveWindowSizeClass.Height)] = [
            (0, .compact), (479.9, .compact), (480, .medium), (899.9, .medium), (900, .expanded), (5000, .expanded),
        ]
        for (height, expected) in heights {
            XCTAssertEqual(ExpressiveWindowSizeClass.Height(height), expected, "\(height)")
        }
    }

    func testASizeThatIsNoneIsCompact() {
        for size in [-1, CGFloat.nan, -CGFloat.infinity] {
            XCTAssertEqual(
                ExpressiveWindowSizeClass(CGSize(width: size, height: size)),
                ExpressiveWindowSizeClass(width: .compact, height: .compact)
            )
        }
        XCTAssertEqual(ExpressiveWindowSizeClass.Width(.infinity), .extraLarge)
    }

    func testClassesHaveAnOrder() {
        XCTAssertEqual(ExpressiveWindowSizeClass.Width.allCases.sorted(), ExpressiveWindowSizeClass.Width.allCases)
        XCTAssertLessThan(ExpressiveWindowSizeClass.Height.compact, .expanded)
    }
}

#if os(macOS)
@MainActor
final class ExpressiveWindowReaderTests: XCTestCase {
    private final class Log {
        var classes: [ExpressiveWindowSizeClass] = []
        var appearances = 0
    }

    private struct Page: View {
        @Environment(\.expressiveWindowSizeClass) private var window
        let log: Log

        var body: some View {
            let _ = log.classes.append(window)
            Color.clear.onAppear { log.appearances += 1 }
        }
    }

    func testItFollowsAWindowWithoutRebuildingThePage() {
        let log = Log()
        let window = offscreenWindow(Page(log: log).expressiveWindowSizeClass(), size: CGSize(width: 500, height: 950))
        defer { window.close() }
        XCTAssertEqual(log.classes.last, ExpressiveWindowSizeClass(width: .compact, height: .expanded))

        window.setContentSize(CGSize(width: 1210, height: 500))
        settle(0.1)
        XCTAssertEqual(log.classes.last, ExpressiveWindowSizeClass(width: .large, height: .medium))
        XCTAssertEqual(log.appearances, 1)
    }

    func testTheOutermostOneCounts() {
        let log = Log()
        let page = HStack(spacing: 0) {
            Color.clear.frame(width: 100)
            Page(log: log).expressiveWindowSizeClass()
        }
        offscreenWindow(page.expressiveWindowSizeClass(), size: CGSize(width: 900, height: 500)).close()
        XCTAssertEqual(log.classes.last?.width, .expanded)

        offscreenWindow(page, size: CGSize(width: 900, height: 500)).close()
        XCTAssertEqual(log.classes.last?.width, .medium)
    }

    func testAPhoneIsWhatItIsUntilSomethingMeasures() {
        let log = Log()
        offscreenWindow(Page(log: log), size: CGSize(width: 1500, height: 1000)).close()
        XCTAssertEqual(log.classes.last, ExpressiveWindowSizeClass(width: .compact, height: .medium))
    }
}
#endif
