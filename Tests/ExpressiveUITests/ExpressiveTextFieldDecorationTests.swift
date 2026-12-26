#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import ExpressiveUI

/// The decoration of a field around an input of the caller's own.
@MainActor
final class ExpressiveTextFieldDecorationTests: XCTestCase {
    /// How many rows of pixels the indicator takes up, from the bottom edge.
    private func thickness(
        _ variant: ExpressiveTextFieldVariant, isFocused: Bool, resting: CGFloat = 1, focused: CGFloat = 2
    ) throws -> Int {
        var colors = ExpressiveTextFieldColors()
        colors.container = .init(unfocused: .white, focused: .white)
        colors.indicator = .init(unfocused: .black, focused: .black)
        let field = ExpressiveTextFieldDecoration(
            isEmpty: false, isFocused: isFocused, variant: variant, colors: colors,
            indicatorThickness: resting, focusedIndicatorThickness: focused
        ) {
            Text(verbatim: "")
        }
        let bitmap = NSBitmapImageRep(cgImage: try XCTUnwrap(ImageRenderer(content: field.frame(width: 200)).cgImage))
        return (0..<bitmap.pixelsHigh).reversed().prefix { (bitmap.colorAt(x: 100, y: $0)?.redComponent ?? 1) < 0.5 }.count
    }

    func testTheIndicatorIsAsThickAsItIsTold() throws {
        for variant in [ExpressiveTextFieldVariant.filled, .outlined] {
            XCTAssertEqual(try thickness(variant, isFocused: false), 1)
            XCTAssertEqual(try thickness(variant, isFocused: true), 2)
            XCTAssertEqual(try thickness(variant, isFocused: false, resting: 2, focused: 4), 2)
            XCTAssertEqual(try thickness(variant, isFocused: true, resting: 2, focused: 4), 4)
            XCTAssertEqual(try thickness(variant, isFocused: false, resting: 0), 0)
        }
    }

    /// `enabled && focused`: a disabled field has the thin line, whatever has the focus.
    func testADisabledFieldHasTheThinLine() {
        var appearance = ExpressiveTextFieldAppearance()
        appearance.indicatorThickness = 3
        appearance.focusedIndicatorThickness = 5
        func targets(_ isEnabled: Bool) -> ExpressiveTextFieldTargets {
            ExpressiveTextFieldTargets(phase: .focused, expandsLabel: true, isEnabled: isEnabled, appearance: appearance)
        }
        XCTAssertEqual(targets(true).indicatorThickness, 5)
        XCTAssertEqual(targets(false).indicatorThickness, 3)
    }

    /// A platform field with nothing said about its style or its focus.
    private struct Form: View {
        @State private var amount = 12.5
        let heard: Heard

        final class Heard { var progress: CGFloat? }

        private struct Listener: View {
            @Environment(\.expressiveTextFieldLabelProgress) private var progress
            let heard: Heard

            var body: some View {
                heard.progress = progress
                return Text(verbatim: "Amount")
            }
        }

        var body: some View {
            VStack {
                ExpressiveTextFieldDecoration(isEmpty: true) {
                    TextField(value: $amount, format: .number) { EmptyView() }
                } label: {
                    Listener(heard: heard)
                }
                Button("Other") {}
            }
            .frame(width: 300)
        }
    }

