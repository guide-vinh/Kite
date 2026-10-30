@testable import EditorKit
import Testing

/// Helpers shared by the tokenizer tests.
enum TokenAssertions {
    /// The UTF-16 range of the first occurrence of `needle` in `line`.
    static func range(of needle: String, in line: String) -> Range<Int>? {
        let haystack = Array(line.utf16)
        let target = Array(needle.utf16)
        guard !target.isEmpty, target.count <= haystack.count else {
            return nil
        }
        for start in 0 ... haystack.count - target.count
            where haystack[start ..< start + target.count].elementsEqual(target)
        {
            return start ..< start + target.count
        }
        return nil
    }

    /// A token covers exactly the first occurrence of `needle` with `role`.
    static func has(_ result: SyntaxLineResult, _ needle: String, _ role: SyntaxTokenRole, in line: String) -> Bool {
        guard let range = range(of: needle, in: line) else {
            return false
        }
        return result.tokens.contains(SyntaxToken(range: range, role: role))
    }

    /// The text of every token with `role`.
    static func texts(_ result: SyntaxLineResult, role: SyntaxTokenRole, in line: String) -> [String] {
        let units = Array(line.utf16)
        return result.tokens.filter { $0.role == role }.map { String(decoding: units[$0.range], as: UTF16.self) }
    }

    /// Ranges are non-empty, in bounds, sorted and non-overlapping.
    static func expectWellFormed(
        _ result: SyntaxLineResult,
        line: String,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let length = line.utf16.count
        var previousEnd = 0
        for token in result.tokens {
            #expect(!token.range.isEmpty, sourceLocation: sourceLocation)
            #expect(token.range.lowerBound >= previousEnd, sourceLocation: sourceLocation)
            #expect(token.range.upperBound <= length, sourceLocation: sourceLocation)
            previousEnd = token.range.upperBound
        }
    }

    /// Tokenizes `lines` in order, threading the state; returns each line's result.
    static func tokenize(_ lines: [String], language: SyntaxLanguage) -> [SyntaxLineResult] {
        let tokenizer = language.tokenizer
        var state = LineState.normal
        return lines.map { line in
            let result = tokenizer.tokenize(line: line, startState: state)
            state = result.endState
            return result
        }
    }
}
