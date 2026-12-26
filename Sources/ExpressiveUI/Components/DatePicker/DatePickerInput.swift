// What is wrong with a typed date, and when it is said, are ported from Compose's DateInput.kt and
// DateRangeInput.kt.

import SwiftUI

/// What is wrong with a date that has been typed. `DateInputValidator`.
struct DatePickerValidator {
    let context: DatePickerContext

    /// - Parameter day: nil for eight digits there is no such day as.
    /// - Returns: The words for it, or nil for a date there is nothing wrong with.
    func problem(with day: DatePickerDay?) -> String? {
        let strings = context.strings, locale = context.locale, years = context.yearRange
        guard let day else { return context.words(strings.invalidPattern(locale.input.hint)) }
        guard years.contains(day.year) else {
            return context.words(strings.invalidYear(locale.year(years.lowerBound), locale.year(years.upperBound)))
        }
        let isAllowed = context.selectableDates.allows(day.year)
            && context.selectableDates.allows(day, in: context.timeZone)
        return isAllowed ? nil : context.words(strings.notAllowed(locale.date(day)))
    }
}

/// The digits in a field, and what they come to.
struct DatePickerEntry: Equatable {
    /// Eight at the most, without what stands between them.
    var digits = ""

    init(digits: String = "") { self.digits = digits }

    init(_ day: DatePickerDay?, locale: DatePickerLocale) {
        digits = day.map(locale.typed) ?? ""
    }

    var isComplete: Bool { digits.count == DatePickerInputFormat.length }

    func problem(in context: DatePickerContext) -> String? {
        // It is too early to complain while there is more to come.
        guard isComplete else { return nil }
        return DatePickerValidator(context: context).problem(with: context.locale.input.day(from: digits))
    }

    /// The day, where there is one and it may be chosen.
    func day(in context: DatePickerContext) -> DatePickerDay? {
        guard isComplete, problem(in: context) == nil else { return nil }
        return context.locale.input.day(from: digits)
    }

    /// The digits after the text of the field has been changed to `text`. `DateInputTransformation`.
    ///
    /// Anything that is not a digit is left out, so a date can be pasted whole. With more digits than a
    /// date has, nothing changes.
    func typing(_ text: String, format: DatePickerInputFormat) -> DatePickerEntry {
        var digits = text.filter(\.isWholeNumber)
        guard digits.count <= DatePickerInputFormat.length else { return self }
        // What stands between the parts is not the reader's to delete. Deleting it is meant for the
        // digit before it, and it would come straight back.
        let shown = format.write(self.digits)
        if digits == self.digits, text.count == shown.count - 1 {
            let kept = zip(text, shown).prefix { $0 == $1 }.count
            let before = shown.prefix(kept).filter(\.isWholeNumber).count
            if before > 0 { digits.remove(at: digits.index(digits.startIndex, offsetBy: before - 1)) }
        }
        return DatePickerEntry(digits: digits)
    }
}

/// A field a date is typed in. `DateInputTextField`.
struct DatePickerField: View {
    let context: DatePickerContext
    let label: LocalizedStringResource
    @Binding var entry: DatePickerEntry
    let problem: String?
    /// Takes the keyboard when it appears.
    let takesFocus: Bool

    @FocusState private var isFocused: Bool
    @StateObject private var typing = DatePickerTyping()

    /// `DurationMedium2`, so that a dialog has come to rest before the keyboard pushes it up.
    private static let focusDelay: UInt64 = 300_000_000

    var body: some View {
        let format = context.locale.input
        let label = context.words(label)
        typing.write = !isFocused ? nil : { typed in
            if let typed { entry = entry.typing(typed, format: format) }
            return format.write(entry.digits)
        }

        return ExpressiveTextField(
            text: Binding(
                get: { format.write(entry.digits) },
                set: {
                    typing.heard = $0
                    entry = entry.typing($0, format: format)
                }
            ),
            variant: .outlined,
            isError: problem != nil,
            errorMessage: LocalizedStringResource(stringLiteral: problem ?? ""),
            colors: context.palette.textField,
            label: { words(label, readAs: "\(label), \(format.hint)") },
            // The label has said it already, and what is wrong is said by the field.
            placeholder: { words(format.hint, readAs: "") },
            supportingText: { if let problem { words(problem, readAs: "") } }
        )
        .focused($isFocused)
        .autocorrectionDisabled()
        #if canImport(UIKit)
        .keyboardType(.numberPad)
        .submitLabel(.done)
        #endif
        // 32 under the container either way. The words of an error take 20 of it, and only a second line
        // of them makes the picker any higher. `InputTextNonErroneousBottomPadding`.
        .padding(.bottom, problem == nil ? 32 : 12)
        .task {
            guard takesFocus else { return }
            try? await Task.sleep(nanoseconds: Self.focusDelay)
            if !Task.isCancelled { isFocused = true }
        }
    }

