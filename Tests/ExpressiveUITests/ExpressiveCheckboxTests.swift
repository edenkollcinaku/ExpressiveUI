import SwiftUI
import XCTest
@testable import ExpressiveUI

final class ExpressiveCheckboxTests: XCTestCase {
    // MARK: The check

    func testTheCheckIsComposes() {
        let points = ExpressiveCheckmark(.on).points(in: 20)
        XCTAssertEqual(points.map(\.x), [4, 8, 16])
        XCTAssertEqual(points.map(\.y), [10, 14, 6])
    }

    /// `checkCenterGravitationShiftFraction`: the elbow goes to the middle and the ends to its height.
    func testIndeterminateIsTheCheckPulledFlat() {
        let points = ExpressiveCheckmark(.indeterminate).points(in: 20)
        XCTAssertEqual(points.map(\.x), [4, 10, 16])
        XCTAssertEqual(points.map(\.y), [10, 10, 10])
    }

    func testOffHasNoCheckToDraw() {
        let rect = CGRect(x: 0, y: 0, width: 20, height: 20)
        XCTAssertTrue(ExpressiveCheckmark(.off).path(in: rect).isEmpty)
        XCTAssertTrue(ExpressiveCheckmark(drawn: -0.05, flatness: 0).path(in: rect).isEmpty)
    }

    /// It is drawn from its left end, at the same speed along both strokes.
    func testTheCheckDrawsItselfFromTheLeft() {
        let rect = CGRect(x: 0, y: 0, width: 20, height: 20)
        let start = ExpressiveCheckmark(drawn: 0.2, flatness: 0).path(in: rect).boundingRect
        XCTAssertEqual(start.minX, 4, accuracy: 0.01)
        XCTAssertLessThan(start.maxX, 8, "still on the short stroke")

        let whole = ExpressiveCheckmark(.on).path(in: rect).boundingRect
        XCTAssertEqual(whole, CGRect(x: 4, y: 6, width: 12, height: 8))
    }

    /// The spring that draws it goes past the end, where there is no more line.
    func testAnOvershootDrawsNoMoreThanTheWholeCheck() {
        let rect = CGRect(x: 3, y: 5, width: 20, height: 20)
        XCTAssertEqual(
            ExpressiveCheckmark(drawn: 1.04, flatness: 0).path(in: rect).boundingRect,
            ExpressiveCheckmark(.on).path(in: rect).boundingRect
        )
    }

    /// Somewhere between two states, as the spring takes it there.
    private func check(
        _ from: ExpressiveToggleableState, _ to: ExpressiveToggleableState, _ amount: Double
    ) -> ExpressiveCheckmark {
        var check = ExpressiveCheckmark(from)
        var step = ExpressiveCheckmark(to).animatableData
        step -= check.animatableData
        step.scale(by: amount)
        check.animatableData += step
        return check
    }

    /// `initialState == Off -> snap()`: what comes in from nothing is a check or a dash from the
    /// start, and only the one turns into the other.
    func testOnlyALineThatIsThereBends() {
        for amount in [0.1, 0.5, 0.9, 1.03] {
            XCTAssertEqual(check(.off, .indeterminate, amount).flatness, 1, accuracy: 0.0001)
            XCTAssertEqual(check(.off, .on, amount).flatness, 0)
            XCTAssertEqual(check(.off, .indeterminate, amount).drawn, amount, accuracy: 0.0001)
            XCTAssertEqual(check(.on, .indeterminate, amount).flatness, amount, accuracy: 0.0001)
            XCTAssertEqual(check(.indeterminate, .on, amount).flatness, 1 - amount, accuracy: 0.0001)
            XCTAssertEqual(check(.on, .indeterminate, amount).drawn, 1)
        }
    }

    // MARK: The fade

    /// The two layers have to let through exactly as much of the page as one colour would.
    func testTheFadeIsAsOpaqueAsItsAmount() {
        for amount in stride(from: 0.0, through: 1.0, by: 0.1) {
            let colour = ExpressiveTransparentFade.colour(at: amount)
            let black = ExpressiveTransparentFade.black(at: amount)
            XCTAssertEqual((1 - colour) * (1 - black), 1 - amount, accuracy: 0.0001, "\(amount)")
        }
    }

