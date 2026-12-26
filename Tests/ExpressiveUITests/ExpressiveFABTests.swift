import SwiftUI
import XCTest
@testable import ExpressiveUI

@MainActor
final class ExpressiveFABTests: XCTestCase {
    private let colors = ExpressiveColors.baselineLight

    // MARK: - Sizes

    /// Read off the reference app: 40, 56, 80 and 96 on a side.
    func testEachSizeMeasuresWhatComposeDraws() {
        let sizes: [(ExpressiveFABSize, CGFloat, CGFloat)] = [
            (.small, 40, 24), (.baseline, 56, 24), (.medium, 80, 28), (.large, 96, 36),
        ]
        for (size, container, icon) in sizes {
            XCTAssertEqual(size.container, container)
            XCTAssertEqual(size.icon, icon)
            let expected = max(container, 48)
            XCTAssertEqual(fabSize(of: button.buttonStyle(.expressiveFAB(size))), CGSize(width: expected, height: expected))
        }
    }

    /// In a column that is too short a FAB keeps its size, and the column has to give elsewhere.
    func testAFABDoesNotReportLessThanItsSize() {
        let fab = button.buttonStyle(.expressiveFAB(.large))
        XCTAssertEqual(fabSize(of: fab, in: CGSize(width: 90, height: 60)), CGSize(width: 96, height: 96))
    }

    /// `defaultMinSize`: the square is the least there is. Compose lets a text have more.
    func testATextMakesAFABLarger() {
        let word = Button("Add a photo or a film") {}.buttonStyle(.expressiveFAB)
        XCTAssertGreaterThan(fabSize(of: word).width, 100)
        XCTAssertEqual(fabSize(of: word).height, 56)
        let narrow = fabSize(of: word, in: CGSize(width: 80, height: 1000))
        XCTAssertLessThanOrEqual(narrow.width, 80)
        XCTAssertGreaterThan(narrow.height, 56)
        XCTAssertEqual(fabSize(of: Button("+") {}.buttonStyle(.expressiveFAB)), CGSize(width: 56, height: 56))
    }

    func testAnImageThatFillsItsSpaceAndNoImageAtAll() {
        let picture = Button {} label: { Image(systemName: "photo").resizable() }.buttonStyle(.expressiveFAB(.medium))
        XCTAssertEqual(fabSize(of: picture), CGSize(width: 80, height: 80))
        let nothing = Button {} label: { EmptyView() }.buttonStyle(.expressiveFAB)
        XCTAssertEqual(fabSize(of: nothing), CGSize(width: 56, height: 56))
    }

    func testTheMinimumSizeCanBeTurnedOff() {
        let fab = button.buttonStyle(.expressiveFAB(.small)).expressiveMinimumInteractiveSize(0)
        XCTAssertEqual(fabSize(of: fab), CGSize(width: 40, height: 40))
    }

    func testCornersComeOutOfTheScale() {
        var scale = ExpressiveCornerScale()
        XCTAssertEqual(ExpressiveFABSize.allCases.map { $0.corner(in: scale).points }, [12, 16, 20, 28])
        scale.large = .points(4)
        XCTAssertEqual(ExpressiveFABSize.baseline.corner(in: scale).points, 4)
    }

    // MARK: - Colours

    func testTheContentFollowsTheContainer() {
        let pairs: [(ExpressiveFABColor, Color, Color)] = [
            (.primaryContainer, colors.primaryContainer, colors.onPrimaryContainer),
            (.secondaryContainer, colors.secondaryContainer, colors.onSecondaryContainer),
            (.tertiaryContainer, colors.tertiaryContainer, colors.onTertiaryContainer),
            (.primary, colors.primary, colors.onPrimary),
            (.secondary, colors.secondary, colors.onSecondary),
            (.tertiary, colors.tertiary, colors.onTertiary),
            (.surface, colors.surface, colors.onSurface),
        ]
        for (color, container, content) in pairs {
            XCTAssertEqual(color.containerColor(in: colors), container)
            XCTAssertEqual(color.contentColor(in: colors), content)
        }
    }

    func testColoursOfYourOwn() {
        let named = ExpressiveFABColor.role(\.surfaceContainerHigh, content: \.primary)
        XCTAssertEqual(named.contentColor(in: colors), colors.primary)
        XCTAssertEqual(ExpressiveFABColor(container: .orange, content: .black).contentColor(in: colors), .black)
        XCTAssertNil(ExpressiveFABColor(container: .orange).contentColor(in: colors), "it is the surroundings' to say")
        XCTAssertEqual(ExpressiveFABColor(container: colors.primary).contentColor(in: colors), colors.onPrimary)
    }

