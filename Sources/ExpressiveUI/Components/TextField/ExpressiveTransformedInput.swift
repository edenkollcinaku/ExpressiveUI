import SwiftUI

/// The input of a text field with an ``ExpressiveOutputTransformation``: a platform field that shows one
/// text while the binding holds another.
///
/// A platform field only tells of a change once it has made it, to the text it shows. So every change is
/// worked out again on the text that is held, and the field is then given what it should be showing, and
/// its caret, before the next frame. SwiftUI leaves the text alone that is being typed in, and has no say
/// over the caret before iOS 18, so both go to the platform's view directly.
struct ExpressiveTransformedInput: View {
    let text: Binding<String>
    let transformation: ExpressiveOutputTransformation
    let axis: Axis
    let selection: ExpressiveTextFieldSelection?

    @State private var editor = ExpressiveTransformedEditor()

    var body: some View {
        ExpressivePlatformInput(text: shown, axis: axis, selection: shownSelection)
            .background {
                ExpressiveOnScreen { ExpressiveFieldFinder(input: self, editor: editor) }.accessibilityHidden(true)
            }
            .onReceive(NotificationCenter.default.publisher(for: .NSUndoManagerDidUndoChange)) {
                undone($0, isRedo: false)
            }
            .onReceive(NotificationCenter.default.publisher(for: .NSUndoManagerDidRedoChange)) {
                undone($0, isRedo: true)
            }
    }

    /// What the binding holds, and what to show for it.
    fileprivate var wanted: ExpressiveShownText { ExpressiveShownText(text.wrappedValue, transformation) }

    private var shown: Binding<String> {
        Binding {
            editor.unfinished ?? wanted.shown
        } set: {
            editor.typed($0, in: self)
        }
    }

    private var shownSelection: ExpressiveTextFieldSelection? {
        guard #available(iOS 18.0, macOS 15.0, *) else { return nil }
        // Asked for even if the caller does not want to know: it is how the caret is kept out of what was
        // inserted.
        return ExpressiveTextFieldSelection(
            Binding {
                editor.shownSelection(for: selection?.binding?.wrappedValue)
            } set: {
                editor.selected($0, in: self)
            }
        )
    }

    private func undone(_ notification: Notification, isRedo: Bool) {
        guard let manager = notification.object as? UndoManager else { return }
        // It is still at it when it says so.
        DispatchQueue.main.async { editor.undone(by: manager, isRedo: isRedo, in: self) }
    }
}

/// SwiftUI's own text field, bare. The placeholder is drawn by the decoration: the platform's cannot fade
/// in behind the label.
struct ExpressivePlatformInput: View {
    let text: Binding<String>
    let axis: Axis
    var selection: ExpressiveTextFieldSelection?

    var body: some View {
        field
            .textFieldStyle(.plain)
            // How many lines are shown is the layout's business. The platform's own count leaves
            // out the leading, and shows two lines and a bit of a field asked for three.
            .lineLimit(1...)
    }

    @ViewBuilder
    private var field: some View {
        if #available(iOS 18.0, macOS 15.0, *), let selection = selection?.binding {
            TextField(text: text, selection: placed(selection), axis: axis) { EmptyView() }
        } else {
            TextField(text: text, axis: axis) { EmptyView() }
        }
    }

    @available(iOS 18.0, macOS 15.0, *)
    private func placed(_ selection: Binding<TextSelection?>) -> Binding<TextSelection?> {
        Binding {
            selection.wrappedValue?.inUTF16(of: text.wrappedValue)
        } set: {
            selection.wrappedValue = $0
        }
    }
}

/// A `Binding<TextSelection?>`, a type that cannot be written down where it does not exist yet.
struct ExpressiveTextFieldSelection {
    private let storage: Any

    @available(iOS 18.0, macOS 15.0, *)
    init(_ binding: Binding<TextSelection?>) {
        storage = binding
    }

    @available(iOS 18.0, macOS 15.0, *)
    var binding: Binding<TextSelection?>? { storage as? Binding<TextSelection?> }
}

/// An index counts in UTF-16 if it comes from the platform and in UTF-8 if it comes from a Swift string, and
/// does not say which. Here offsets are in UTF-16 units and indices are made to count in them too.
@available(iOS 18.0, macOS 15.0, *)
extension TextSelection {
    init(_ range: Range<Int>, in text: String) {
        self.init(range: Self.index(range.lowerBound, in: text)..<Self.index(range.upperBound, in: text))
    }

