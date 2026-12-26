import SwiftUI
import XCTest
@testable import ExpressiveUI

/// The arithmetic of a text field, against `TextFieldMeasurePolicy`, `OutlinedTextFieldMeasurePolicy`
/// and boxes measured on a phone.
final class ExpressiveTextFieldGeometryTests: XCTestCase {
    private typealias Geometry = ExpressiveTextFieldGeometry

    /// Compose's `bodyLarge` and `bodySmall` lines, with a label 40 wide.
    private func sizes(
        progress: CGFloat = 1, lines: CGFloat = 1, hasLabel: Bool = true
    ) -> Geometry.Sizes {
        var sizes = Geometry.Sizes()
        sizes.field = CGSize(width: 338, height: 24 * lines)
        if hasLabel { sizes.label = CGSize(width: 40, height: 24 - 8 * progress) }
        return sizes
    }

    private func geometry(
        _ label: Geometry.Label, progress: CGFloat = 1, isSingleLine: Bool = true, hasLabel: Bool = true
    ) -> Geometry {
        var geometry = Geometry()
        geometry.label = label
        geometry.labelProgress = progress
        geometry.isSingleLine = isSingleLine
        geometry.contentPadding = ExpressiveTextFieldMetrics.contentPadding(
            hasLabelInside: label == .inside && hasLabel
        )
        return geometry
    }

    // MARK: Heights

    /// 56 with the label down, up, and at every point between.
    func testAFilledFieldKeepsItsHeightAsTheLabelRises() {
        for progress in stride(from: 0, through: 1, by: 0.1) as StrideThrough<CGFloat> {
            let frames = geometry(.inside, progress: progress).frames(sizes(progress: progress), width: 370)
            XCTAssertEqual(frames.container, CGRect(x: 0, y: 0, width: 370, height: 56), "at \(progress)")
        }
    }

    /// `topPaddingForLabelCutout`: half the small label stands above the border, and is reserved
    /// while the label is still down.
    func testAnOutlinedFieldMakesRoomForTheHalfOfTheLabelOutsideIt() {
        for progress in [0, 0.5, 1] as [CGFloat] {
            let frames = geometry(.cutout, progress: progress).frames(sizes(progress: progress), width: 370)
            XCTAssertEqual(frames.container, CGRect(x: 0, y: 8, width: 370, height: 56), "at \(progress)")
            XCTAssertEqual(frames.size.height, 64)
        }
        let bare = geometry(.cutout, hasLabel: false).frames(sizes(hasLabel: false), width: 370)
        XCTAssertEqual(bare.size.height, 56)
        XCTAssertEqual(bare.container.minY, 0)
    }

    func testSupportingTextGoesUnderTheContainer() {
        var sizes = sizes()
        sizes.supporting = CGSize(width: 90, height: 16)
        let frames = geometry(.inside).frames(sizes, width: 370)
        XCTAssertEqual(frames.container.height, 56)
        XCTAssertEqual(frames.supporting, CGRect(x: 16, y: 60, width: 338, height: 16))
        XCTAssertEqual(frames.size.height, 76)
    }

    func testALabelAboveStandsOnTheContainer() {
        let frames = geometry(.above).frames(sizes(), width: 370)
        XCTAssertEqual(frames.label, CGRect(x: 4, y: 0, width: 40, height: 16))
        XCTAssertEqual(frames.container, CGRect(x: 0, y: 20, width: 370, height: 56))
        XCTAssertEqual(frames.field.minY, 36)
    }

    func testSeveralLinesGrowTheContainer() {
        let filled = geometry(.inside, isSingleLine: false).frames(sizes(lines: 3), width: 370)
        XCTAssertEqual(filled.container.height, 104)
        XCTAssertEqual(filled.field.minY, 24)
        let outlined = geometry(.cutout, isSingleLine: false).frames(sizes(lines: 3), width: 370)
        XCTAssertEqual(outlined.container.height, 104)
        XCTAssertEqual(outlined.field.minY, 8 + 16)
    }

    func testTheMinimumHeightHoldsAShortFieldOpen() {
        var geometry = geometry(.inside, hasLabel: false)
        geometry.contentPadding = EdgeInsets()
        XCTAssertEqual(geometry.frames(sizes(hasLabel: false), width: 370).size.height, 56)
        geometry.minHeight = 40
        let dense = geometry.frames(sizes(hasLabel: false), width: 370)
        XCTAssertEqual(dense.size.height, 40)
        XCTAssertEqual(dense.field.minY, 8)
    }

