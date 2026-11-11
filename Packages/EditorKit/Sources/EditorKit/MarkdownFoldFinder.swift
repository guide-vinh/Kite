import Foundation

/// Fold regions of Markdown headings (pure): an ATX heading (`#` … `######` then a space or the line's end, at most
/// three spaces in) folds everything up to the next heading of the same or a higher level, without the blank lines
/// before that heading. Lines inside fenced code blocks (``` or ~~~) are never headings.
enum MarkdownFoldFinder {
    private static let maxLevel = 6
    private static let maxHeadingIndent = 3
    private static let fenceLength = 3

    static func regions(in text: NSString, lineIndex: LineIndex) -> [FoldRegion] {
        var regions: [FoldRegion] = []
        var open: [(line: Int, level: Int)] = []
        var lastNonBlank = -1
        var fence: unichar?
        for line in 0 ..< lineIndex.lineCount {
            let range = lineIndex.contentRange(ofLine: line)
            let content = text.substring(with: range) as NSString
            if let marker = fenceMarker(content) {
                fence = fence == nil ? marker : (fence == marker ? nil : fence)
            } else if fence == nil, let level = headingLevel(content) {
                while let top = open.last, top.level >= level {
                    open.removeLast()
                    if let region = FoldRegion.spanning(header: top.line, last: lastNonBlank, in: lineIndex) {
                        regions.append(region)
                    }
                }
                open.append((line, level))
            }
            if IndentationFoldFinder.indentation(of: range, in: text, tabWidth: 1) != nil {
                lastNonBlank = line
            }
        }
        while let top = open.popLast() {
            if let region = FoldRegion.spanning(header: top.line, last: lastNonBlank, in: lineIndex) {
                regions.append(region)
            }
        }
        return regions.sorted { $0.hidden.lowerBound < $1.hidden.lowerBound }
    }

    /// The heading level of an ATX heading line, else `nil`.
    static func headingLevel(_ line: NSString) -> Int? {
        var index = 0
        while index < line.length, index <= maxHeadingIndent, line.character(at: index) == CodeUnit.space {
            index += 1
        }
        guard index <= maxHeadingIndent else {
            return nil
        }
        var level = 0
        while index < line.length, line.character(at: index) == CodeUnit.hash {
            level += 1
            index += 1
        }
        guard (1 ... maxLevel).contains(level) else {
            return nil
        }
        return index == line.length || line.character(at: index) == CodeUnit.space
            || line.character(at: index) == CodeUnit.tab ? level : nil
    }

    /// The fence character of a fence line (three or more backticks or tildes after at most three spaces).
    private static func fenceMarker(_ line: NSString) -> unichar? {
        var index = 0
        while index < line.length, index <= maxHeadingIndent, line.character(at: index) == CodeUnit.space {
            index += 1
        }
        guard index <= maxHeadingIndent, index + fenceLength <= line.length else {
            return nil
        }
        let first = line.character(at: index)
        guard first == CodeUnit.backtick || first == CodeUnit.tilde else {
            return nil
        }
        for offset in index ..< index + fenceLength where line.character(at: offset) != first {
            return nil
        }
        return first
    }
}
