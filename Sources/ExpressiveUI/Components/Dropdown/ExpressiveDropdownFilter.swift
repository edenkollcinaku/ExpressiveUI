import Foundation
import SwiftUI

/// Which options a field that can be typed in still offers, and which of their letters to underline.
///
/// Compose leaves this to the app. ``subsequence`` is what Material's sample does.
public struct ExpressiveDropdownFilter {
    /// The parts of `option` that match `text`, or nil to leave the option out.
    let match: (_ option: String, _ text: String) -> [Range<String.Index>]?

    /// - Parameter match: The parts of the option to underline, for the text that is in the field. Nil
    ///   leaves the option out, and no parts at all offers it as it is.
    public init(_ match: @escaping (_ option: String, _ text: String) -> [Range<String.Index>]?) {
        self.match = match
    }

    /// The letters that were typed, in that order, with anything between them: "an" finds "Android" and
    /// "Jelly Bean", whatever the case.
    public static let subsequence = ExpressiveDropdownFilter { option, text in
        var parts: [Range<String.Index>] = []
        var rest = option.startIndex
        for letter in text {
            guard let part = option.range(
                of: String(letter), options: .caseInsensitive, range: rest..<option.endIndex
            ) else { return nil }
            if let last = parts.last, last.upperBound == part.lowerBound {
                parts[parts.count - 1] = last.lowerBound..<part.upperBound
            } else {
                parts.append(part)
            }
            rest = part.upperBound
        }
        return parts
    }

    /// Every option, whatever is typed.
    public static let none = ExpressiveDropdownFilter { _, _ in [] }

    /// The option as it is drawn, or nil if it is left out.
    func label(for option: String, matching text: String) -> AttributedString? {
        guard let parts = match(option, text) else { return nil }
        var label = AttributedString()
        var rest = option.startIndex
        for part in parts where part.lowerBound >= rest {
            var underlined = AttributedString(option[part])
            underlined.underlineStyle = .single
            label += AttributedString(option[rest..<part.lowerBound]) + underlined
            rest = part.upperBound
        }
        return label + AttributedString(option[rest...])
    }
}
