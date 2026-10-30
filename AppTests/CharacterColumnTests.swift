import Foundation
@testable import Kite
import SwiftUI
import Testing

/// UTF-16 positions (what the searchers report) to characters (what `open(url:line:column:length:)` takes).
struct CharacterColumnTests {
    @Test func asciiOffsetsAreCharacterOffsets() {
        #expect(CharacterColumn.location(of: 4 ..< 7, in: "let foo = 1") == .init(column: 5, length: 3))
        #expect(CharacterColumn.location(of: 0 ..< 0, in: "abc") == .init(column: 1, length: 0))
    }

    /// An emoji with a skin tone (4 UTF-16 units) and "é" as e + U+0301 (2 units) are one character each.
    @Test func emojiAndCombiningMarksBeforeTheMatchCountAsOneCharacter() {
        let line = "👍🏽e\u{301} foo"
        #expect(line.utf16.count == 10)
        #expect(CharacterColumn.location(of: 7 ..< 10, in: line) == .init(column: 4, length: 3))
        // A match that is itself a combining sequence and an emoji: lengths in characters.
        #expect(CharacterColumn.location(of: 4 ..< 6, in: line) == .init(column: 2, length: 1))
        #expect(CharacterColumn.location(of: 0 ..< 4, in: line) == .init(column: 1, length: 1))
    }

    @Test func boundsInsideACharacterRoundOutwards() {
        let line = "a👍🏽b"
        // 1 ..< 3 starts at the emoji and ends inside it: the whole emoji.
        #expect(CharacterColumn.location(of: 1 ..< 3, in: line) == .init(column: 2, length: 1))
        // 2 ..< 6 starts inside the emoji and ends after "b".
        #expect(CharacterColumn.location(of: 2 ..< 6, in: line) == .init(column: 2, length: 2))
    }

    @Test func boundsPastTheEndClampToTheLine() {
        #expect(CharacterColumn.location(of: 2 ..< 9, in: "abc") == .init(column: 3, length: 1))
        #expect(CharacterColumn.location(of: 7 ..< 9, in: "abc") == .init(column: 4, length: 0))
    }

    @Test func characterRangeCoversTheSameCharacters() {
        let line = "👍🏽e\u{301} foo"
        let range = CharacterColumn.characterRange(of: 7 ..< 10, in: line)
        #expect(line[range] == "foo")
        #expect(line[CharacterColumn.characterRange(of: 4 ..< 5, in: line)] == "é")
    }
}