    /// `heightIn(min = MinTextLineHeight).wrapContentHeight()`: a line of `bodySmall` is in the middle of
    /// the 24 a line has at least, level with a prefix beside it.
    func testSmallTypeIsCentredInTheLeastLine() {
        var small = sizes()
        small.field.height = 16
        small.prefix = CGSize(width: 10, height: 24)
        let frames = geometry(.inside).frames(small, width: 370)
        XCTAssertEqual(frames.container.height, 56)
        XCTAssertEqual(frames.field.midY, frames.prefix?.midY)
        small.label = nil
        XCTAssertEqual(geometry(.inside, hasLabel: false).frames(small, width: 370).field.minY, 20)
        XCTAssertEqual(
            geometry(.cutout, isSingleLine: false, hasLabel: false).frames(small, width: 370).field.minY, 16 + 4
        )
    }

    // MARK: The label

    func testTheLabelGoesFromTheMiddleToTheTop() {
        let down = geometry(.inside, progress: 0).frames(sizes(progress: 0), width: 370)
        XCTAssertEqual(down.label, CGRect(x: 16, y: 16, width: 40, height: 24))
        let up = geometry(.inside).frames(sizes(), width: 370)
        XCTAssertEqual(up.label, CGRect(x: 16, y: 8, width: 40, height: 16))
        XCTAssertEqual(up.field.minY, 24)
    }

    func testTheOutlinedLabelEndsUpAstrideTheBorder() {
        let frames = geometry(.cutout).frames(sizes(), width: 370)
        XCTAssertEqual(frames.label?.midY, frames.container.minY)
        XCTAssertEqual(frames.label?.minX, 16)
    }

    /// The outlined label leaves the text's edge for the border's, past the icon.
    func testTheOutlinedLabelMovesOutFromBehindTheIcon() {
        var sizes = sizes(progress: 0)
        sizes.leading = CGSize(width: 48, height: 48)
        XCTAssertEqual(geometry(.cutout, progress: 0).frames(sizes, width: 370).label?.minX, 52)
        sizes.label?.height = 16
        XCTAssertEqual(geometry(.cutout).frames(sizes, width: 370).label?.minX, 16)
        XCTAssertEqual(geometry(.inside).frames(sizes, width: 370).label?.minX, 52)
    }

    func testALabelCanStartInOnePlaceAndEndInAnother() {
        var geometry = geometry(.inside, progress: 0)
        geometry.expandedAlignment = .center
        geometry.minimizedAlignment = .trailing
        XCTAssertEqual(geometry.frames(sizes(progress: 0), width: 370).label?.midX, 185)
        geometry.labelProgress = 1
        XCTAssertEqual(geometry.frames(sizes(), width: 370).label?.maxX, 354)
    }

    /// A spring goes past 1 before it settles, and the label goes with it.
    func testAnOvershootIsDrawn() throws {
        let settled = geometry(.cutout).frames(sizes(), width: 370)
        let past = geometry(.cutout, progress: 1.1).frames(sizes(), width: 370)
        XCTAssertLessThan(try XCTUnwrap(past.label).minY, try XCTUnwrap(settled.label).minY)
        XCTAssertEqual(past.container.height, 56)
    }

    /// The label shrinks from a line of 24 to one of 16.
    func testTheLabelIsNeverShorterThanItsLine() {
        XCTAssertEqual(geometry(.inside, progress: 0).minLabelHeight, 24)
        XCTAssertEqual(geometry(.inside, progress: 0.5).minLabelHeight, 20)
        XCTAssertEqual(geometry(.inside, progress: 1).minLabelHeight, 16)
    }

    func testTheOutlinedLabelGainsWidthAsItLeavesTheIcons() {
        var sizes = sizes()
        sizes.leading = CGSize(width: 48, height: 48)
        sizes.trailing = CGSize(width: 48, height: 48)
        XCTAssertEqual(geometry(.cutout, progress: 0).labelWidth(sizes, width: 370), 370 - 96 - 32)
        XCTAssertEqual(geometry(.cutout, progress: 1).labelWidth(sizes, width: 370), 370 - 32)
        XCTAssertEqual(geometry(.inside, progress: 1).labelWidth(sizes, width: 370), 370 - 96 - 8)
        XCTAssertEqual(geometry(.above, progress: 1).labelWidth(sizes, width: 370), 370 - 8)
    }

