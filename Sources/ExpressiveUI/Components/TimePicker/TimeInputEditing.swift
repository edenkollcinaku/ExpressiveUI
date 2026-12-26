import Foundation

// Ported from `TimeInputTransformation` in Compose Material3's `TimePicker.kt`.

/// What becomes of the text of a field when a key has been pressed in it.
///
/// Compose's transformation sees the edit itself. A SwiftUI field only says what its text has become, and
/// where the two differ is enough to tell the rest.
struct TimeInputEdit: Equatable {
    /// What the field is to say, which is what it said before for an edit that is turned down.
    var text: String
    /// The hour from 0 to 23, or the minute, or neither: 45 is taken as it is typed, and shown to be wrong.
    /// Nil if nothing has been entered.
    var value: Int?
    /// Turned down for being too long, which the reader is told of. A letter is passed over in silence.
    var isRejected = false
    /// The hour is complete: the minute is next.
    var isComplete = false

    /// `MaxValueForTextField` and `length > 2` say the same thing.
    private static let maxDigits = 2

    init(
        from old: String, to new: String, in field: ExpressiveTimePickerSelection, is24Hour: Bool, isPM: Bool
    ) {
        text = old
        guard !new.isEmpty else {
            text = ""
            value = field == .hour && !is24Hour && isPM ? 12 : 0
            return
        }

        // `isDigit()`, which has the digits of every script. A keypad types those of its own.
        var digits = new.compactMap(\.wholeNumberValue)
        guard digits.count == new.count, digits.allSatisfy({ $0 < 10 }) else { return }
        text = new

        if old.count == Self.maxDigits, new.count == old.count + 1, let typed = Self.insertion(from: old, to: new) {
            // A third digit starts the number again, wherever in it the caret is.
            digits = [typed.wholeNumberValue ?? 0]
            text = String(typed)
        }
        guard digits.count <= Self.maxDigits else {
            text = old
            isRejected = true
            return
        }

        let number = digits.reduce(0) { $0 * 10 + $1 }
        guard field == .hour else {
            value = number
            return
        }
        let hour = Self.hour(number, is24Hour: is24Hour, isPM: isPM)
        value = hour
        let isHour = is24Hour ? 0...23 ~= hour : (isPM ? 12...23 : 0...11) ~= hour
        // There is no hour of the 12 that starts with any of these but the hour itself.
        let isOneDigitHour = !is24Hour && 2...9 ~= number && !Self.isShortened(old, to: new)
        isComplete = isHour && (digits.count == Self.maxDigits || isOneDigitHour)
    }

    /// The hour that a number stands for in this half of the day.
    private static func hour(_ number: Int, is24Hour: Bool, isPM: Bool) -> Int {
        if is24Hour { return number }
        if number == 12 { return isPM ? 12 : 0 }
        return isPM ? number + 12 : number
    }

    /// Whether nothing was typed, only taken away. A digit typed over a selection leaves less than there
    /// was as well.
    private static func isShortened(_ old: String, to new: String) -> Bool {
        var rest = old[...]
        for character in new {
            guard let index = rest.firstIndex(of: character) else { return false }
            rest = rest[rest.index(after: index)...]
        }
        return new.count < old.count
    }

    /// The one character that is in `new` and not in `old`.
    private static func insertion(from old: String, to new: String) -> Character? {
        let new = Array(new)
        return new.indices.first { index in
            var rest = new
            rest.remove(at: index)
            return rest == Array(old)
        }
        .map { new[$0] }
    }
}
