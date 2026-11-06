import CoreKit

/// Turns parsed hunks into the rows of a diff (pure; run it off the main thread).
///
/// Unified rows keep the patch's order. Split rows pair each change block's i-th removed line with its i-th added
/// line; the longer side's extra lines face filler rows. Word emphasis applies to those same pairs. Syntax is lexed
/// per side (context and removed lines; context and added lines), starting afresh at each hunk: a comment opened above
/// a hunk is not known to it.
public enum DiffRowBuilder {
    /// One hunk's lines with tokens and emphasis, in patch order.
    private struct Prepared {
        var rows: [DiffRow]
        /// The change blocks: index ranges of removed rows and added rows.
        var blocks: [(removed: Range<Int>, added: Range<Int>)]
    }

    public static func document(hunks: [GitDiffHunk], language: SyntaxLanguage) -> DiffDocument {
        var unified: [DiffRow] = []
        var left: [DiffRow] = []
        var right: [DiffRow] = []
        let tokenizer = language.tokenizer
        for hunk in hunks {
            let header = DiffRow(kind: .hunk, text: headerText(of: hunk))
            let prepared = prepare(hunk, tokenizer: tokenizer)
            unified.append(header)
            unified.append(contentsOf: prepared.rows)
            left.append(header)
            right.append(header)
            appendSplit(prepared, left: &left, right: &right)
        }
        return DiffDocument(
            unified: DiffColumn(rows: unified),
            splitOld: DiffColumn(rows: left),
            splitNew: DiffColumn(rows: right),
            stats: DiffStats(hunks: hunks)
        )
    }

    /// `@@ -12,7 +12,9 @@ heading`, as git printed it.
    static func headerText(of hunk: GitDiffHunk) -> String {
        let range = "@@ -\(hunk.oldStart),\(hunk.oldCount) +\(hunk.newStart),\(hunk.newCount) @@"
        return hunk.heading.isEmpty ? range : "\(range) \(hunk.heading)"
    }

    private static func prepare(_ hunk: GitDiffHunk, tokenizer: any SyntaxTokenizer) -> Prepared {
        let tokens = lineTokens(of: hunk.lines, tokenizer: tokenizer)
        let blocks = changeBlocks(of: hunk.lines)
        var emphasis = [[Range<Int>]](repeating: [], count: hunk.lines.count)
        for block in blocks {
            for (removed, added) in zip(block.removed, block.added) {
                let spans = DiffWordEmphasis.spans(old: hunk.lines[removed].text, new: hunk.lines[added].text)
                emphasis[removed] = spans.old
                emphasis[added] = spans.new
            }
        }
        let rows = hunk.lines.indices.map { index in
            let line = hunk.lines[index]
            return DiffRow(
                kind: kind(of: line.kind), text: line.text, oldNumber: line.oldLineNumber,
                newNumber: line.newLineNumber, tokens: tokens[index], emphasis: emphasis[index]
            )
        }
        return Prepared(rows: rows, blocks: blocks)
    }

    private static func kind(of kind: GitDiffLineKind) -> DiffRow.Kind {
        switch kind {
        case .context: .context
        case .addition: .added
        case .deletion: .removed
        }
    }

    /// Each run of removed lines and the added lines right after it.
    private static func changeBlocks(of lines: [GitDiffLine]) -> [(removed: Range<Int>, added: Range<Int>)] {
        var blocks: [(removed: Range<Int>, added: Range<Int>)] = []
        var index = 0
        while index < lines.count {
            guard lines[index].kind != .context else {
                index += 1
                continue
            }
            let start = index
            while index < lines.count, lines[index].kind == .deletion {
                index += 1
            }
            let middle = index
            while index < lines.count, lines[index].kind == .addition {
                index += 1
            }
            blocks.append((start ..< middle, middle ..< index))
        }
        return blocks
    }

    /// Tokens per line: a context line takes the new side's; both sides carry their own multi-line state.
    private static func lineTokens(of lines: [GitDiffLine], tokenizer: any SyntaxTokenizer) -> [[SyntaxToken]] {
        var result = [[SyntaxToken]](repeating: [], count: lines.count)
        var oldState = LineState.normal
        var newState = LineState.normal
        for (index, line) in lines.enumerated() {
            guard line.text.utf16.count <= DiffLimits.maxAnalyzedLineLength else {
                continue
            }
            if line.kind != .addition {
                let lexed = tokenizer.tokenize(line: line.text, startState: oldState)
                oldState = lexed.endState
                result[index] = lexed.tokens
            }
            if line.kind != .deletion {
                let lexed = tokenizer.tokenize(line: line.text, startState: newState)
                newState = lexed.endState
                result[index] = lexed.tokens
            }
        }
        return result
    }

    private static func appendSplit(_ prepared: Prepared, left: inout [DiffRow], right: inout [DiffRow]) {
        var index = 0
        var blocks = prepared.blocks[...]
        while index < prepared.rows.count {
            guard let block = blocks.first, block.removed.lowerBound == index else {
                left.append(prepared.rows[index])
                right.append(prepared.rows[index])
                index += 1
                continue
            }
            blocks = blocks.dropFirst()
            let height = max(block.removed.count, block.added.count)
            left.append(contentsOf: padded(prepared.rows[block.removed], to: height))
            right.append(contentsOf: padded(prepared.rows[block.added], to: height))
            index = block.added.upperBound
        }
    }

    private static func padded(_ rows: ArraySlice<DiffRow>, to height: Int) -> [DiffRow] {
        Array(rows) + [DiffRow](repeating: DiffRow(kind: .filler), count: height - rows.count)
    }
}
