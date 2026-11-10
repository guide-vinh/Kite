import Foundation

/// Every fold region of a document (pure), sorted by where they hide, at most one per header line, nested or apart
/// (never crossing):
/// - Swift, JavaScript, TypeScript and JSON: bracket regions (`BracketFoldFinder`) first;
/// - Markdown: heading regions (`MarkdownFoldFinder`) first;
/// - then, for every language, indentation regions (`IndentationFoldFinder`) on the other lines, unless one would
///   cross a region of the first kind.
///
/// Bounded: a document longer than `EditorLimits.foldScanMaxLength` units or `EditorLimits.foldScanMaxLines` lines
/// has no fold regions.
enum FoldRegionFinder {
    static func regions(
        in text: NSString,
        lineIndex: LineIndex,
        language: SyntaxLanguage,
        tabWidth: Int
    ) -> [FoldRegion] {
        guard text.length <= EditorLimits.foldScanMaxLength, lineIndex.lineCount <= EditorLimits.foldScanMaxLines else {
            return []
        }
        let indentation = IndentationFoldFinder.regions(in: text, lineIndex: lineIndex, tabWidth: tabWidth)
        switch language {
        case .swift, .javaScript, .typeScript, .json:
            let brackets = BracketFoldFinder.regions(in: text, lineIndex: lineIndex, tokenizer: language.tokenizer)
            return merge(primary: brackets, secondary: indentation)
        case .markdown:
            return merge(primary: MarkdownFoldFinder.regions(in: text, lineIndex: lineIndex), secondary: indentation)
        case .yaml, .python, .shell, .plainText:
            return indentation
        }
    }

    /// `primary` (nested or apart) plus each `secondary` region on a line without a primary one that crosses no
    /// primary region, sorted by `hidden.lowerBound`.
    static func merge(primary: [FoldRegion], secondary: [FoldRegion]) -> [FoldRegion] {
        let primaryLines = Set(primary.map(\.line))
        let starts = primary.map(\.hidden.lowerBound)
        var enclosing: [Range<Int>] = []
        var primaryIndex = 0
        var kept: [FoldRegion] = []
        for region in secondary where !primaryLines.contains(region.line) {
            let hidden = region.hidden
            while primaryIndex < primary.count, starts[primaryIndex] < hidden.lowerBound {
                enclosing.append(primary[primaryIndex].hidden)
                primaryIndex += 1
            }
            enclosing.removeAll { $0.upperBound <= hidden.lowerBound }
            let crossesEnclosing = enclosing.contains { $0.upperBound < hidden.upperBound }
            if !crossesEnclosing, !crossesInner(hidden, primary: primary, starts: starts, from: primaryIndex) {
                kept.append(region)
            }
        }
        return (primary + kept).sorted { $0.hidden.lowerBound < $1.hidden.lowerBound }
    }

    /// Whether a primary region starting inside `hidden` ends after it. Nested primaries are skipped by jumping past
    /// each checked one.
    private static func crossesInner(_ hidden: Range<Int>, primary: [FoldRegion], starts: [Int], from: Int) -> Bool {
        var index = from
        while index < primary.count, starts[index] < hidden.upperBound {
            let inner = primary[index].hidden
            if inner.upperBound > hidden.upperBound {
                return true
            }
            index = firstIndex(in: starts, atLeast: inner.upperBound, from: index + 1)
        }
        return false
    }

    /// The first index at or after `from` whose start is at least `value` (`starts` ascending).
    private static func firstIndex(in starts: [Int], atLeast value: Int, from: Int) -> Int {
        var low = from
        var high = starts.count
        while low < high {
            let middle = (low + high) / 2
            if starts[middle] < value {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low
    }
}