    // MARK: Icons and affixes

    /// An icon's own margin is taken off the content padding, so the text is at 52 and not 64.
    func testIconsHaveSlotsOf48AtTheEdges() {
        var sizes = sizes()
        sizes.leading = CGSize(width: 48, height: 48)
        sizes.trailing = CGSize(width: 48, height: 48)
        let frames = geometry(.inside).frames(sizes, width: 370)
        XCTAssertEqual(frames.leading, CGRect(x: 0, y: 4, width: 48, height: 48))
        XCTAssertEqual(frames.trailing, CGRect(x: 322, y: 4, width: 48, height: 48))
        XCTAssertEqual(frames.field.minX, 52)
        XCTAssertEqual(frames.field.maxX, 318)
    }

    func testAffixesHugTheText() {
        var sizes = sizes()
        sizes.prefix = CGSize(width: 10, height: 24)
        sizes.suffix = CGSize(width: 22, height: 24)
        let frames = geometry(.inside).frames(sizes, width: 370)
        XCTAssertEqual(frames.prefix?.minX, 16)
        XCTAssertEqual(frames.field.minX, 28)
        XCTAssertEqual(frames.field.maxX, 330)
        XCTAssertEqual(frames.suffix?.maxX, 354)
        XCTAssertEqual(frames.prefix?.minY, frames.field.minY)
    }

    /// Each is offered what those before it have left.
    func testAffixesAreHeldToTheRoomThereIs() {
        var sizes = sizes()
        XCTAssertEqual(geometry(.inside).prefixRoom(sizes, width: 200), 200 - 16 - 2)
        sizes.leading = CGSize(width: 48, height: 48)
        XCTAssertEqual(geometry(.inside).prefixRoom(sizes, width: 200), 200 - 48 - 4 - 2)
        sizes.prefix = CGSize(width: 100, height: 24)
        XCTAssertEqual(geometry(.inside).suffixRoom(sizes, width: 200), 200 - 48 - 4 - 100 - 2 - 2 - 16)
        XCTAssertEqual(geometry(.inside).suffixRoom(sizes, width: 40), 0)
        XCTAssertEqual(geometry(.inside).prefixRoom(sizes, width: 40), 0)
    }

    /// Compose does not compose an affix that has faded out, so an expanded label has its width and
    /// a tall one does not hold the field open.
    func testAnUnseenPrefixTakesNoRoom() {
        var sizes = sizes(progress: 0)
        sizes.prefix = CGSize(width: 100, height: 24)
        var geometry = geometry(.inside, progress: 0)
        XCTAssertEqual(geometry.labelWidth(sizes, width: 370), 338 - 118)
        sizes.prefix?.height = 60
        sizes.field.width = 300
        XCTAssertEqual(geometry.frames(sizes, width: 370).container.height, 92)
        XCTAssertEqual(geometry.idealWidth(sizes), 118 + 300 + 16)
        geometry.showsAffixes = false
        XCTAssertEqual(geometry.labelWidth(sizes, width: 370), 338)
        XCTAssertEqual(geometry.frames(sizes, width: 370).container.height, 56)
        XCTAssertEqual(geometry.idealWidth(sizes), 332)
    }

    func testAnUnseenPlaceholderDoesNotHoldTheFieldOpen() {
        var sizes = sizes(progress: 0)
        sizes.placeholder = CGSize(width: 338, height: 72)
        var geometry = geometry(.inside, progress: 0)
        geometry.showsPlaceholder = false
        XCTAssertEqual(geometry.frames(sizes, width: 370).size.height, 56)
        geometry.showsPlaceholder = true
        geometry.labelProgress = 1
        sizes.label?.height = 16
        XCTAssertEqual(geometry.frames(sizes, width: 370).size.height, 104)
    }

    // MARK: Width

    func testLeftToItselfAFieldIs280OrItsContent() {
        var sizes = sizes()
        sizes.field.width = 80
        XCTAssertEqual(geometry(.inside).idealWidth(sizes), 280)
        sizes.field.width = 300
        XCTAssertEqual(geometry(.inside).idealWidth(sizes), 332)
        sizes.leading = CGSize(width: 48, height: 48)
        XCTAssertEqual(geometry(.inside).idealWidth(sizes), 48 + 4 + 300 + 16)
        sizes.prefix = CGSize(width: 10, height: 24)
        XCTAssertEqual(geometry(.inside).idealWidth(sizes), 48 + 4 + 12 + 300 + 16)
    }