    /// Nothing but a `Text`, or the field takes it for a view that is to be read by itself.
    private func words(_ words: String, readAs spoken: String) -> Text {
        Text(verbatim: words).accessibilityLabel(Text(verbatim: spoken))
    }
}

/// The picker of one date with a field in it. `DateInputContent`.
struct DatePickerInput: View {
    let context: DatePickerContext
    @Binding var day: DatePickerDay?
    let takesFocus: Bool

    @State private var entry: DatePickerEntry

    init(context: DatePickerContext, day: Binding<DatePickerDay?>, takesFocus: Bool) {
        self.context = context
        _day = day
        self.takesFocus = takesFocus
        _entry = State(initialValue: DatePickerEntry(day.wrappedValue, locale: context.locale))
    }

    var body: some View {
        DatePickerField(
            context: context, label: context.strings.date, entry: $entry,
            problem: entry.problem(in: context), takesFocus: takesFocus
        )
        .modifier(DatePickerInputPadding())
        .onChange(of: entry) { entry in
            let typed = entry.day(in: context)
            if day != typed { day = typed }
        }
        .onChange(of: day) { day in
            // A date set from outside takes the place of what is there. While one is being typed there is
            // none, and that is no reason to clear the field.
            if day != entry.day(in: context) { entry = DatePickerEntry(day, locale: context.locale) }
        }
    }
}

/// The picker of a range with two fields in it. `DateRangeInputContent`.
///
/// The two are looked at together. In Compose each hands its date to the state, and a first day that is
/// being corrected takes the last day out of the selection while it still stands in its field.
struct DateRangePickerInput: View {
    enum Side { case start, end }

    let context: DatePickerContext
    @Binding var range: DatePickerRange
    let takesFocus: Bool

    @State private var start: DatePickerEntry
    @State private var end: DatePickerEntry
    /// Which was typed in last, and so is the one that is wrong if the two are the wrong way round.
    @State private var edited = Side.end

    init(context: DatePickerContext, range: Binding<DatePickerRange>, takesFocus: Bool) {
        self.context = context
        _range = range
        self.takesFocus = takesFocus
        _start = State(initialValue: DatePickerEntry(range.wrappedValue.start, locale: context.locale))
        _end = State(initialValue: DatePickerEntry(range.wrappedValue.end, locale: context.locale))
    }

    var body: some View {
        let typed = Self.range(start: start.day(in: context), end: end.day(in: context), edited: edited)
        HStack(alignment: .top, spacing: 8) {
            field(.start, $start, label: context.strings.startDate, isReversed: typed.isReversed)
            field(.end, $end, label: context.strings.endDate, isReversed: typed.isReversed)
        }
        .modifier(DatePickerInputPadding())
        .onChange(of: start) { _ in choose(edited: .start) }
        .onChange(of: end) { _ in choose(edited: .end) }
        .onChange(of: range) { range in
            guard range != typed.range else { return }
            start = DatePickerEntry(range.start, locale: context.locale)
            end = DatePickerEntry(range.end, locale: context.locale)
        }
    }

    private func field(
        _ side: Side, _ entry: Binding<DatePickerEntry>, label: LocalizedStringResource, isReversed: Bool
    ) -> some View {
        let problem = entry.wrappedValue.problem(in: context)
            ?? (isReversed && edited == side ? context.words(context.strings.invalidRange) : nil)
        return DatePickerField(
            context: context, label: label, entry: entry, problem: problem,
            takesFocus: takesFocus && side == .start
        )
        .frame(maxWidth: .infinity)
    }

    private func choose(edited side: Side) {
        edited = side
        let typed = Self.range(start: start.day(in: context), end: end.day(in: context), edited: side).range
        if range != typed { range = typed }
    }

    /// What two dates come to. The wrong way round, the one that was typed last does not count.
    static func range(
        start: DatePickerDay?, end: DatePickerDay?, edited: Side
    ) -> (range: DatePickerRange, isReversed: Bool) {
        if let start, let end, start > end {
            return (edited == .end ? DatePickerRange(start: start) : .none, true)
        }
        // A last day by itself is not a range yet.
        return (start == nil ? .none : DatePickerRange(start: start, end: end), false)
    }
}

/// `InputTextFieldPadding`.
private struct DatePickerInputPadding: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 24)
            .padding(.top, 10)
    }
}

