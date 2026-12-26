import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// Ported from Compose Material3's `TimePicker.kt`: `TimeInputImpl` and `TimePickerTextField`.

/// Material 3's time input: a field for the hour and one for the minute.
///
/// ```swift
/// @State private var alarm = Date()
///
/// ExpressiveTimeInput(selection: $alarm)
/// ```
///
/// It takes the keyboard as it appears. The hour goes on to the minute once it cannot be another, and a
/// digit typed into a field that is full starts it again, so nothing has to be deleted. A number that is
/// no hour or no minute is shown to be wrong, and the time stays what it was:
/// ``ExpressiveTimePickerState/isInputValid`` tells you to wait.
public struct ExpressiveTimeInput<Accessory: View>: View {
    @Environment(\.locale) private var locale

    private let source: TimePickerSource
    private let options: TimePickerOptions
    private let accessory: Accessory

    fileprivate init(source: TimePickerSource, options: TimePickerOptions, accessory: Accessory) {
        self.source = source
        self.options = options
        self.accessory = accessory
    }

    public var body: some View {
        TimePickerSourceReader(source: source) { state in
            TimeInputFields(state: state, options: options, accessory: accessory, locale: locale)
        }
    }
}

public extension ExpressiveTimeInput where Accessory == EmptyView {
    /// A time input whose time belongs to `state`.
    ///
    /// - Parameters:
    ///   - state: The time, the clock it is written on and which half of it is being typed.
    ///   - variant: Material's, or Expressive's larger one.
    ///   - fieldShape: The corners of the fields. Nil for the theme's small corner, or its large one in the
    ///     vibrant input. `TimePickerShapes.timeFieldShape`.
    ///   - colors: What to draw in other than the theme's colours.
    ///   - strings: What it says, and what VoiceOver does.
    init(
        state: ExpressiveTimePickerState,
        variant: ExpressiveTimePickerVariant = .standard,
        fieldShape: ExpressiveCornerShape? = nil,
        colors: ExpressiveTimePickerColors = ExpressiveTimePickerColors(),
        strings: ExpressiveTimePickerStrings = ExpressiveTimePickerStrings()
    ) {
        self.init(
            source: .state(state),
            options: TimePickerOptions(variant: variant, fieldShape: fieldShape, colors: colors, strings: strings),
            accessory: EmptyView()
        )
    }

    /// A time input for the time of a `Date`, which stays on its day. The environment's calendar and time
    /// zone say what time that is.
    ///
    /// - Parameter is24Hour: Whether there are 24 hours on the clock. Nil for what the environment's locale
    ///   says.
    ///
    /// See the other initialiser for the rest.
    init(
        selection: Binding<Date>,
        is24Hour: Bool? = nil,
        variant: ExpressiveTimePickerVariant = .standard,
        fieldShape: ExpressiveCornerShape? = nil,
        colors: ExpressiveTimePickerColors = ExpressiveTimePickerColors(),
        strings: ExpressiveTimePickerStrings = ExpressiveTimePickerStrings()
    ) {
        self.init(
            source: .date(selection, is24Hour: is24Hour),
            options: TimePickerOptions(variant: variant, fieldShape: fieldShape, colors: colors, strings: strings),
            accessory: EmptyView()
        )
    }

    /// A time input for an hour from 0 to 23 and a minute from 0 to 59.
    ///
    /// See the other initialisers for the rest.
    init(
        hour: Binding<Int>,
        minute: Binding<Int>,
        is24Hour: Bool? = nil,
        variant: ExpressiveTimePickerVariant = .standard,
        fieldShape: ExpressiveCornerShape? = nil,
        colors: ExpressiveTimePickerColors = ExpressiveTimePickerColors(),
        strings: ExpressiveTimePickerStrings = ExpressiveTimePickerStrings()
    ) {
        self.init(
            source: .parts(hour: hour, minute: minute, is24Hour: is24Hour),
            options: TimePickerOptions(variant: variant, fieldShape: fieldShape, colors: colors, strings: strings),
            accessory: EmptyView()
        )
    }
}

public extension ExpressiveTimeInput {
    /// A vibrant time input that stands on its own, with a button of yours beside it: the one that changes
    /// to another way of entering the time.
    ///
    /// ```swift
    /// ExpressiveTimeInput(state: time) {
    ///     ExpressiveTimePickerModeButton(mode: $mode, picker: .scroll)
    /// }
    /// ```
    ///
    /// The fields are 136pt high, and AM, PM and the button are in one column beside them. Compose's
    /// `TimeInput` with a `toggle`.
    init(
        state: ExpressiveTimePickerState,
        fieldShape: ExpressiveCornerShape? = nil,
        colors: ExpressiveTimePickerColors = ExpressiveTimePickerColors(),
        strings: ExpressiveTimePickerStrings = ExpressiveTimePickerStrings(),
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.init(
            source: .state(state),
            options: TimePickerOptions(variant: .vibrant, fieldShape: fieldShape, colors: colors, strings: strings),
            accessory: accessory()
        )
    }
}