    /// Against the curve the screen really has, for which 2.2 is a stand-in: four steps out of 255 at
    /// the most, in the darkest colours.
    func testTheFadeIsOklabsOwn() {
        func decoded(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        func encoded(_ l: Double) -> Double { l <= 0.0031308 ? l * 12.92 : 1.055 * pow(l, 1 / 2.4) - 0.055 }
        for channel in [0x1E, 0x38, 0x50, 0x67, 0xA4, 0xD0, 0xFF].map({ Double($0) / 255 }) {
            for amount in stride(from: 0.0, through: 1.0, by: 0.05) {
                let exact = amount * encoded(pow(amount, 3) * decoded(channel))
                let drawn = ExpressiveTransparentFade.colour(at: amount) * channel
                XCTAssertEqual(drawn, exact, accuracy: 4 / 255)
            }
        }
    }

    /// The red channel of a box filling with #6750A4, over the first six frames of a tap filmed on
    /// Android. The ripple of that tap lies over it, so what was filmed is darker than the box by up
    /// to a tenth of the way to `onSurface`, and never lighter.
    func testTheBoxFillsAsItDoesOnAPhone() {
        let page = 254.0, purple = 103.0, onSurface = 29.0
        for (frame, filmed) in zip(1..., [0xD9, 0xA2, 0x7F, 0x6E, 0x69, 0x67] as [Double]) {
            // `DefaultEffects`, a critically damped spring of stiffness 1600.
            let t = 40 * Double(frame) / 60
            let amount = 1 - (1 + t) * exp(-t)
            let box = page * (1 - amount) + purple * ExpressiveTransparentFade.colour(at: amount)
            XCTAssertLessThanOrEqual(filmed, box + 1, "frame \(frame)")
            XCTAssertGreaterThanOrEqual(filmed, box + (onSurface - box) * 0.1 - 1, "frame \(frame)")
        }
    }

    func testTheFadeEndsWhereItShould() {
        XCTAssertEqual(ExpressiveTransparentFade.colour(at: 0), 0)
        XCTAssertEqual(ExpressiveTransparentFade.black(at: 0), 0)
        XCTAssertEqual(ExpressiveTransparentFade.colour(at: 1), 1)
        XCTAssertEqual(ExpressiveTransparentFade.black(at: 1), 0)
        XCTAssertEqual(ExpressiveTransparentFade.colour(at: 1.1), 1)
        XCTAssertEqual(ExpressiveTransparentFade.colour(at: -0.1), 0)
    }

    // MARK: State

    func testABooleanIsNeverIndeterminate() {
        XCTAssertEqual(ExpressiveToggleableState(true), .on)
        XCTAssertEqual(ExpressiveToggleableState(false), .off)
    }

    /// What SwiftUI reports for a `Toggle` that is off, on and mixed.
    func testTheStateIsReportedAsATogglesIs() {
        XCTAssertEqual([ExpressiveToggleableState.off, .on, .indeterminate].map(\.toggleValue), ["0", "1", "2"])
    }

    // MARK: Colours

    private let theme = ExpressiveColors.baselineLight
    private var disabled: Color { theme.onSurface.opacity(0.38) }

    func testColoursAreTheTokens() {
        let colors = ExpressiveCheckboxColors()
        XCTAssertNil(colors.box(.off, isEnabled: true, theme: theme))
        XCTAssertNil(colors.checkmark(.off, isEnabled: true, theme: theme))
        XCTAssertEqual(colors.border(.off, isEnabled: true, theme: theme), theme.onSurfaceVariant)
        for state in [ExpressiveToggleableState.on, .indeterminate] {
            XCTAssertEqual(colors.box(state, isEnabled: true, theme: theme), theme.primary)
            XCTAssertEqual(colors.border(state, isEnabled: true, theme: theme), theme.primary)
            XCTAssertEqual(colors.checkmark(state, isEnabled: true, theme: theme), theme.onPrimary)
        }
    }

    /// The check keeps its colour in a disabled box, which is not what the token file says.
    func testDisabledColours() {
        let colors = ExpressiveCheckboxColors()
        XCTAssertNil(colors.box(.off, isEnabled: false, theme: theme))
        XCTAssertEqual(colors.border(.off, isEnabled: false, theme: theme), disabled)
        for state in [ExpressiveToggleableState.on, .indeterminate] {
            XCTAssertEqual(colors.box(state, isEnabled: false, theme: theme), disabled)
            XCTAssertEqual(colors.checkmark(state, isEnabled: false, theme: theme), theme.onPrimary)
        }
    }

    func testOneColourCoversTheBoxAndItsOutline() {
        let colors = ExpressiveCheckboxColors(checked: .red, unchecked: .blue, checkmark: .yellow)
        XCTAssertEqual(colors.box(.on, isEnabled: true, theme: theme), .red)
        XCTAssertEqual(colors.border(.indeterminate, isEnabled: true, theme: theme), .red)
        XCTAssertEqual(colors.border(.off, isEnabled: true, theme: theme), .blue)
        XCTAssertNil(colors.box(.off, isEnabled: true, theme: theme))
        XCTAssertEqual(colors.checkmark(.on, isEnabled: false, theme: theme), .yellow)
        XCTAssertEqual(colors.box(.on, isEnabled: false, theme: theme), disabled)
    }

    // MARK: Layout

    @MainActor
    func testTheTouchTargetIsPartOfTheLayoutAndADisplayHasNone() {
        func size(_ action: (() -> Void)?) -> CGSize? {
            ImageRenderer(content: ExpressiveTriStateCheckbox(state: .on, action: action).fixedSize())
                .cgImage.map { CGSize(width: $0.width, height: $0.height) }
        }
        XCTAssertEqual(size({}), CGSize(width: 48, height: 48))
        XCTAssertEqual(size(nil), CGSize(width: 24, height: 24))
    }

    @MainActor
    private func size<Label: View>(@ViewBuilder _ label: () -> Label) -> CGSize? {
        let toggle = Toggle(isOn: .constant(true), label: label).toggleStyle(.expressiveCheckbox)
        let renderer = ImageRenderer(content: toggle)
        renderer.proposedSize = ProposedViewSize(width: 300, height: nil)
        return renderer.cgImage.map { CGSize(width: $0.width, height: $0.height) }
    }

    @MainActor
    func testAnEmptyLabelTakesNoRoom() {
        XCTAssertEqual(size { EmptyView() }, CGSize(width: 48, height: 48))
        XCTAssertEqual(size { Text(verbatim: "") }, CGSize(width: 48, height: 48))
        XCTAssertEqual(size { Text(verbatim: "Daily") }, CGSize(width: 300, height: 48))
    }

    /// On the 24pt lines of `bodyLarge`, with 8pt above and below. A second line of its own goes under
    /// the first, as it does in the platform's `Toggle`.
    @MainActor
    func testALabelOfSeveralLinesIsOnMaterialsLines() {
        XCTAssertEqual(size { Text(verbatim: "One\nTwo\nThree") }?.height, 88)
        XCTAssertEqual(size { Text(verbatim: "One"); Text(verbatim: "Two\nThree") }?.width, 300)
        XCTAssertGreaterThan(size { Text(verbatim: "One"); Text(verbatim: "Two\nThree") }?.height ?? 0, 72)
    }

    // MARK: Drawing

    /// The outline is a shape of its own, which would show on top of a box that lets the page through.
    /// The disabled one does, and so may a colour of your own.
    @MainActor
    func testATranslucentBoxIsOneShade() throws {
        func box(_ colors: ExpressiveCheckboxColors, isEnabled: Bool) throws -> Shot {
            try Shot(
                ExpressiveCheckboxMark(state: .on, colors: colors)
                    .disabled(!isEnabled)
                    .frame(width: 20, height: 20)
                    .background(Color.white)
            )
        }
        for shot in [
            try box(ExpressiveCheckboxColors(), isEnabled: false),
            try box(ExpressiveCheckboxColors(checked: .black.opacity(0.5)), isEnabled: true),
        ] {
            XCTAssertEqual(shot.colour(x: 0.5, y: 10), shot.colour(x: 3, y: 4))
            XCTAssertNotEqual(shot.colour(x: 0.5, y: 10), 0xFFFFFF)
        }
    }

    /// On a coloured card the words and the state layer are in the card's own content colour.
    @MainActor
    func testTheLabelTakesTheColourOfItsSurroundings() throws {
        let toggle = Toggle(isOn: .constant(false)) { Text(verbatim: "████") }.toggleStyle(.expressiveCheckbox)
        let page = toggle.fixedSize().background(Color.white)
        XCTAssertEqual(try Shot(page.expressiveColors(theme)).colour(x: 72, y: 24), 0x1D1B20)
        XCTAssertEqual(
            try Shot(page.expressiveContentColor(Color(red: 1, green: 0, blue: 0))).colour(x: 72, y: 24), 0xFF0000
        )
    }
}