/// Writes the date again after every digit, with what stands between the parts, and keeps the caret where
/// it was. `DateOutputTransformation`.
///
/// SwiftUI has nothing like an output transformation. It does not show either that a binding has made
/// something else of what was typed, not until the field is left. So the platform's own field is told.
/// On iOS that has to be done at once: a keyboard that finds other text in the field a moment later
/// forgets the keys that were pressed in between.
@MainActor
final class DatePickerTyping: ObservableObject {
    /// What the binding was last told.
    var heard: String?
    /// What the field is to show, or nil while it is not this one that is typed in. It is handed what was
    /// typed if the binding has not been told of that yet.
    var write: ((_ typed: String?) -> String)?

    private var observer: NSObjectProtocol?
    #if os(macOS)
    /// What the last key came to.
    private var settled: (text: String, caret: Int, time: TimeInterval)?
    #endif

    init() {
        // `onReceive` is told later, when the next key may have been pressed already.
        observer = NotificationCenter.default.addObserver(
            forName: Self.didChange, object: nil, queue: nil
        ) { [weak self] note in
            MainActor.assumeIsolated { self?.changed(note) }
        }
    }

    deinit {
        observer.map(NotificationCenter.default.removeObserver)
    }

    private func changed(_ note: Notification) {
        guard write != nil, let field = PlatformField(note), let caret = field.caret else { return }
        let typed = field.text
        #if canImport(UIKit)
        settle(field, typed: typed, caret: caret)
        #else
        // Here SwiftUI writes to the field once more after the binding has changed, and that puts the
        // caret at the end.
        DispatchQueue.main.async { self.settleLater(field, typed: typed, caret: caret) }
        #endif
    }

    #if os(macOS)
    /// On a busy Mac what SwiftUI writes is itself heard as a key, one that changed nothing and left the
    /// caret at the end. The caret stays where the key before it left it.
    private func settleLater(_ field: PlatformField, typed: String, caret: Int) {
        let now = ProcessInfo.processInfo.systemUptime
        let isEcho = settled.map { $0.text == typed && caret == typed.count && now - $0.time < 0.5 } ?? false
        settle(field, typed: typed, caret: isEcho ? settled?.caret ?? caret : caret)
        settled = field.caret.map { (field.text, $0, now) }
    }
    #endif

    private func settle(_ field: PlatformField, typed: String, caret: Int) {
        guard let text = write?(typed == heard ? nil : typed) else { return }
        heard = nil
        if field.text != text { field.text = text }
        field.caret = Self.caret(caret, in: typed, for: text)
    }

    /// Where the caret goes in `text`, which was made from what was typed with the caret there: behind as
    /// many digits as it was, less those that were not taken.
    static func caret(_ caret: Int, in typed: String, for text: String) -> Int {
        guard caret < typed.count else { return text.count }
        let before = typed.prefix(caret).filter(\.isWholeNumber).count
        let lost = typed.filter(\.isWholeNumber).count - text.filter(\.isWholeNumber).count
        var left = before - max(lost, 0)
        // Either side of a stroke is behind as many digits. It stays on the side it is on.
        if text.count >= caret, text.prefix(caret).filter(\.isWholeNumber).count == left { return caret }
        for (offset, character) in text.enumerated() {
            if left <= 0 { return offset }
            if character.isWholeNumber { left -= 1 }
        }
        return text.count
    }

    #if canImport(UIKit)
    private static let didChange = UITextField.textDidChangeNotification

    @MainActor
    private struct PlatformField {
        let field: UITextField

        init?(_ note: Notification) {
            guard let field = note.object as? UITextField, field.isFirstResponder, field.markedTextRange == nil
            else { return nil }
            self.field = field
        }

        var text: String {
            get { field.text ?? "" }
            nonmutating set { field.text = newValue }
        }

        /// How many characters in, or nil while there is a selection.
        var caret: Int? {
            get {
                guard let selection = field.selectedTextRange, selection.isEmpty else { return nil }
                return field.offset(from: field.beginningOfDocument, to: selection.start)
            }
            nonmutating set {
                guard let newValue, let caret = field.position(from: field.beginningOfDocument, offset: newValue)
                else { return }
                field.selectedTextRange = field.textRange(from: caret, to: caret)
            }
        }
    }
    #else
    private static let didChange = NSControl.textDidChangeNotification

    @MainActor
    private struct PlatformField {
        let editor: NSTextView

        init?(_ note: Notification) {
            guard let editor = note.userInfo?["NSFieldEditor"] as? NSTextView, !editor.hasMarkedText()
            else { return nil }
            self.editor = editor
        }

        var text: String {
            get { editor.string }
            nonmutating set { editor.string = newValue }
        }

        var caret: Int? {
            get { editor.selectedRange().length == 0 ? editor.selectedRange().location : nil }
            nonmutating set { if let newValue { editor.setSelectedRange(NSRange(location: newValue, length: 0)) } }
        }
    }
    #endif
}