/// The two fields and what is beside them.
///
/// There is one text field for the both of them, over the one that is being typed. With one in each, the
/// keyboard would have to be handed from the hour to the minute, and iOS drops the keys pressed while it
/// is: the 4 of a quick 9, 4, 5.
private struct TimeInputFields<Accessory: View>: View {
    @Environment(\.expressiveColors) private var scheme
    @Environment(\.expressiveCorners) private var corners
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn
    @Environment(\.accessibilitySwitchControlEnabled) private var isSwitchControlOn

    @ObservedObject private var state: ExpressiveTimePickerState
    private let options: TimePickerOptions
    private let accessory: Accessory
    private let locale: Locale

    @State private var hour: TimeInputEntry
    @State private var minute: TimeInputEntry
    /// What is in the text field, which for a moment is whatever has been typed there.
    @State private var text: String
    @State private var caret = TimeInputCaret()
    @FocusState private var isFocused: Bool

    init(state: ExpressiveTimePickerState, options: TimePickerOptions, accessory: Accessory, locale: Locale) {
        self.state = state
        self.options = options
        self.accessory = accessory
        self.locale = locale
        let hour = TimeInputEntry(state, .hour, in: locale)
        let minute = TimeInputEntry(state, .minute, in: locale)
        _hour = State(initialValue: hour)
        _minute = State(initialValue: minute)
        _text = State(initialValue: state.selection == .hour ? hour.text : minute.text)
    }

    private var hasAccessory: Bool { Accessory.self != EmptyView.self }

    var body: some View {
        let palette = TimePickerPalette(
            options.colors.forFields, variant: options.variant, isEnabled: isEnabled, in: scheme
        )
        let metrics = TimePickerMetrics(options.variant, .input, hasAccessory: hasAccessory)
        HStack(alignment: .top, spacing: hasAccessory ? TimePickerMetrics.sideSpacing : metrics.toggleSpacing) {
            TimePickerNumbers(metrics: metrics, separator: palette.separator) {
                field(.hour, metrics, palette)
            } minute: {
                field(.minute, metrics, palette)
            } over: {
                TimeInputEditor(
                    text: $text, field: state.selection, isValid: state.isValid(state.selection),
                    is24Hour: state.is24Hour, metrics: metrics, palette: palette, strings: options.strings,
                    caret: caret, focus: $isFocused, select: { state.selection = $0 }
                )
                .offset(x: state.selection == .hour ? 0 : metrics.box.width + metrics.separatorWidth)
                .animation(nil, value: state.selection)
            }
            if hasAccessory {
                TimePickerSideColumn(state: state, palette: palette, strings: options.strings) { accessory }
            } else if !state.is24Hour {
                TimePickerPeriodToggle(
                    state: state, axis: .vertical, size: metrics.toggle, gap: metrics.toggleGap,
                    palette: palette, strings: options.strings
                )
            }
        }
        .fixedSize()
        // The keyboard that these call for moves a dialog out of its way. AM and PM would be there at once,
        // and over the edge of it until it has caught up.
        .expressiveMovesAsOne()
        .accessibilityElement(children: .contain)
        .onAppear { begin(state.selection) }
        .onDisappear { state.discardInvalidInput() }
        .onChange(of: state.selection) { begin($0) }
        .onChange(of: text) { edit($0) }
        .onChange(of: state.hourInput) { if $0 != hour.value { rewrite(.hour) } }
        .onChange(of: state.minuteInput) { if $0 != minute.value { rewrite(.minute) } }
        .onChange(of: state.is24Hour) { _ in if state.isHourValid { rewrite(.hour) } }
    }

    private func field(
        _ field: ExpressiveTimePickerSelection, _ metrics: TimePickerMetrics, _ palette: TimePickerPalette
    ) -> some View {
        TimeInputField(
            state: state, field: field, typed: entry(field).text, isFocused: isFocused && state.selection == field,
            metrics: metrics, palette: palette, options: options, shape: options.shape(in: corners)
        )
    }

    // MARK: Typing

    private func entry(_ field: ExpressiveTimePickerSelection) -> TimeInputEntry { field == .hour ? hour : minute }

    private func set(_ entry: TimeInputEntry, for field: ExpressiveTimePickerSelection) {
        if field == .hour { hour = entry } else { minute = entry }
        if field == state.selection, text != entry.text { text = entry.text }
    }

    private func rewrite(_ field: ExpressiveTimePickerSelection) {
        set(TimeInputEntry(state, field, in: locale), for: field)
    }

