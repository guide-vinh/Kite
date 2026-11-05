import CoreKit
import EditorKit

/// The lines the Find in Files preview shows around a match: up to `context` lines above and below the match line,
/// clamped to the file, with syntax tokens when the file is highlighted (the editor's rule: not above the editable
/// size). The match ranges are kept only while the match line still reads as the search found it. Pure.
struct FindPreviewExcerpt: Equatable, Sendable {
    let relativePath: String
    /// The match's 1-based line number.
    let matchLine: Int
    /// The shown lines, ascending; one of them is `matchLine`.
    let lines: [FindPreviewLine]
    /// The matches on the match line (UTF-16 ranges into its text); empty when the line changed since the search.
    let matchRanges: [Range<Int>]

    /// The 1-based lines shown for a match on `matchLine` in a file of `lineCount` lines; `nil` when the line is
    /// not in the file (it changed since the search).
    static func lineRange(matchLine: Int, lineCount: Int, context: Int) -> ClosedRange<Int>? {
        guard matchLine >= 1, matchLine <= lineCount else {
            return nil
        }
        return max(1, matchLine - context) ... min(lineCount, matchLine + context)
    }

    /// The excerpt of `lines` (the file's lines without line breaks) around `match`. `tokenizer` (the file's
    /// language; `nil` for no colours) lexes from the file's start, so a block comment or a multi-line string opened
    /// above the excerpt colours its lines correctly. `nil` when the match line is no longer in the file.
    static func make(
        lines: [String],
        match: ContentSearchMatch,
        context: Int,
        tokenizer: (any SyntaxTokenizer)?
    ) -> FindPreviewExcerpt? {
        guard let range = lineRange(matchLine: match.line, lineCount: lines.count, context: context) else {
            return nil
        }
        var state = LineState.normal
        var shown: [FindPreviewLine] = []
        for number in 1 ... range.upperBound {
            let text = lines[number - 1]
            var tokens: [SyntaxToken] = []
            if let tokenizer {
                let result = tokenizer.tokenize(line: text, startState: state)
                state = result.endState
                tokens = result.tokens
            }
            if range.contains(number) {
                shown.append(FindPreviewLine(number: number, text: text, tokens: tokens))
            }
        }
        let isUnchanged = lines[match.line - 1] == match.lineText
        return FindPreviewExcerpt(
            relativePath: match.relativePath,
            matchLine: match.line,
            lines: shown,
            matchRanges: isUnchanged ? match.matchRanges : []
        )
    }

    /// `text` split into lines without their breaks: `\n`, or `\r\n` in a mixed-ending file (one `Character`).
    static func lines(of text: String) -> [String] {
        text.split(omittingEmptySubsequences: false) { $0 == "\n" || $0 == "\r\n" }.map(String.init)
    }
}