    func testAFieldWithNoWidthHasNoNegativeParts() {
        var sizes = sizes()
        sizes.leading = CGSize(width: 48, height: 48)
        sizes.supporting = CGSize(width: 0, height: 16)
        for label in [Geometry.Label.inside, .cutout, .above] {
            let geometry = geometry(label)
            XCTAssertGreaterThanOrEqual(geometry.labelWidth(sizes, width: 0), 0)
            let frames = geometry.frames(sizes, width: 0)
            XCTAssertEqual(frames.field.width, 0)
            XCTAssertEqual(frames.supporting?.width, 0)
        }
    }

    // MARK: The gap in the border

    func testTheGapIsTheLabelAndFourEitherSide() {
        XCTAssertEqual(
            geometry(.cutout).cutout(labelSize: CGSize(width: 40, height: 16), containerWidth: 370),
            CGRect(x: 12, y: -8, width: 48, height: 16)
        )
    }

    /// It grows from the label's edge, and there is none until the label moves.
    func testTheGapOpensWithTheLabel() {
        let label = CGSize(width: 40, height: 20)
        XCTAssertNil(geometry(.cutout, progress: 0).cutout(labelSize: label, containerWidth: 370))
        XCTAssertNil(geometry(.cutout, progress: -0.1).cutout(labelSize: label, containerWidth: 370))
        let half = geometry(.cutout, progress: 0.5).cutout(labelSize: label, containerWidth: 370)
        XCTAssertEqual(half, CGRect(x: 12, y: -5, width: 28, height: 10))
    }

    func testTheGapFollowsTheLabelsAlignment() {
        var geometry = geometry(.cutout)
        geometry.minimizedAlignment = .center
        let centred = geometry.cutout(labelSize: CGSize(width: 40, height: 16), containerWidth: 370)
        XCTAssertEqual(centred?.midX, 185)
        geometry.minimizedAlignment = .trailing
        let trailing = geometry.cutout(labelSize: CGSize(width: 40, height: 16), containerWidth: 370)
        XCTAssertEqual(trailing?.maxX, 358)
    }

    func testTheGapStopsAtTheContainersEdge() {
        let gap = geometry(.cutout).cutout(labelSize: CGSize(width: 90, height: 16), containerWidth: 100)
        XCTAssertEqual(gap, CGRect(x: 12, y: -8, width: 88, height: 16))
    }

    func testOnlyALabelInTheBorderCutsIt() {
        XCTAssertNil(geometry(.inside).cutout(labelSize: CGSize(width: 40, height: 16), containerWidth: 370))
        XCTAssertNil(geometry(.cutout).cutout(labelSize: .zero, containerWidth: 370))
    }
}

/// What a text field does as it is focused, filled and emptied.
final class ExpressiveTextFieldPhaseTests: XCTestCase {
    private func targets(focused: Bool, empty: Bool, expands: Bool = true) -> ExpressiveTextFieldTargets {
        ExpressiveTextFieldTargets(
            phase: ExpressiveTextFieldPhase(isFocused: focused, isEmpty: empty), expandsLabel: expands
        )
    }

    func testTheLabelIsDownOnlyInAnEmptyFieldAtRest() {
        XCTAssertEqual(targets(focused: false, empty: true).labelProgress, 0)
        XCTAssertEqual(targets(focused: true, empty: true).labelProgress, 1)
        XCTAssertEqual(targets(focused: true, empty: false).labelProgress, 1)
        XCTAssertEqual(targets(focused: false, empty: false).labelProgress, 1)
    }

    func testTheLabelCoversThePlaceholderAndTheAffixes() {
        let resting = targets(focused: false, empty: true)
        XCTAssertEqual(resting.placeholderOpacity, 0)
        XCTAssertEqual(resting.affixOpacity, 0)
        let focused = targets(focused: true, empty: true)
        XCTAssertEqual(focused.placeholderOpacity, 1)
        XCTAssertEqual(focused.affixOpacity, 1)
        let filled = targets(focused: false, empty: false)
        XCTAssertEqual(filled.placeholderOpacity, 0)
        XCTAssertEqual(filled.affixOpacity, 1)
    }