    private func edit(_ new: String) {
        let field = state.selection
        let old = entry(field)
        guard new != old.text else { return }
        let edit = TimeInputEdit(from: old.text, to: new, in: field, is24Hour: state.is24Hour, isPM: state.isPM)
        set(TimeInputEntry(text: edit.text, value: edit.value ?? old.value), for: field)
        if edit.isRejected { TimeInputFeedback.reject() }
        guard let value = edit.value else { return }
        state.enter(value, for: field)
        // Someone who is being read to would be taken away from what they typed before hearing it.
        guard edit.isComplete, !isVoiceOverOn, !isSwitchControlOn else { return }
        state.selection = .minute
        text = minute.text
    }

    /// Has the text field say what the other one did, and the keyboard up for it.
    private func begin(_ field: ExpressiveTimePickerSelection) {
        if entry(field).text.isEmpty { rewrite(field) }
        text = entry(field).text
        // The caret would wait for the next text field there is, which is somebody else's.
        guard isEnabled else { return }
        caret.moveToFront(of: text, isEditing: isFocused)
        isFocused = true
        // A text field that has only just come cannot be given it yet, and the Return key takes it away.
        DispatchQueue.main.async { isFocused = true }
    }
}

/// What one of the fields has been let say.
private struct TimeInputEntry {
    var text: String
    /// The value that is for, to tell a change that came from somewhere else.
    var value: Int
}

private extension TimeInputEntry {
    @MainActor init(_ state: ExpressiveTimePickerState, _ field: ExpressiveTimePickerSelection, in locale: Locale) {
        text = state.input(for: field)
            .formatted(.number.precision(.integerLength(2...)).grouping(.never).locale(locale))
        value = field == .hour ? state.hourInput : state.minuteInput
    }
}

/// Half of the time: the field for as long as it is being typed, without the text, and otherwise a box to
/// choose it with. `TimePickerTextField`.
private struct TimeInputField: View {
    @ScaledMetric(relativeTo: .footnote) private var supportingScale: CGFloat = 1

    @ObservedObject var state: ExpressiveTimePickerState
    let field: ExpressiveTimePickerSelection
    let typed: String
    let isFocused: Bool
    let metrics: TimePickerMetrics
    let palette: TimePickerPalette
    let options: TimePickerOptions
    let shape: ExpressiveCornerShape

    private var isSelected: Bool { state.selection == field }
    private var isValid: Bool { state.isValid(field) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                if !isSelected {
                    TimePickerBox(
                        field: field, value: shownValue, isSelected: false, isValid: isValid, is24Hour: state.is24Hour,
                        metrics: metrics, palette: palette, shape: shape, strings: options.strings
                    ) {
                        state.selection = field
                    }
                }
                // There all along, so that it lights up when it is chosen, as it does on Android.
                container
                    .opacity(isSelected ? 1 : 0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .frame(width: metrics.box.width, height: metrics.box.height)

            if options.variant == .standard || !isValid { supportingText }
        }
        .frame(width: metrics.box.width)
    }

    private var container: some View {
        ExpressiveTextFieldDecoration(
            appearance: ExpressiveTextFieldAppearance(
                variant: .outlined, contentPadding: EdgeInsets(), minHeight: metrics.box.height, shape: shape,
                colors: palette.textField, textStyle: metrics.textStyle
            ),
            isEmpty: typed.isEmpty,
            isFocused: isFocused,
            isError: !isValid,
            errorMessage: options.strings.error(in: field, is24Hour: state.is24Hour)
        ) {
            Color.clear
        }
        // It has no text in it. The line it leaves room for would make it higher than the box next to it.
        .dynamicTypeSize(.large)
    }

    /// Under the field: what it is for, or what is wrong with it. Room for two lines, so that the one can
    /// be longer than the other. What it is for is a single word, which is not broken in two for want of room.
    private var supportingText: some View {
        Text(
            isValid
                ? (field == .hour ? options.strings.hour : options.strings.minute)
                : options.strings.error(in: field, is24Hour: state.is24Hour)
        )
        .expressiveTextStyle(\.bodySmall)
        .lineLimit(isValid ? 1 : nil)
        .minimumScaleFactor(isValid ? 0.5 : 1)
        .foregroundStyle(isValid ? palette.supportingText : palette.supportingError)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: metrics.box.width, alignment: .leading)
        .frame(minHeight: 2 * 16 * supportingScale, alignment: .top)
        .padding(.top, TimePickerMetrics.supportingSpacing)
        // The words under a field that is right say no more than its own name does.
        .accessibilityHidden(isValid)
    }

    /// What the box says while the field is not there: the time, or whatever was typed in place of it.
    private var shownValue: Int {
        guard !isValid else { return field == .hour ? state.hourForDisplay : state.minute }
        return typed.compactMap(\.wholeNumberValue).reduce(0) { $0 * 10 + $1 }
    }
}

