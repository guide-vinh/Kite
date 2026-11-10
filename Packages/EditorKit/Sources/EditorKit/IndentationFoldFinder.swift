import Foundation

/// Fold regions by indentation (pure, every language): a non-blank line followed by lines indented deeper. Blank
/// lines inside belong to the region; blank lines after its last deeper line do not. A tab advances the indentation
/// to the next multiple of `tabWidth` columns.
enum IndentationFoldFinder {
    static func regions(in text: NSString, lineIndex: LineIndex, tabWidth: Int) -> [FoldRegion] {
        var regions: [FoldRegion] = []
        var open: [(line: Int, indent: Int)] = []
        var lastNonBlank = -1
        for line in 0 ..< lineIndex.lineCount {
            guard let indent = indentation(of: lineIndex.contentRange(ofLine: line), in: text, tabWidth: tabWidth)
            else {
                continue // Blank.
            }
            while let top = open.last, top.indent >= indent {
                open.removeLast()
                if let region = FoldRegion.spanning(header: top.line, last: lastNonBlank, in: lineIndex) {
                    regions.append(region)
                }
            }
            open.append((line, indent))
            lastNonBlank = line
        }
        while let top = open.popLast() {
            if let region = FoldRegion.spanning(header: top.line, last: lastNonBlank, in: lineIndex) {
                regions.append(region)
            }
        }
        return regions.sorted { $0.hidden.lowerBound < $1.hidden.lowerBound }
    }

    /// The indentation width of the line in `range`, or `nil` for a blank line (only spaces and tabs).
    static func indentation(of range: NSRange, in text: NSString, tabWidth: Int) -> Int? {
        let width = max(1, tabWidth)
        var columns = 0
        for offset in range.location ..< NSMaxRange(range) {
            switch text.character(at: offset) {
            case CodeUnit.space: columns += 1
            case CodeUnit.tab: columns += width - columns % width
            case CodeUnit.carriageReturn: continue
            default: return columns
            }
        }
        return nil
    }
}