    func testWithoutALabelToMoveEverythingIsSeenAtRest() {
        let resting = targets(focused: false, empty: true, expands: false)
        XCTAssertEqual(resting.labelProgress, 1)
        XCTAssertEqual(resting.placeholderOpacity, 1)
        XCTAssertEqual(resting.affixOpacity, 1)
    }

    func testTheIndicatorIsThickOnlyInAFocusedFieldThatIsEnabled() {
        XCTAssertEqual(targets(focused: true, empty: true).indicatorThickness, 2)
        XCTAssertEqual(targets(focused: false, empty: false).indicatorThickness, 1)
        let disabled = ExpressiveTextFieldTargets(phase: .focused, expandsLabel: true, isEnabled: false)
        XCTAssertEqual(disabled.indicatorThickness, 1)
    }

    func testThePlaceholderComesSlowlyAndGoesFast() {
        XCTAssertTrue(ExpressiveTextFieldPhase.focused.revealsPlaceholderSlowly(from: .unfocusedEmpty))
        XCTAssertTrue(ExpressiveTextFieldPhase.unfocusedEmpty.revealsPlaceholderSlowly(from: .unfocusedNotEmpty))
        XCTAssertFalse(ExpressiveTextFieldPhase.unfocusedEmpty.revealsPlaceholderSlowly(from: .focused))
        XCTAssertFalse(ExpressiveTextFieldPhase.unfocusedNotEmpty.revealsPlaceholderSlowly(from: .focused))
    }

    func testDisabledWinsOverErrorAndErrorOverFocus() {
        XCTAssertEqual(ExpressiveTextFieldState(isEnabled: false, isError: true, isFocused: true), .disabled)
        XCTAssertEqual(ExpressiveTextFieldState(isEnabled: true, isError: true, isFocused: true), .error)
        XCTAssertEqual(ExpressiveTextFieldState(isEnabled: true, isError: false, isFocused: true), .focused)
        XCTAssertEqual(ExpressiveTextFieldState(isEnabled: true, isError: false, isFocused: false), .unfocused)
    }

    func testLabelPositions() {
        XCTAssertTrue(ExpressiveTextFieldLabelPosition.inside().expands)
        XCTAssertFalse(ExpressiveTextFieldLabelPosition.cutout(isAlwaysMinimized: true).expands)
        XCTAssertFalse(ExpressiveTextFieldLabelPosition.above().expands)
        XCTAssertEqual(ExpressiveTextFieldAppearance(variant: .filled).resolvedLabelPosition, .inside())
        XCTAssertEqual(ExpressiveTextFieldAppearance(variant: .outlined).resolvedLabelPosition, .cutout())
    }

    func testLineLimits() {
        XCTAssertEqual(ExpressiveTextFieldLineLimits.singleLine.range, 1...1)
        XCTAssertEqual(ExpressiveTextFieldLineLimits.multiLine().range, 1...Int.max)
        XCTAssertEqual(ExpressiveTextFieldLineLimits.multiLine(3...5).range, 3...5)
        XCTAssertEqual(ExpressiveTextFieldLineLimits.multiLine(-1...0).range, 1...1)
    }
}

/// Where the text sits on its line.
final class ExpressiveTextFieldLineTests: XCTestCase {
    private let line = ExpressiveTextFieldLine(ExpressiveTypography().bodyLarge, scale: 1)

    /// A platform field of 21 and one of 22 put their text at the same height.
    func testAFieldIsHungFromItsBaseline() {
        XCTAssertEqual(line.height, 24)
        for reported in [15.33, 16.33, 16.67] as [CGFloat] {
            XCTAssertEqual(line.offset(forBaseline: reported) + reported, line.baseline, accuracy: 0.001)
        }
    }

    /// An empty field of several lines says 0, or nothing sensible.
    func testAFieldWithoutABaselineStartsWhereItsTextWill() {
        XCTAssertEqual(line.offset(forBaseline: 0) + line.ascent, line.baseline, accuracy: 0.001)
        XCTAssertEqual(line.offset(forBaseline: 60), 0)
    }

    /// Three lines on the phone are 67.33 of platform field, which is 72 of ours.
    func testLinesAreCountedFromTheHeight() {
        XCTAssertEqual(line.count(fieldHeight: line.naturalHeight), 1)
        XCTAssertEqual(line.count(fieldHeight: 22), 1)
        XCTAssertEqual(line.count(fieldHeight: 67.33), 3)
        XCTAssertEqual(line.count(fieldHeight: 0), 1)
        XCTAssertEqual(line.count(fieldHeight: .infinity), 1)
    }