    /// `surfaceColorAtElevation`: 6dp is 4.5 ln 7 + 2, which is 10.76 percent.
    func testOnlySurfaceIsTinted() {
        XCTAssertEqual(ExpressiveFABColor.surface.tint(at: .level3, in: colors), 0.1076, accuracy: 0.0001)
        XCTAssertEqual(ExpressiveFABColor.surface.tint(at: .level0, in: colors), 0)
        XCTAssertEqual(ExpressiveFABColor.primaryContainer.tint(at: .level3, in: colors), 0)
    }

    // MARK: - Elevation

    func testTheElevationsComposeNames() {
        let states: [ExpressiveInteraction?] = [nil, .press, .focus, .hover]
        func levels(_ elevation: ExpressiveStateElevation) -> [ExpressiveElevation] {
            states.map { elevation.level(for: $0, isEnabled: true) }
        }
        XCTAssertEqual(levels(.fab), [.level3, .level3, .level3, .level4])
        XCTAssertEqual(levels(.loweredFAB), [.level1, .level1, .level1, .level2])
        XCTAssertEqual(levels(.flatFAB), [.level0, .level0, .level0, .level0])
    }

    func testADisabledFABCastsNoShadow() {
        for elevation in [ExpressiveStateElevation.fab, .loweredFAB, .flatFAB] {
            XCTAssertEqual(elevation.level(for: nil, isEnabled: false), .level0)
        }
    }

    // MARK: - Showing and hiding

    func testAHiddenFABTakesNoSpace() {
        let fab = button.buttonStyle(.expressiveFAB)
        XCTAssertEqual(fabSize(of: fab.expressiveFABVisibility(true)), CGSize(width: 56, height: 56))
        XCTAssertEqual(fabSize(of: fab.expressiveFABVisibility(false)), .zero)
    }

    /// Looks at a picture, because whether SwiftUI mirrors an anchor cannot be told from the anchor.
    func testItShrinksToTheTrailingCornerInBothDirections() throws {
        for (direction, trailing, leading) in [(LayoutDirection.leftToRight, 35, 5), (.rightToLeft, 5, 35)] {
            let square = Color.black.frame(width: 40, height: 40)
                .scaleEffect(0.5, anchor: Alignment.bottomTrailing.unitPoint)
                .environment(\.layoutDirection, direction)
            let renderer = ImageRenderer(content: square)
            renderer.scale = 1
            let picture = NSBitmapImageRep(cgImage: try XCTUnwrap(renderer.cgImage))
            XCTAssertEqual(picture.colorAt(x: trailing, y: 35)?.alphaComponent, 1)
            XCTAssertEqual(picture.colorAt(x: leading, y: 35)?.alphaComponent, 0)
        }
    }

    // MARK: - The toggle

    func testTheToggleClosesDownToTheSameButtonFromEverySize() {
        for size in ExpressiveFABSize.allCases {
            let off = ExpressiveToggleFABGeometry(size: size, progress: 0)
            XCTAssertEqual(off.container, size.container)
            XCTAssertEqual(off.icon, size.icon)
            let on = ExpressiveToggleFABGeometry(size: size, progress: 1)
            XCTAssertEqual([on.container, on.corner, on.icon], [56, 28, 20])
        }
    }

    func testTheToggleGoesPastItsEnd() {
        let past = ExpressiveToggleFABGeometry(size: .large, progress: 1.1)
        XCTAssertEqual(past.container, 52, accuracy: 0.001)
        XCTAssertEqual(past.icon, 18.4, accuracy: 0.001)
    }

    func testTheToggleKeepsTheSpaceItStartedWith() {
        for isOn in [false, true] {
            for size in ExpressiveFABSize.allCases {
                let toggle = ExpressiveToggleFAB(isOn: .constant(isOn), size: size)
                XCTAssertEqual(fabSize(of: toggle), CGSize(width: size.container, height: size.container))
            }
        }
    }

    /// Only the small one closes to something larger than itself, and has no corner to close into.
    func testOnlyASmallToggleOutgrowsItsSpace() {
        XCTAssertEqual(ExpressiveFABSize.allCases.map { ExpressiveToggleFABGeometry.overhang(for: $0) }, [8, 0, 0, 0])
    }

    private var button: some View { Button("Add", systemImage: "plus") {} }
}

/// What a view asks for when it is offered `size`.
@MainActor
func fabSize(of view: some View, in size: CGSize = CGSize(width: 1000, height: 1000)) -> CGSize {
    NSHostingController(rootView: view).sizeThatFits(in: size)
}
