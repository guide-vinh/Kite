import Foundation
import SwiftUI

/// Text with highlighted parts for Quick Open rows and Find in Files snippets. The searchers report positions as
/// UTF-16 offsets; this turns them into `AttributedString` ranges. Pure.
enum HighlightedText {
    /// `text` with `highlight` merged into the characters `utf16Ranges` cover (a bound inside a character covers the
    /// whole character; out-of-range parts are ignored).
    static func attributed(
        _ text: String,
        utf16Ranges: [Range<Int>],
        highlight: AttributeContainer
    ) -> AttributedString {
        var attributed = AttributedString(text)
        for range in utf16Ranges where !range.isEmpty {
            let characters = CharacterColumn.characterRange(of: range, in: text)
            guard !characters.isEmpty, let target = Range(characters, in: attributed) else { continue }
            attributed[target].mergeAttributes(highlight)
        }
        return attributed
    }

    /// Sorted single UTF-16 offsets (Quick Open's matched characters) as ranges, adjacent offsets merged:
    /// `[0, 1, 2, 5]` → `[0..<3, 5..<6]`.
    static func ranges(fromOffsets offsets: [Int]) -> [Range<Int>] {
        var ranges: [Range<Int>] = []
        for offset in offsets.sorted() {
            if let last = ranges.last, last.upperBound == offset {
                ranges[ranges.count - 1] = last.lowerBound ..< offset + 1
            } else if ranges.last?.contains(offset) != true {
                ranges.append(offset ..< offset + 1)
            }
        }
        return ranges
    }
}