    func testAnInputOfTheCallersIsWatchedAndFocused() throws {
        let heard = Form.Heard()
        let window = offscreenWindow(Form(heard: heard), size: CGSize(width: 320, height: 200))
        defer { window.close() }
        func field(in view: NSView) -> NSTextField? {
            (view as? NSTextField) ?? view.subviews.lazy.compactMap(field).first
        }
        let input = try XCTUnwrap(window.contentView.flatMap(field))
        XCTAssertFalse(input.isBezeled)
        window.makeFirstResponder(nil)
        settle(0.6)
        XCTAssertEqual(try XCTUnwrap(heard.progress), 0, accuracy: 0.01)

        window.makeFirstResponder(input)
        settle(0.8)
        XCTAssertEqual(try XCTUnwrap(heard.progress), 1, accuracy: 0.01)

        // Beside the text, where there is only container.
        window.makeFirstResponder(nil)
        settle(0.8)
        XCTAssertEqual(try XCTUnwrap(heard.progress), 0, accuracy: 0.01)
        let frame = input.convert(input.bounds, to: nil)
        let beside = CGPoint(x: frame.minX - 8, y: frame.midY + 14)
        for kind in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = NSEvent.mouseEvent(
                with: kind, location: beside, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
            )
            window.sendEvent(try XCTUnwrap(event))
            settle(0.05)
        }
        settle(0.8)
        XCTAssertNotNil(input.currentEditor())
        XCTAssertEqual(try XCTUnwrap(heard.progress), 1, accuracy: 0.01)
    }

    /// What is taller than a line makes room for itself, and what is not leaves the field its height.
    func testTheContainerGrowsWithItsInput() throws {
        func height<Input: View>(
            _ input: Input, _ limits: ExpressiveTextFieldLineLimits = .singleLine,
            variant: ExpressiveTextFieldVariant = .filled
        ) throws -> Int {
            let field = ExpressiveTextFieldDecoration(
                isEmpty: false, isFocused: false, variant: variant, lineLimits: limits
            ) {
                input
            } label: {
                Text(verbatim: "Label")
            }
            return try XCTUnwrap(ImageRenderer(content: field.frame(width: 300)).cgImage).height
        }
        for limits in [ExpressiveTextFieldLineLimits.singleLine, .multiLine()] {
            XCTAssertEqual(try height(Text(verbatim: "Text"), limits), 56)
            XCTAssertEqual(try height(Color.red.frame(height: 10), limits), 56)
            XCTAssertEqual(try height(Color.red.frame(height: 32), limits), 64)
            XCTAssertEqual(try height(Color.red.frame(height: 100), limits), 132)
            XCTAssertEqual(try height(Color.red.frame(height: 32), limits, variant: .outlined), 72)
        }
        XCTAssertEqual(try height(Text(verbatim: "One\nTwo\nThree"), .multiLine()), 104)
        XCTAssertEqual(try height(Text(verbatim: "One\nTwo\nThree"), .multiLine(1...2)), 80)
        XCTAssertEqual(try height(Text(verbatim: "One"), .multiLine(3...5)), 104)
    }

    /// A field that opens something is a button, named by its label and what is chosen.
    func testAButtonIsNamedByTheLabel() {
        for (date, name) in [("", "Date of birth"), ("1 May 1990", "Date of birth, 1 May 1990")] {
            var presses = 0
            let button = Button { presses += 1 } label: {
                ExpressiveTextFieldDecoration(isEmpty: date.isEmpty, isFocused: false) {
                    Text(verbatim: date)
                } label: {
                    Text(verbatim: "Date of birth")
                }
            }
            XCTAssertTrue(pressWithVoiceOver(name, in: button), "with \"\(date)\"")
            XCTAssertEqual(presses, 1)
        }
    }

    private func words<Content: View>(in content: Content) -> [String] {
        let window = offscreenWindow(content, size: CGSize(width: 300, height: 120))
        defer { window.close() }
        return accessibleWords(in: window)
    }

    /// The label would be read in the place of what each of them says.
    func testAnInputThatIsNoFieldKeepsItsOwnWords() {
        func field(isError: Bool) -> some View {
            ExpressiveTextFieldDecoration(isEmpty: false, isFocused: false, isError: isError) {
                HStack {
                    Text(verbatim: "One")
                    Text(verbatim: "Two")
                }
            } label: {
                Text(verbatim: "Tags")
            } supportingText: {
                Text(verbatim: "At most three")
            }
        }
        XCTAssertEqual(words(in: field(isError: false)), ["Tags", "One", "Two", "At most three"])
        XCTAssertEqual(words(in: field(isError: true)), ["Tags, Invalid input", "One", "Two", "At most three"])
    }

    func testAFieldIsNamedByTheWordsAroundIt() {
        let field = ExpressiveTextFieldDecoration(isEmpty: false) {
            TextField(text: .constant("12")) { EmptyView() }.disableAutocorrection(true)
        } label: {
            Text(verbatim: "Amount")
        } suffix: {
            Text(verbatim: "€")
        }
        XCTAssertEqual(words(in: field), ["Amount, €", "12"])
    }

    /// Words are read along with the input. Anything else is read as it is, less what it hides itself.
    func testWhatASlotHidesStaysHidden() {
        let field = ExpressiveTextFieldDecoration(isEmpty: false) {
            TextField(text: .constant("Input")) { EmptyView() }
        } supportingText: {
            HStack {
                Text(verbatim: "Ornament").accessibilityHidden(true)
                Text(verbatim: "Supporting")
            }
        }
        XCTAssertEqual(words(in: field), ["Input", "Supporting"])
    }
}
#endif