    /// What the platform makes of three lines and of one, 68 and 20. A point less and it scrolls.
    func testAFieldIsGivenRoomForItsLastLine() {
        XCTAssertEqual(line.fieldHeight(boxHeight: 72), 48 + line.naturalHeight.rounded(.up))
        XCTAssertEqual(line.fieldHeight(boxHeight: 24), line.naturalHeight.rounded(.up))
        XCTAssertLessThanOrEqual(line.fieldHeight(boxHeight: 72), 72)
        XCTAssertEqual(line.count(fieldHeight: line.fieldHeight(boxHeight: 72)), 3)
    }

    /// `TextStyle.lerp`.
    func testTheLabelsTypeIsInterpolated() {
        let type = ExpressiveTypography()
        let half = ExpressiveTextStyle.interpolate(type.bodyLarge, type.bodySmall, 0.5)
        XCTAssertEqual(half.size, 14)
        XCTAssertEqual(half.lineHeight, 20)
        XCTAssertEqual(ExpressiveTextStyle.interpolate(type.bodyLarge, type.bodySmall, 0).size, 16)
        XCTAssertEqual(ExpressiveTextStyle.interpolate(type.bodyLarge, type.bodySmall, 1).size, 12)
        XCTAssertGreaterThan(ExpressiveTextStyle.interpolate(type.bodyLarge, type.bodySmall, 9).size, 0)
    }
}

final class ExpressiveTextFieldColorsTests: XCTestCase {
    private let scheme = ExpressiveColors.baselineLight

    private func palette(
        _ variant: ExpressiveTextFieldVariant, _ state: ExpressiveTextFieldState,
        _ colors: ExpressiveTextFieldColors = ExpressiveTextFieldColors()
    ) -> ExpressiveTextFieldPalette {
        colors.resolved(for: state, variant: variant, in: scheme)
    }

    /// `FilledTextFieldTokens`.
    func testFilled() {
        for state in ExpressiveTextFieldState.allCases {
            XCTAssertEqual(palette(.filled, state).container, scheme.surfaceContainerHighest)
        }
        XCTAssertEqual(palette(.filled, .unfocused).indicator, scheme.onSurfaceVariant)
        XCTAssertEqual(palette(.filled, .focused).indicator, scheme.primary)
        XCTAssertEqual(palette(.filled, .error).indicator, scheme.error)
        XCTAssertEqual(palette(.filled, .disabled).indicator, scheme.onSurface.opacity(0.38))
    }

    /// `OutlinedTextFieldTokens`.
    func testOutlined() {
        XCTAssertEqual(palette(.outlined, .unfocused).container, .clear)
        XCTAssertEqual(palette(.outlined, .unfocused).indicator, scheme.outline)
        XCTAssertEqual(palette(.outlined, .focused).indicator, scheme.primary)
        XCTAssertEqual(palette(.outlined, .error).indicator, scheme.error)
        XCTAssertEqual(palette(.outlined, .disabled).indicator, scheme.onSurface.opacity(0.12))
    }

    func testAnErrorIsInTheLabelTheTrailingIconAndTheSupportingText() {
        let error = palette(.filled, .error)
        XCTAssertEqual(error.label, scheme.error)
        XCTAssertEqual(error.trailingIcon, scheme.error)
        XCTAssertEqual(error.supportingText, scheme.error)
        XCTAssertEqual(error.leadingIcon, scheme.onSurfaceVariant)
        XCTAssertEqual(error.text, scheme.onSurface)
        XCTAssertEqual(error.prefix, scheme.onSurfaceVariant)
    }

    /// `tonalTextFieldColors` and `tonalOutlinedTextFieldColors`.
    func testTonal() {
        XCTAssertEqual(palette(.filled, .unfocused, .tonal).container, scheme.surfaceContainer)
        XCTAssertEqual(palette(.filled, .error, .tonal).container, scheme.errorContainer)
        XCTAssertEqual(palette(.filled, .disabled, .tonal).container, scheme.surfaceContainer.opacity(0.38))
        for state in ExpressiveTextFieldState.allCases {
            XCTAssertEqual(palette(.filled, state, .tonal).indicator, .clear)
        }
        XCTAssertEqual(palette(.outlined, .unfocused, .tonal).container, scheme.onPrimary)
        XCTAssertEqual(palette(.outlined, .focused, .tonal).indicator, scheme.outlineVariant)
        XCTAssertEqual(palette(.outlined, .error, .tonal).indicator, scheme.error)
        XCTAssertEqual(palette(.filled, .focused, .tonal).label, scheme.onSurfaceVariant)
    }

