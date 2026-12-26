#if os(macOS)
import SwiftUI
import XCTest
@testable import ExpressiveUI

/// Destinations whose labels have the width they have on Android, so that the frames can be compared
/// with the ones measured there.
struct MeasuredDestinations: View {
    let log: FrameLog
    var labels: [CGFloat?] = [34, 40, 48]
    var labelHeight: CGFloat = 16
    var selected = 0

    var body: some View {
        ForEach(labels.indices, id: \.self) { index in
            item(index).logFrame("item\(index)", to: log)
        }
    }

    @ViewBuilder private func item(_ index: Int) -> some View {
        let icon = Color.clear.logFrame("icon\(index)", to: log)
        if let width = labels[index] {
            ExpressiveNavigationItem(isSelected: index == selected) {} label: {
                Color.clear.frame(minWidth: 0, idealWidth: width, maxWidth: width)
                    .frame(height: labelHeight)
                    .logFrame("label\(index)", to: log)
            } icon: { icon }
        } else {
            ExpressiveNavigationItem(isSelected: index == selected, action: {}, icon: { icon })
        }
    }
}

@MainActor
final class ExpressiveNavigationBarTests: XCTestCase {
    private typealias Geometry = ExpressiveNavigationItemGeometry
    private let icon = CGSize(width: 24, height: 24)
    private let label = CGSize(width: 40, height: 16)

    private func bar(
        in width: CGFloat = 402, direction: LayoutDirection = .leftToRight, alwaysShowLabel: Bool = true,
        labels: [CGFloat?] = [34, 40, 48], labelHeight: CGFloat = 16
    ) -> FrameLog {
        layOut(in: CGSize(width: width, height: 300), direction: direction) { log in
            VStack(spacing: 0) {
                ExpressiveNavigationBar(alwaysShowLabel: alwaysShowLabel) {
                    MeasuredDestinations(log: log, labels: labels, labelHeight: labelHeight)
                }
                .logFrame("bar", to: log)
                Spacer(minLength: 0)
            }
        }
    }

    // MARK: Layout

    /// What `uiautomator` reports of the same bar on a phone 402dp wide.
    func testTheBarOnAPhone() {
        let log = bar()
        XCTAssertEqual(log["bar"], CGRect(x: 0, y: 0, width: 402, height: 80))
        for (index, x) in [0, 136.667, 273.333].enumerated() {
            XCTAssertEqual(log["item\(index)"].minX, x, accuracy: 0.4)
            XCTAssertEqual(log["item\(index)"].width, 128.667, accuracy: 0.4)
            XCTAssertEqual(log["item\(index)"].height, 80, "the whole item is there to be tapped")
            XCTAssertEqual(log["icon\(index)"].minY, 16)
            XCTAssertEqual(log["icon\(index)"].midX, log["item\(index)"].midX, accuracy: 0.4)
            XCTAssertEqual(log["label\(index)"].minY, 48)
            XCTAssertEqual(log["label\(index)"].midX, log["item\(index)"].midX, accuracy: 0.4)
        }
    }

    func testTheFirstDestinationIsOnTheRightInARightToLeftLayout() {
        let log = bar(direction: .rightToLeft)
        XCTAssertEqual(log["item0"].maxX, 402, accuracy: 0.4)
        XCTAssertEqual(log["item2"].minX, 0, accuracy: 0.4)
    }

    /// `defaultMinSize(minHeight = 80)`: text that needs more makes the bar higher, and the item with
    /// the shorter label stays in the middle of it.
    func testALargerLabelMakesTheBarHigher() {
        let log = bar(labelHeight: 48)
        // 4 above and below the icon and the label, 4 to the pill's edge and 4 to the label.
        XCTAssertEqual(log["bar"].height, 88)
        XCTAssertEqual(log["icon0"].minY, 4)
        XCTAssertEqual(log["label0"].minY, 36)
    }