    /// From the start of the first range to the end of the last, or the end of the text if that is shorter.
    func bounds(in text: String) -> Range<Int> {
        switch indices {
        case let .selection(range):
            return Self.offsets(range, in: text)
        case let .multiSelection(ranges):
            guard let first = ranges.ranges.first, let last = ranges.ranges.last else { return 0..<0 }
            return Self.offsets(first.lowerBound..<last.upperBound, in: text)
        @unknown default:
            return 0..<0
        }
    }

    /// The selection of another text that goes with this one of `old`, each range of it moved by `move`.
    func moved(from old: String, to new: String, _ move: (Range<Int>) -> Range<Int>) -> TextSelection {
        mapped { range in
            let range = move(Self.offsets(range, in: old))
            return Self.index(range.lowerBound, in: new)..<Self.index(range.upperBound, in: new)
        }
    }

    /// The same places, for SwiftUI. It takes every index for one that counts in UTF-16, and one that does not
    /// ends up too far on as soon as there is an accent in front of it.
    ///
    /// A selection is set before the text it is of, so one that is past the end is left where it is.
    func inUTF16(of text: String) -> TextSelection {
        let difference = text.utf8.count - text.utf16.count
        guard difference > 0 else { return self }
        let longer = text + String(repeating: " ", count: difference)
        func index(_ index: String.Index) -> String.Index {
            Self.offset(index, in: text).map { Self.index($0, in: longer) } ?? index
        }
        return mapped { index($0.lowerBound)..<index($0.upperBound) }
    }

    private func mapped(_ transform: (Range<String.Index>) -> Range<String.Index>) -> TextSelection {
        switch indices {
        case let .selection(range): return TextSelection(range: transform(range))
        case let .multiSelection(ranges): return TextSelection(ranges: RangeSet(ranges.ranges.map(transform)))
        @unknown default: return self
        }
    }

    private static func offsets(_ range: Range<String.Index>, in text: String) -> Range<Int> {
        let end = text.utf16.count
        let lower = offset(range.lowerBound, in: text) ?? end, upper = offset(range.upperBound, in: text) ?? end
        return min(lower, end)..<min(upper, end)
    }

    /// Nil if the text ends before `index`, whatever that counts in. An index that is too far on for what it
    /// counts in is a crash, so the text is given as many spaces as the two counts differ by. Then it has room
    /// for either, and the answer may be in them.
    private static func offset(_ index: String.Index, in text: String) -> Int? {
        var text = text
        text.makeContiguousUTF8()
        guard index <= text.endIndex else { return nil }
        text += String(repeating: " ", count: text.utf8.count - text.utf16.count)
        return text.utf16.distance(from: text.startIndex, to: index)
    }

    private static func index(_ offset: Int, in text: String) -> String.Index {
        String.Index(utf16Offset: min(max(offset, 0), text.utf16.count), in: String(NSString(string: text)))
    }
}

/// Keeps a platform field and the text it stands for in step.
@MainActor
final class ExpressiveTransformedEditor {
    /// What the field is showing, and for what.
    private var current: ExpressiveShownText? {
        didSet { if let current { past = past.suffix(499) + [current] } }
    }
    /// The end of the selection, in the text that is held.
    private var caret = 0
    /// Typing that has not been given its proper form yet. An input method would be cut off if its marked text
    /// were changed, so that waits until it is finished.
    private var typing: Typing?
    /// While the field is being changed from here, and tells of it as if someone had typed.
    private var isPutting = false
    /// What has been on the screen, and for what. An undo brings back the text, and not what was typed to get
    /// there.
    private var past: [ExpressiveShownText] = []
    /// The selection as it was last reported, and as the field has it. They differ behind a space that is
    /// only shown: the caret may stand there, and the text that is held has no such place.
    private var reported: (held: Any, shown: Any)?

    fileprivate weak var finder: ExpressivePlatformField.View?
    private var field: ExpressivePlatformField?

    private struct Typing {
        /// What was there before it.
        let start: ExpressiveShownText
        let typed: String
        /// What that makes of the text, and what the binding made of it in turn.
        let held: String
        var kept: String
        let selection: Range<Int>?
    }

    var unfinished: String? { typing?.typed }