/// The text field itself, as large as the box it is over.
private struct TimeInputEditor: View {
    @Environment(\.expressiveColors) private var scheme
    @Environment(\.isEnabled) private var isEnabled

    @Binding var text: String
    let field: ExpressiveTimePickerSelection
    let isValid: Bool
    let is24Hour: Bool
    let metrics: TimePickerMetrics
    let palette: TimePickerPalette
    let strings: ExpressiveTimePickerStrings
    let caret: TimeInputCaret
    let focus: FocusState<Bool>.Binding
    let select: (ExpressiveTimePickerSelection) -> Void

    var body: some View {
        let look = palette.textField.resolved(
            for: ExpressiveTextFieldState(isEnabled: isEnabled, isError: !isValid, isFocused: focus.wrappedValue),
            variant: .outlined, in: scheme
        )
        // A name given here would be drawn as a placeholder.
        TextField(text: $text) { EmptyView() }
            .textFieldStyle(.plain)
            .multilineTextAlignment(.center)
            .timePickerDigits(metrics.textStyle)
            .foregroundStyle(look.text)
            .tint(palette.textField.resolvedCursor(isError: !isValid, in: scheme))
            .focused(focus)
            .onSubmit { if field == .hour, isValid { select(.minute) } }
            .modifier(TimeInputKeyboard(field: field, caret: caret))
            .timeInputTabs(from: field, select: select)
            .accessibilityLabel(name)
            .frame(width: metrics.box.width, height: metrics.box.height)
            .background {
                // The text field is as high as its text, and the box is higher.
                Color.clear.contentShape(Rectangle()).onTapGesture { focus.wrappedValue = true }
            }
    }

    private var name: Text {
        let name = Text(field == .hour ? strings.hourField : strings.minuteField)
        return isValid ? name : Text("\(name), \(Text(strings.error(in: field, is24Hour: is24Hour)))")
    }
}

private extension View {
    /// Tab goes on to the minute and Shift-Tab back to the hour, as if there were a text field in each.
    @ViewBuilder func timeInputTabs(
        from field: ExpressiveTimePickerSelection, select: @escaping (ExpressiveTimePickerSelection) -> Void
    ) -> some View {
        if #available(iOS 17.0, macOS 14.0, *) {
            onKeyPress(keys: [.tab, "\u{19}"], phases: .down) { press in
                let isBack = press.key == "\u{19}" || press.modifiers.contains(.shift)
                guard field == (isBack ? .minute : .hour) else { return .ignored }
                // Keys arrive in the middle of an update.
                DispatchQueue.main.async { select(isBack ? .hour : .minute) }
                return .handled
            }
        } else {
            self
        }
    }
}

/// `TimeInputErrorHandler`, which has the phone shake its head at a third digit pasted in.
private enum TimeInputFeedback {
    @MainActor static func reject() {
        #if os(iOS)
        UINotificationFeedbackGenerator().notificationOccurred(.error)
        #endif
    }
}

/// The caret, which UIKit puts behind a text that somebody else has changed. On Android it is in front of
/// the time, in a field that was not tapped somewhere in particular.
@MainActor private final class TimeInputCaret {
    #if os(iOS)
    /// The text field that was last given the keyboard. It is this one's for as long as it is focused.
    private weak var textField: UITextField?
    /// The text it is to go in front of once the text field has the keyboard.
    private var awaited: String?

    func moveToFront(of text: String, isEditing: Bool) {
        awaited = text
        if isEditing { move() }
    }

    func editingDidBegin(in textField: UITextField) {
        self.textField = textField
        move()
    }

    private func move() {
        guard let text = awaited else { return }
        awaited = nil
        // UIKit puts it at the end once this is over.
        DispatchQueue.main.async { [weak textField] in
            // Whoever has typed something by now has it where they want it.
            guard let textField, textField.isFirstResponder, textField.text == text else { return }
            let start = textField.beginningOfDocument
            textField.selectedTextRange = textField.textRange(from: start, to: start)
        }
    }
    #else
    func moveToFront(of text: String, isEditing: Bool) {}
    #endif
}

/// The keyboard with digits only.
private struct TimeInputKeyboard: ViewModifier {
    let field: ExpressiveTimePickerSelection
    let caret: TimeInputCaret

    func body(content: Content) -> some View {
        #if os(iOS)
        content
            .keyboardType(.numberPad)
            .submitLabel(field == .hour ? .next : .done)
            .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) { note in
                if let textField = note.object as? UITextField { caret.editingDidBegin(in: textField) }
            }
        #else
        content
        #endif
    }
}