    func testAnItemWithoutALabelIsCentred() {
        let log = bar(labels: [nil, 40, nil])
        XCTAssertEqual(log["bar"].height, 80)
        XCTAssertEqual(log["icon0"].minY, 28)
        XCTAssertEqual(log["icon1"].minY, 16)
    }

    /// Compose has the icon in a `Box`: two views in the slot lie on each other, and none still take the
    /// room of one.
    func testWhateverIsInTheIconSlotIsOneIcon() {
        func bar<Icon: View>(@ViewBuilder _ icon: @escaping (FrameLog) -> Icon) -> FrameLog {
            layOut(in: CGSize(width: 402, height: 80)) { log in
                ExpressiveNavigationBar {
                    ExpressiveNavigationItem(isSelected: true) {} label: {
                        Color.clear.frame(width: 40, height: 16).logFrame("label", to: log)
                    } icon: { icon(log) }
                }
            }
        }
        let two = bar { log in
            Color.clear.logFrame("first", to: log)
            Color.clear.logFrame("second", to: log)
        }
        XCTAssertEqual(two["first"].minY, 16)
        XCTAssertEqual(two["second"], two["first"])
        XCTAssertEqual(two["label"].minY, 48)
        XCTAssertEqual(bar { _ in if two.frames.isEmpty { Color.clear } }["label"].minY, 48)
    }

    func testABarWithOneItemAndABarWithNone() {
        XCTAssertEqual(bar(labels: [40])["item0"].width, 402)
        XCTAssertEqual(bar(labels: [])["bar"], CGRect(x: 0, y: 0, width: 402, height: 80))
    }

    /// With `alwaysShowLabel` off, the icon of an item that is not selected waits in the middle.
    func testAnIconWithoutItsLabelWaitsInTheMiddle() {
        let log = bar(alwaysShowLabel: false)
        XCTAssertEqual(log["icon0"].minY, 16)
        XCTAssertEqual(log["icon1"].minY, 28)
    }

    // MARK: Item

    private func baseline(
        _ selection: CGFloat, alwaysShowsLabel: Bool = true, label: CGSize? = CGSize(width: 40, height: 16)
    ) -> Geometry {
        .baseline(
            icon: icon, label: label, width: 128, minWidth: 0, minHeight: 80, circlesUnlabelledIcon: false,
            alwaysShowsLabel: alwaysShowsLabel, selection: selection
        )
    }

    func testThePillGrowsFromItsMiddleAndTheStateLayerDoesNot() {
        XCTAssertEqual(baseline(1).indicator, CGRect(x: 36, y: 12, width: 56, height: 32))
        XCTAssertEqual(baseline(0.5).indicator, CGRect(x: 50, y: 12, width: 28, height: 32))
        XCTAssertEqual(baseline(1.1).indicator.width, 61.6, accuracy: 0.001)
        XCTAssertEqual(baseline(-0.1).indicator.width, 0, "the spring undershoots and a width cannot")
        for selection in [0, 0.5, 1] {
            XCTAssertEqual(baseline(selection).stateLayer, CGRect(x: 36, y: 12, width: 56, height: 32))
        }
    }

    func testTheIconRisesAsItsLabelComes() {
        XCTAssertEqual(baseline(0, alwaysShowsLabel: false).icon.y, 28)
        XCTAssertEqual(baseline(0.5, alwaysShowsLabel: false).icon.y, 22)
        XCTAssertEqual(baseline(1, alwaysShowsLabel: false).icon.y, 16)
        XCTAssertEqual(baseline(0.5, alwaysShowsLabel: false).label?.y, 54)
        XCTAssertEqual(baseline(0.5, alwaysShowsLabel: false).stateLayer.minY, 18)
        // The size is the same all along.
        XCTAssertEqual(baseline(0.5, alwaysShowsLabel: false).size, baseline(1).size)
    }

    // MARK: Colours