    func testAnOverrideReplacesOneColourInOneState() {
        var colors = ExpressiveTextFieldColors.tonal
        colors.indicator.focused = .orange
        colors.text.disabled = .green
        XCTAssertEqual(palette(.filled, .focused, colors).indicator, .orange)
        XCTAssertEqual(palette(.filled, .unfocused, colors).indicator, .clear)
        XCTAssertEqual(palette(.filled, .disabled, colors).text, .green)
        XCTAssertEqual(palette(.filled, .focused, colors).container, scheme.surfaceContainer)
    }

    func testTheCaretAsksOnlyAboutTheError() {
        var colors = ExpressiveTextFieldColors()
        XCTAssertEqual(colors.resolvedCursor(isError: false, in: scheme), scheme.primary)
        XCTAssertEqual(colors.resolvedCursor(isError: true, in: scheme), scheme.error)
        colors.cursor = .orange
        colors.errorCursor = .pink
        XCTAssertEqual(colors.resolvedCursor(isError: false, in: scheme), .orange)
        XCTAssertEqual(colors.resolvedCursor(isError: true, in: scheme), .pink)
    }
}

/// The slots, as they are found.
final class ExpressiveTextFieldSlotTests: XCTestCase {
    func testAnEmptySlotIsFoundOut() {
        XCTAssertTrue(expressiveIsEmpty(EmptyView()))
        XCTAssertTrue(expressiveIsEmpty(Text?.none))
        XCTAssertFalse(expressiveIsEmpty(Text?.some(Text(verbatim: "Label"))))
        XCTAssertFalse(expressiveIsEmpty(Color.red))
    }

    func testTheWordsOfASlotAreFound() {
        let text = Text(verbatim: "Label")
        XCTAssertEqual(expressiveText(in: text), text)
        XCTAssertEqual(expressiveText(in: Text?.some(text)), text)
        XCTAssertNil(expressiveText(in: Text?.none))
        XCTAssertNil(expressiveText(in: Color.red))
    }

    /// Writes down what a slot's content is told by the field around it.
    private struct Listener: View {
        final class Heard {
            var color: Color?
            var progress: CGFloat?
        }

        @Environment(\.expressiveContentColor) private var color
        @Environment(\.expressiveTextFieldLabelProgress) private var progress
        let heard: Heard

        var body: some View {
            heard.color = color
            heard.progress = progress
            return Color.clear.frame(width: 24, height: 24)
        }
    }

    /// `LocalContentColor` in the slots. An icon button there is drawn, and ripples, in the slot's
    /// colour for the state the field is in.
    @MainActor
    func testASlotIsToldItsColourAndTheLabelHowFarItHasGot() {
        let scheme = ExpressiveColors.baselineLight
        func hear(isError: Bool, isEmpty: Bool) -> (label: Listener.Heard, leading: Listener.Heard, trailing: Listener.Heard) {
            let label = Listener.Heard(), leading = Listener.Heard(), trailing = Listener.Heard()
            let view = ExpressiveTextFieldDecoration(isEmpty: isEmpty, isFocused: false, isError: isError) {
                Text(verbatim: "Input text")
            } label: {
                Listener(heard: label)
            } leadingIcon: {
                Listener(heard: leading)
            } trailingIcon: {
                Listener(heard: trailing)
            }
            .frame(width: 300)
            .environment(\.expressiveColors, scheme)
            XCTAssertNotNil(ImageRenderer(content: view).cgImage)
            return (label, leading, trailing)
        }
        let error = hear(isError: true, isEmpty: false)
        XCTAssertEqual(error.trailing.color, scheme.error)
        XCTAssertEqual(error.leading.color, scheme.onSurfaceVariant)
        XCTAssertEqual(error.label.color, scheme.error)
        XCTAssertEqual(error.label.progress, 1)
        let empty = hear(isError: false, isEmpty: true)
        XCTAssertEqual(empty.trailing.color, scheme.onSurfaceVariant)
        XCTAssertEqual(empty.label.progress, 0)
    }

