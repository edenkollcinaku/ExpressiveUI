// Ported from Compose Foundation's `OffsetMappingCalculator`, `TransformedTextFieldState` and
// `TextFieldBuffer`. Copyright 2023 The Android Open Source Project, Apache License 2.0.

import SwiftUI

/// Changes how a text field shows its text, and not the text. Compose's `OutputTransformation`.
///
/// ```swift
/// extension ExpressiveOutputTransformation {
///     static var cardNumber: Self {
///         Self { text in
///             for index in [4, 9, 14] where text.count > index { text.insert(" ", at: index) }
///         }
///     }
/// }
///
/// ExpressiveTextField("Card number", text: $number, outputTransformation: .cardNumber)
/// ```
///
/// The binding holds `12345678` and the field shows `1234 5678`. The field knows from the changes you
/// make which part of what it shows is really there, so the caret, a deletion and a paste land where
/// they should. That is why you are handed a buffer to edit, and not a string to answer with another.
///
/// It runs whenever the text is shown, always on what the binding holds, so it should do nothing else.
public struct ExpressiveOutputTransformation {
    let transform: (inout ExpressiveTextFieldBuffer) -> Void

    public init(_ transform: @escaping (_ text: inout ExpressiveTextFieldBuffer) -> Void) {
        self.transform = transform
    }
}

/// The text a field is about to show, for an ``ExpressiveOutputTransformation`` to change. Compose's
/// `TextFieldBuffer`.
///
/// Positions are counted in characters from 0, and each change moves those after it. One that is out
/// of the text is brought to its nearest end.
public struct ExpressiveTextFieldBuffer {
    /// The text with the changes made so far.
    public private(set) var text: String
    private(set) var mapping = ExpressiveTextMapping()

    init(_ text: String) {
        self.text = text
    }

    public var count: Int { text.count }

    public mutating func insert(_ inserted: String, at position: Int) {
        replace(position..<position, with: inserted)
    }

    public mutating func append(_ appended: String) {
        insert(appended, at: count)
    }

    public mutating func delete(_ range: Range<Int>) {
        replace(range, with: "")
    }

    public mutating func replace(_ range: Range<Int>, with replacement: String) {
        let count = count
        let lower = min(max(range.lowerBound, 0), count), upper = min(max(range.upperBound, 0), count)
        let start = text.index(text.startIndex, offsetBy: lower)
        let end = text.index(start, offsetBy: upper - lower)
        mapping.record(
            at: start.utf16Offset(in: text), removed: text.utf16.distance(from: start, to: end),
            inserted: replacement.utf16.count
        )
        text.replaceSubrange(start..<end, with: replacement)
    }
}

/// Follows a position through the changes a transformation made, both ways. Compose's
/// `OffsetMappingCalculator`, in the same UTF-16 units, which are also UIKit's and AppKit's.
///
/// Where a change leaves it open which position is meant, the answer is a range: every place in an
/// inserted " " or ") " belongs to the one position it was inserted at.
struct ExpressiveTextMapping: Equatable {
    private struct Change: Equatable {
        let position: Int
        let removed: Int
        let inserted: Int
    }

    private var changes: [Change] = []

    mutating func record(at position: Int, removed: Int, inserted: Int) {
        // One for one, and nothing for nothing, move no position.
        if removed < 2, removed == inserted { return }
        changes.append(Change(position: position, removed: removed, inserted: inserted))
    }

    /// `mapFromSource`.
    func shown(_ position: Int) -> ClosedRange<Int> {
        changes.reduce(position...position) { range, change in
            Self.follow(range, at: change.position, from: change.removed, to: change.inserted)
        }
    }

    /// `mapFromDest`.
    func held(_ position: Int) -> ClosedRange<Int> {
        changes.reversed().reduce(position...position) { range, change in
            Self.follow(range, at: change.position, from: change.inserted, to: change.removed)
        }
    }

    private static func follow(
        _ range: ClosedRange<Int>, at start: Int, from oldLength: Int, to newLength: Int
    ) -> ClosedRange<Int> {
        let lower = step(range.lowerBound, at: start, from: oldLength, to: newLength)
        let upper = step(range.upperBound, at: start, from: oldLength, to: newLength)
        return min(lower.lowerBound, upper.lowerBound)...max(lower.upperBound, upper.upperBound)
    }

