import Foundation

/// Converts Find in Files positions — UTF-16 offsets, as the searchers and `NSRange` count — to the units of
/// `WorkspaceViewModel.open(url:line:column:length:)`: characters (grapheme clusters, Swift `Character`). Pure.
///
/// In "👍🏽é x", the emoji is 4 UTF-16 units and "é" written as e + U+0301 is 2, each one character: UTF-16 offset 7
/// ("x") is character offset 3.
enum CharacterColumn {
    /// A 1-based character column and a character length.
    struct Location: Equatable, Sendable {
        let column: Int
        let length: Int
    }

    /// The 1-based character column and character length covered by `utf16Range` in `line`. A bound inside a
    /// character rounds outwards (the lower bound down to the character's start, the upper bound up to its end), so
    /// the selection covers every character the range touches. Bounds past the end clamp to the end of the line.
    static func location(of utf16Range: Range<Int>, in line: String) -> Location {
        var charactersBefore = 0 // characters ending at or before the lower bound
        var charactersTouched = 0 // characters starting before the upper bound
        var offset = 0
        for character in line {
            let next = offset + character.utf16.count
            if next <= utf16Range.lowerBound {
                charactersBefore += 1
            }
            if offset < utf16Range.upperBound {
                charactersTouched += 1
            }
            offset = next
        }
        return Location(column: charactersBefore + 1, length: max(charactersTouched - charactersBefore, 0))
    }

    /// The `String.Index` range of the characters `utf16Range` covers in `line` (rounded like `location(of:in:)`).
    static func characterRange(of utf16Range: Range<Int>, in line: String) -> Range<String.Index> {
        let location = location(of: utf16Range, in: line)
        let lower = line.index(line.startIndex, offsetBy: location.column - 1, limitedBy: line.endIndex)
            ?? line.endIndex
        let upper = line.index(lower, offsetBy: location.length, limitedBy: line.endIndex) ?? line.endIndex
        return lower ..< upper
    }
}