    /// The field has changed its text.
    func typed(_ typed: String, in input: ExpressiveTransformedInput) {
        guard !isPutting else { return }
        let field = findField()
        // An undo comes in steps, and is looked at when it is over.
        if let field, field.isUndoing { return }
        let start = typing?.start ?? current ?? input.wanted
        // SwiftUI also says so when nothing has changed, as the field takes the focus.
        guard typed != start.shown || typing != nil else { return }

        var held = start.held
        if typed != start.shown {
            (held, caret) = start.edited(to: typed, caret: field?.selection?.upperBound ?? typed.utf16.count)
        }
        typing = Typing(start: start, typed: typed, held: held, kept: held, selection: field?.selection)
        input.text.wrappedValue = held
        typing?.kept = input.text.wrappedValue
        if #available(iOS 18.0, macOS 15.0, *), let shown = field?.selection {
            reported = (TextSelection(caret..<caret, in: held), TextSelection(shown, in: typed))
        }
        if let field, field.isComposing {
            if #available(iOS 18.0, macOS 15.0, *) {
                input.selection?.binding?.wrappedValue = reported?.held as? TextSelection
            }
            return
        }
        #if canImport(UIKit)
        finish(in: input)
        #else
        // AppKit has not written down yet how to undo this. A change made now would come before it there, and
        // the two would be undone in the wrong order.
        DispatchQueue.main.async { [self] in
            if typing?.typed == typed { finish(in: input) }
        }
        #endif
    }

    private func finish(in input: ExpressiveTransformedInput) {
        guard let typing else { return }
        self.typing = nil
        // The binding may have made something else of it.
        let wanted = input.wanted, platform = field?.selection
        func caret(at position: Int) -> Int {
            let caret = typing.start.edited(to: typing.typed, caret: position).caret
            return ExpressiveShownText.caret(caret, from: typing.held, to: wanted.held)
        }
        let end = platform.map { caret(at: $0.upperBound) } ?? self.caret
        let start = platform.map { $0.isEmpty ? end : min(caret(at: $0.lowerBound), end) } ?? end
        self.caret = end
        let selection = wanted.shown(start..<end)
        put(wanted, selection: start..<end)
        if #available(iOS 18.0, macOS 15.0, *) {
            report(TextSelection(selection, in: wanted.shown), to: input.selection?.binding)
        }
        // UIKit puts the caret behind what it has pasted once more, and counts in the text it pasted into.
        guard platform != selection else { return }
        DispatchQueue.main.async { [self] in
            guard current == wanted, self.typing == nil, let field, field.selection == platform else { return }
            field.select(selection)
        }
    }

    /// The field has taken something back, or done it again. It brings back a text it has shown, so what was
    /// held for that is held again.
    func undone(by manager: UndoManager, isRedo: Bool, in input: ExpressiveTransformedInput) {
        guard typing == nil, let field = findField(), field.isEditing, field.undoManager === manager, let current,
              field.text != current.shown else { return }
        // What was typed and the form it was then given are two steps to AppKit. The text in between them was
        // never meant to be seen.
        func known() -> ExpressiveShownText? { past.last { $0.shown == field.text } }
        if known() == nil, isRedo ? manager.canRedo : manager.canUndo {
            if isRedo { manager.redo() } else { manager.undo() }
        }
        guard let known = known() else { return typed(field.text, in: input) }
        isPutting = true
        field.tellOfChange()
        isPutting = false
        input.text.wrappedValue = known.held
        let selection = field.selection ?? 0..<0
        let wanted = input.wanted
        if wanted.shown == field.text { self.current = wanted } else { put(wanted, selection: known.held(selection)) }
        if #available(iOS 18.0, macOS 15.0, *) {
            report(TextSelection(field.selection ?? selection, in: wanted.shown), to: input.selection?.binding)
        }
    }

    /// The view has been updated, and perhaps the text with it. Runs while SwiftUI is updating.
    fileprivate func update(_ input: ExpressiveTransformedInput) {
        let wanted = input.wanted, field = findField()
        if let typing {
            // An input method that is left in the middle of a word does not always say so. And if the app changes
            // the text it is working on, the app's is the one that counts, as on Android.
            let isChanged = wanted.held != typing.held && wanted.held != typing.kept
            guard let field, !field.isEditing || field.isComposing && isChanged else { return }
            DispatchQueue.main.async { [self] in
                isPutting = true
                field.stopComposing()
                isPutting = false
                finish(in: input)
            }
            return
        }
        guard wanted != current else { return }
        guard let old = current, let field, field.isEditing else {
            current = wanted
            reported = nil
            return
        }
        // Unless SwiftUI got there first, the field knows best where its caret is.
        if field.text == old.shown, let selection = field.selection { caret = old.held(selection).upperBound }
        caret = ExpressiveShownText.caret(caret, from: old.held, to: wanted.held)
        guard #available(iOS 18.0, macOS 15.0, *), let binding = input.selection?.binding else {
            put(wanted, selection: caret..<caret)
            reported = nil
            return
        }
        let asked = binding.wrappedValue
        let isNew = asked != nil && asked != reported?.held as? TextSelection
        let selection = isNew ? asked?.bounds(in: wanted.held) ?? 0..<0 : caret..<caret
        put(wanted, selection: selection)
        // The caller still has the selection of the text before, and cannot be told in the middle of an update.
        let shown = TextSelection(wanted.shown(selection), in: wanted.shown)
        reported = asked.map { ($0, shown) }
        DispatchQueue.main.async { [self] in
            if current == wanted, typing == nil { report(shown, to: binding) }
        }
    }

    private func put(_ text: ExpressiveShownText, selection: Range<Int>) {
        current = text
        guard let field else { return }
        isPutting = true
        field.show(text.shown, selection: text.shown(selection))
        isPutting = false
    }

    private func findField() -> ExpressivePlatformField? {
        if let field, field.isOnScreen { return field }
        field = finder.flatMap(ExpressivePlatformField.init(behind:))
        field?.leaveSpacesAlone()
        return field
    }

    // MARK: Selection

    @available(iOS 18.0, macOS 15.0, *)
    func shownSelection(for held: TextSelection?) -> TextSelection? {
        if let reported, typing != nil || held == nil || held == reported.held as? TextSelection {
            return reported.shown as? TextSelection
        }
        guard let held, let current else { return nil }
        return held.moved(from: current.held, to: current.shown, current.shown)
    }

    /// The caret has moved, or the selection.
    @available(iOS 18.0, macOS 15.0, *)
    func selected(_ selection: TextSelection?, in input: ExpressiveTransformedInput) {
        #if canImport(AppKit)
        // On a busy Mac the caret can be moved before what was typed has its form. It gets it now, or what is
        // typed next would be taken for the same change, along with everything in between.
        if !isPutting, let typing, let field = findField(), !field.isComposing, field.text == typing.typed,
           field.selection != typing.selection {
            return finish(in: input)
        }
        #endif
        if let typing, let held = reported?.held, let selection, findField()?.text == typing.typed {
            reported = (held, selection)
        }
        // Typing moves the caret first and changes the text after, and what follows from both is reported then.
        guard !isPutting, typing == nil, let current else { return }
        var selection = selection
        if let field = findField() {
            guard field.text == current.shown else { return }
            if let range = field.selection, range.isEmpty {
                let last = (reported?.shown as? TextSelection)?.bounds(in: current.shown)
                let position = current.caretPosition(nearest: range.lowerBound, from: last?.lowerBound)
                if position != range.lowerBound {
                    isPutting = true
                    field.select(position..<position)
                    isPutting = false
                    selection = TextSelection(position..<position, in: current.shown)
                }
            }
        }
        report(selection, to: input.selection?.binding)
    }

    @available(iOS 18.0, macOS 15.0, *)
    private func report(_ shown: TextSelection?, to binding: Binding<TextSelection?>?) {
        guard let shown, let current else {
            reported = nil
            binding?.wrappedValue = nil
            return
        }
        let held = shown.moved(from: current.shown, to: current.held, current.held)
        caret = held.bounds(in: current.held).upperBound
        reported = (held, shown)
        if let binding, binding.wrappedValue != held { binding.wrappedValue = held }
    }
}