    /// `NavigationBarTokens`, and a label on the bar in another colour than one on the pill.
    func testColours() {
        let theme = ExpressiveColors.baselineLight, colors = ExpressiveNavigationItemColors()
        XCTAssertEqual(colors.icon(isSelected: true, isEnabled: true, theme: theme), theme.onSecondaryContainer)
        XCTAssertEqual(colors.icon(isSelected: false, isEnabled: true, theme: theme), theme.onSurfaceVariant)
        XCTAssertEqual(colors.indicator(theme: theme), theme.secondaryContainer)
        XCTAssertEqual(
            colors.text(isSelected: true, isEnabled: true, isBesideIcon: false, theme: theme), theme.secondary
        )
        XCTAssertEqual(
            colors.text(isSelected: true, isEnabled: true, isBesideIcon: true, theme: theme), theme.onSecondaryContainer
        )
        XCTAssertEqual(
            colors.text(isSelected: false, isEnabled: true, isBesideIcon: true, theme: theme), theme.onSurfaceVariant
        )
        // A disabled item is faded whether or not it is the selected one.
        for isSelected in [true, false] {
            XCTAssertEqual(
                colors.icon(isSelected: isSelected, isEnabled: false, theme: theme), theme.onSurfaceVariant.opacity(0.38)
            )
            XCTAssertEqual(
                colors.text(isSelected: isSelected, isEnabled: false, isBesideIcon: false, theme: theme),
                theme.onSurfaceVariant.opacity(0.38)
            )
        }
    }

    func testADisabledItemFadesItsOwnUnselectedColour() {
        let colors = ExpressiveNavigationItemColors(unselectedIcon: .red, disabledText: .blue)
        XCTAssertEqual(colors.icon(isSelected: false, isEnabled: false, theme: .baselineLight), Color.red.opacity(0.38))
        XCTAssertEqual(colors.text(isSelected: false, isEnabled: false, isBesideIcon: false, theme: .baselineLight), .blue)
    }

    // MARK: Use

    private struct Probe: View {
        @State var selection = 0
        let onSelect: (Int) -> Void
        let onReselect: (Int) -> Void

        var body: some View {
            ExpressiveNavigationBar(
                selection: Binding(get: { selection }, set: { selection = $0; onSelect($0) }),
                items: [
                    .init(value: 0, systemImage: "house", label: "Home"),
                    .init(value: 1, systemImage: "heart", accessibilityLabel: "Likes"),
                    .init(value: 2, systemImage: "star", label: "Settings", isEnabled: false)
                ],
                onReselect: onReselect
            )
        }
    }

    func testATapSelectsAndASecondOneSaysSo() {
        var selected: [Int] = [], reselected: [Int] = []
        let probe = Probe(onSelect: { selected.append($0) }, onReselect: { reselected.append($0) })
        XCTAssertTrue(pressWithVoiceOver("Likes", in: probe))
        XCTAssertEqual(selected, [1])
        XCTAssertEqual(reselected, [])
        XCTAssertTrue(pressWithVoiceOver("Home", in: probe))
        XCTAssertEqual(reselected, [0])
        XCTAssertFalse(pressWithVoiceOver("Settings", in: probe))
    }

    func testWhatABadgeSays() {
        XCTAssertNil(ExpressiveNavigationBadge.dot().spoken)
        XCTAssertNotNil(ExpressiveNavigationBadge.dot(accessibilityLabel: "New").spoken)
        XCTAssertNotNil(ExpressiveNavigationBadge.count(3).spoken)
        XCTAssertNil(ExpressiveNavigationBadge.count(0, accessibilityLabel: "None").spoken, "there is no badge")
    }

    /// The one initialiser there was before the others.
    func testTheFirstInitialiserStillCompiles() {
        _ = ExpressiveNavigationBar(
            selection: .constant(1),
            items: [ExpressiveNavigationBarItem(value: 1, systemImage: "house", selectedSystemImage: nil, label: "Home")],
            alwaysShowLabel: false
        )
    }
}
#endif