    /// `mapStep`.
    private static func step(
        _ position: Int, at start: Int, from oldLength: Int, to newLength: Int
    ) -> ClosedRange<Int> {
        if position < start { return position...position }
        if position == start { return start...(oldLength == 0 ? start + newLength : start) }
        if position < start + oldLength { return start...(start + newLength) }
        let moved = position - oldLength + newLength
        return moved...moved
    }
}

/// What a field holds, what it shows for it, and the way from one to the other. Positions are in
/// UTF-16 units.
struct ExpressiveShownText: Equatable {
    /// The text in the binding.
    let held: String
    /// The text on the screen.
    let shown: String
    private let mapping: ExpressiveTextMapping

    init(_ held: String, _ transformation: ExpressiveOutputTransformation) {
        var buffer = ExpressiveTextFieldBuffer(held)
        transformation.transform(&buffer)
        self.held = held
        shown = buffer.text
        mapping = buffer.mapping
    }

    /// `mapFromTransformed`.
    func held(_ range: Range<Int>) -> Range<Int> {
        let lower = mapping.held(range.lowerBound), upper = mapping.held(range.upperBound)
        return min(lower.lowerBound, upper.lowerBound)..<max(lower.upperBound, upper.upperBound)
    }

    /// `mapToTransformed`. A position next to something inserted is put in front of it, which is
    /// `WedgeAffinity.Start`: the next character typed goes there, and the insertion is only in the way
    /// once there is something behind it.
    func shown(_ range: Range<Int>) -> Range<Int> {
        let lower = mapping.shown(range.lowerBound).lowerBound
        return lower..<max(mapping.shown(range.upperBound).lowerBound, lower)
    }

    /// The nearest place to `position` that a caret may stand in: either side of what was inserted, and
    /// never inside it. One that comes `from` either side goes across.
    func caretPosition(nearest position: Int, from last: Int? = nil) -> Int {
        let held = mapping.held(position)
        let lower = mapping.shown(held.lowerBound).lowerBound, upper = mapping.shown(held.upperBound).upperBound
        // A position between two characters that were there all along is as good as any.
        guard lower < position, position < upper else { return position }
        if last == lower { return upper }
        if last == upper { return lower }
        return position - lower < upper - position ? lower : upper
    }

    /// What typing did to the text on the screen, done to the text in the binding.
    ///
    /// The platform's field edits what it shows and tells of it afterwards, so the change is read off the
    /// two texts and the caret, which stands at the end of whatever was put in. Characters that were only
    /// ever shown cannot be deleted. To try moves the caret in front of them, as on Android.
    func edited(to typed: String, caret: Int) -> (held: String, caret: Int) {
        let old = Array(shown.utf16), new = Array(typed.utf16)
        let caret = min(max(caret, 0), new.count)

        // Everything behind the caret is as it was. If it is not, the caret has nothing to do with the
        // change, and the two texts alone have to do.
        var tail = min(new.count - caret, old.count)
        if new.count - caret > old.count || old.suffix(tail) != new.suffix(tail) { tail = 0 }
        var start = 0
        let mostAlike = min(old.count, new.count) - tail
        while start < mostAlike, old[start] == new[start] { start += 1 }
        let mostLeft = min(old.count, new.count) - start
        while tail < mostLeft, old[old.count - tail - 1] == new[new.count - tail - 1] { tail += 1 }
        // Not through the middle of an emoji.
        if start > 0, UTF16.isLeadSurrogate(new[start - 1]) { start -= 1 }
        if tail > 0, UTF16.isTrailSurrogate(new[new.count - tail]) { tail -= 1 }

        let changed = held(start..<(old.count - tail))
        let replacement = new[start..<(new.count - tail)]
        var result = Array(held.utf16)
        result.replaceSubrange(changed, with: replacement)

        let end = start + replacement.count
        let position: Int
        if caret == end {
            position = changed.lowerBound + replacement.count
        } else if caret > end {
            let old = caret - new.count + old.count
            position = held(old..<old).lowerBound + result.count - held.utf16.count
        } else {
            position = held(min(caret, start)..<min(caret, start)).lowerBound
        }
        return (String(decoding: result, as: UTF16.self), min(max(position, 0), result.count))
    }

    /// Where a caret at `caret` goes when something else changes the text around it: a binding that
    /// tidies what it is given, or the app.
    static func caret(_ caret: Int, from old: String, to new: String) -> Int {
        let before = Array(old.utf16), after = Array(new.utf16)
        let caret = min(max(caret, 0), before.count)
        let tail = before[caret...]
        if after.count >= tail.count, after.suffix(tail.count) == tail { return after.count - tail.count }
        return min(caret, after.count)
    }
}