// MARK: - The platform's view

/// Lies behind the field to tell which one it is.
private struct ExpressiveFieldFinder {
    let input: ExpressiveTransformedInput
    let editor: ExpressiveTransformedEditor

    @MainActor
    private func update(_ view: ExpressivePlatformField.View) {
        editor.finder = view
        editor.update(input)
    }
}

#if canImport(UIKit)
extension ExpressiveFieldFinder: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: UIView, context: Context) { update(view) }
}
#else
extension ExpressiveFieldFinder: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { NSView() }
    func updateNSView(_ view: NSView, context: Context) { update(view) }
}
#endif

/// The text field SwiftUI made, as far as it is needed here. Ranges are in UTF-16 units.
@MainActor
private struct ExpressivePlatformField {
    #if canImport(UIKit)
    typealias View = UIView
    typealias Input = UIView & UITextInput
    #else
    typealias View = NSView
    typealias Input = NSTextField
    #endif

    private weak var input: Input?

    /// The field that lies over `finder`: the nearest one in the tree in the same place.
    init?(behind finder: View) {
        let centre = CGPoint(x: finder.bounds.midX, y: finder.bounds.midY)

        func field(in view: View) -> Input? {
            if let input = Self.input(view), view.bounds.contains(view.convert(centre, from: finder)) { return input }
            return view.subviews.lazy.compactMap(field).first
        }

        var ancestor = finder.superview
        while let view = ancestor {
            if let input = field(in: view) {
                self.input = input
                return
            }
            ancestor = view.superview
        }
        return nil
    }

