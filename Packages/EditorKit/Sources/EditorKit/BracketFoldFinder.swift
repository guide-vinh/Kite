import Foundation

/// Fold regions by brackets (pure): `{ }`, `[ ]` and `( )` whose pair spans lines. Brackets inside strings and
/// comments (the language's tokenizer) do not count. A region hides from right after the opener to right before the
/// closer, so a folded block reads `{⋯}` on its header line. Of the spanning pairs opened on one line, the outermost
/// (opened first) is that line's region. An unbalanced closer is skipped; one that matches a deeper opener closes it
/// and drops the unclosed openers above it.
enum BracketFoldFinder {
    private struct Opener {
        let unit: unichar
        let offset: Int
        let line: Int
    }

    static func regions(in text: NSString, lineIndex: LineIndex, tokenizer: any SyntaxTokenizer) -> [FoldRegion] {
        var state = LineState.normal
        var open: [Opener] = []
        var byLine: [Int: FoldRegion] = [:]
        for line in 0 ..< lineIndex.lineCount {
            let range = lineIndex.contentRange(ofLine: line)
            let lineText = text.substring(with: range)
            let units = Array(lineText.utf16)
            let result = tokenizer.tokenize(line: lineText, startState: state)
            state = result.endState
            guard units.contains(where: { BracketMatcher.kind(of: $0) != nil }) else {
                continue
            }
            let skipped = result.tokens.filter { $0.role == .string || $0.role == .comment }.map(\.range)
            var skipIndex = 0
            for (column, unit) in units.enumerated() {
                while skipIndex < skipped.count, skipped[skipIndex].upperBound <= column {
                    skipIndex += 1
                }
                if skipIndex < skipped.count, skipped[skipIndex].contains(column) {
                    continue
                }
                let offset = range.location + column
                if let closed = close(unit, at: offset, line: line, open: &open) {
                    keepOutermost(closed, in: &byLine)
                } else if BracketMatcher.kind(of: unit)?.open == unit {
                    open.append(Opener(unit: unit, offset: offset, line: line))
                }
            }
        }
        return byLine.values.sorted { $0.hidden.lowerBound < $1.hidden.lowerBound }
    }

    /// Closes the nearest opener of `unit`'s kind when `unit` is a closer; the region when the pair spans lines.
    private static func close(_ unit: unichar, at offset: Int, line: Int, open: inout [Opener]) -> FoldRegion? {
        guard let kind = BracketMatcher.kind(of: unit), kind.close == unit,
              let match = open.lastIndex(where: { $0.unit == kind.open })
        else {
            return nil
        }
        let opener = open[match]
        open.removeSubrange(match...)
        guard opener.line < line else {
            return nil
        }
        return FoldRegion(line: opener.line, hidden: opener.offset + 1 ..< offset)
    }

    private static func keepOutermost(_ region: FoldRegion, in byLine: inout [Int: FoldRegion]) {
        if let kept = byLine[region.line], kept.hidden.lowerBound <= region.hidden.lowerBound {
            return
        }
        byLine[region.line] = region
    }
}