    /// The whole view, measured. The platform's own field is not laid out here, only a stand-in.
    @MainActor
    func testADecorationIsLaidOutToMaterialsSizes() throws {
        func height(_ variant: ExpressiveTextFieldVariant, supporting: Text? = nil) throws -> CGFloat {
            let view = ExpressiveTextFieldDecoration(
                appearance: ExpressiveTextFieldAppearance(variant: variant), isEmpty: false, isFocused: false
            ) {
                Text(verbatim: "Input text")
            } label: {
                Text(verbatim: "Label")
            } supportingText: {
                supporting
            }
            .frame(width: 300)
            let image = try XCTUnwrap(ImageRenderer(content: view).cgImage)
            return CGFloat(image.height)
        }
        XCTAssertEqual(try height(.filled), 56)
        XCTAssertEqual(try height(.outlined), 64)
        XCTAssertEqual(try height(.filled, supporting: Text(verbatim: "Help")), 76)
    }

    /// A prefix, an icon slot or a label that is too long for the field stays in it.
    @MainActor
    func testNothingSticksOutOfANarrowField() throws {
        let long = "https://a.very.long.address.example.com"
        let margin = 100
        for width in [60, 200] {
            let view = ExpressiveTextFieldDecoration(isEmpty: false, isFocused: false) {
                Text(verbatim: "")
            } label: {
                Text(verbatim: long)
            } trailingIcon: {
                Text(verbatim: long)
            } prefix: {
                Text(verbatim: long)
            }
            .frame(width: CGFloat(width))
            .padding(.horizontal, CGFloat(margin))
            let image = try XCTUnwrap(ImageRenderer(content: view).cgImage)
            let bitmap = NSBitmapImageRep(cgImage: image)
            for x in [margin - 2, margin + width + 1] {
                let isClear = (0..<bitmap.pixelsHigh).allSatisfy { bitmap.colorAt(x: x, y: $0)?.alphaComponent == 0 }
                XCTAssertTrue(isClear, "at \(x) of a field \(width) wide")
            }
        }
    }

    /// `MultiLine(1, 1)` is a line high and still not a single line: what is over scrolls, and the text
    /// starts at the top.
    @MainActor
    func testSeveralLinesCanBeShownOneAtATime() throws {
        func height(_ limits: ExpressiveTextFieldLineLimits) throws -> CGFloat {
            let view = ExpressiveTextFieldDecoration(isEmpty: false, isFocused: false, lineLimits: limits) {
                Text(verbatim: "One\nTwo\nThree")
            } label: {
                Text(verbatim: "Label")
            }
            .frame(width: 300)
            return CGFloat(try XCTUnwrap(ImageRenderer(content: view).cgImage).height)
        }
        XCTAssertEqual(try height(.multiLine(1...1)), 56)
        XCTAssertEqual(try height(.multiLine(1...2)), 80)
        XCTAssertEqual(try height(.multiLine()), 104)
    }

    /// A field that is on screen when it is focused ends up as one that was focused all along. The
    /// change is seen from the view as it was before, and working from that is a step behind.
    @MainActor
    func testAFieldFollowsItsFocus() throws {
        func field(isFocused: Bool) -> some View {
            ExpressiveTextFieldDecoration(isEmpty: true, isFocused: isFocused) {
                Text(verbatim: "")
            } label: {
                Text(verbatim: "Label")
            }
            .frame(width: 300)
            // Nothing drives an animation in a view that is in no window, so there is none to wait for.
            .transaction {
                $0.animation = nil
                $0.disablesAnimations = true
            }
        }
        func pixels(_ view: NSView) throws -> Data {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
            view.layoutSubtreeIfNeeded()
            let bitmap = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
            view.cacheDisplay(in: view.bounds, to: bitmap)
            return try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        }
        func host(isFocused: Bool) -> NSHostingView<AnyView> {
            let view = NSHostingView(rootView: AnyView(field(isFocused: isFocused)))
            view.frame = CGRect(x: 0, y: 0, width: 300, height: 56)
            return view
        }
        let live = host(isFocused: false)
        let resting = try pixels(live)
        live.rootView = AnyView(field(isFocused: true))
        let focused = try pixels(live)
        XCTAssertNotEqual(resting, focused)
        XCTAssertEqual(focused, try pixels(host(isFocused: true)))
        live.rootView = AnyView(field(isFocused: false))
        XCTAssertEqual(try pixels(live), resting)
    }
}