    var isOnScreen: Bool { input?.window != nil }
    var isUndoing: Bool { undoManager.map { $0.isUndoing || $0.isRedoing } ?? false }

    #if canImport(UIKit)
    private static func input(_ view: UIView) -> Input? { (view as? UITextField) ?? (view as? UITextView) }

    var isEditing: Bool { input?.isFirstResponder ?? false }
    var isComposing: Bool { input?.markedTextRange != nil }
    var undoManager: UndoManager? { input?.undoManager }

    var text: String {
        guard let input, let all = range(0..<Int.max) else { return "" }
        return input.text(in: all) ?? ""
    }

    var selection: Range<Int>? {
        guard let input, let range = input.selectedTextRange else { return nil }
        let start = input.offset(from: input.beginningOfDocument, to: range.start)
        return start..<max(input.offset(from: input.beginningOfDocument, to: range.end), start)
    }

    func tellOfChange() {}
    func stopComposing() { input?.unmarkText() }

    /// A word that is pasted gets a space on either side, by what is around it on the screen. The spaces there
    /// are not in the text, and nobody asked for more.
    func leaveSpacesAlone() {
        (input as? UITextField)?.smartInsertDeleteType = .no
        (input as? UITextView)?.smartInsertDeleteType = .no
    }

    func select(_ range: Range<Int>) {
        input?.selectedTextRange = self.range(range)
    }

    private func replace(_ range: Range<Int>, with text: String) {
        guard let input, let range = self.range(range) else { return }
        input.replace(range, withText: text)
    }

    private func range(_ range: Range<Int>) -> UITextRange? {
        guard let input else { return nil }
        let start = input.beginningOfDocument, end = input.endOfDocument
        return input.textRange(
            from: input.position(from: start, offset: range.lowerBound) ?? end,
            to: input.position(from: start, offset: range.upperBound) ?? end
        )
    }
    #else
    private static func input(_ view: NSView) -> Input? { view as? NSTextField }

    /// What is typed goes into this, and into the field itself when that is over.
    private var editor: NSTextView? { input?.currentEditor() as? NSTextView }

    var isEditing: Bool { editor != nil }
    var isComposing: Bool { editor?.hasMarkedText() ?? false }
    var undoManager: UndoManager? { editor?.undoManager }
    var text: String { editor?.string ?? input?.stringValue ?? "" }
    var selection: Range<Int>? { editor.flatMap { Range($0.selectedRange()) } }

    /// SwiftUI does not hear of an undo. It would put the same text in once more when it finds the binding
    /// changed, and that would be one more thing to undo and nothing left to do again.
    func tellOfChange() { editor?.didChangeText() }

    func stopComposing() { editor?.unmarkText() }

    /// AppKit only does it for a word that was also copied as one, and the editor to tell is that of every
    /// field in the window.
    func leaveSpacesAlone() {}

    func select(_ range: Range<Int>) {
        editor?.setSelectedRange(NSRange(range))
    }

    private func replace(_ range: Range<Int>, with text: String) {
        guard let editor, editor.shouldChangeText(in: NSRange(range), replacementString: text) else { return }
        editor.textStorage?.replaceCharacters(in: NSRange(range), with: text)
        editor.didChangeText()
        editor.breakUndoCoalescing()
    }
    #endif

    /// Changes no more of the text than is different, which is what the platform can undo.
    func show(_ shown: String, selection: Range<Int>) {
        let old = Array(text.utf16), new = Array(shown.utf16)
        if old != new {
            let shorter = min(old.count, new.count)
            var start = 0, tail = 0
            while start < shorter, old[start] == new[start] { start += 1 }
            while tail < shorter - start, old[old.count - tail - 1] == new[new.count - tail - 1] { tail += 1 }
            let changed = new[start..<(new.count - tail)]
            replace(start..<(old.count - tail), with: String(decoding: changed, as: UTF16.self))
            // One emoji for another may share half of itself, and half an emoji is no text.
            if text != shown { replace(0..<text.utf16.count, with: shown) }
        }
        if self.selection != selection { select(selection) }
    }
}
