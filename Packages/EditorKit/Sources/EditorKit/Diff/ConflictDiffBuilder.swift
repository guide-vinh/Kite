import CoreKit

/// The diff of a conflicted working file, which git has no patch for: every `<<<<<<<` … `>>>>>>>` region becomes added
/// lines (markers included) with `DiffLimits.conflictContextLines` of context around it, as hunks `DiffRowBuilder` can
/// show. Regions whose context touches share a hunk. The stats then count the region's lines. Line numbers on the new
/// side are the file's; the old side counts only the lines outside the regions.
public enum ConflictDiffBuilder {
    private static let openMarker = ConflictRowKinds.openMarker
    private static let closeMarker = ConflictRowKinds.closeMarker

    /// The conflict's rows: the hunks of `hunks(text:context:)` with each region line in its own look
    /// (`ConflictRowKinds`) in place of an added line. `nil` when the file has no regions.
    public static func document(
        text: String,
        language: SyntaxLanguage,
        context: Int = DiffLimits.conflictContextLines
    ) -> DiffDocument? {
        let hunks = hunks(text: text, context: context)
        guard !hunks.isEmpty else {
            return nil
        }
        let kinds = ConflictRowKinds.kinds(of: fileLines(of: text))
        let plain = DiffRowBuilder.document(hunks: hunks, language: language)
        let restyle = { (column: DiffColumn) in
            DiffColumn(rows: column.rows.map { row in
                guard row.kind == .added, let number = row.newNumber, let kind = kinds[number] else {
                    return row
                }
                return row.with(kind: kind)
            })
        }
        return DiffDocument(
            unified: restyle(plain.unified), splitOld: restyle(plain.splitOld), splitNew: restyle(plain.splitNew),
            stats: plain.stats
        )
    }

    /// The number of conflict regions (`<<<<<<<` … `>>>>>>>`) left in `text`: what Mark resolved waits for.
    public static func regionCount(text: String) -> Int {
        ConflictRowKinds.regionCount(of: fileLines(of: text))
    }

    public static func hunks(text: String, context: Int = DiffLimits.conflictContextLines) -> [GitDiffHunk] {
        let lines = fileLines(of: text)
        let regions = conflictRegions(in: lines)
        return ranges(around: regions, lineCount: lines.count, context: context).map { range in
            hunk(lines: lines, range: range, regions: regions)
        }
    }

    /// The lines of `text`, without a last empty one after a final newline. `\r` stays out of the text as in a patch.
    private static func fileLines(of text: String) -> [String] {
        var lines = text.split(separator: "\n", omittingEmptySubsequences: false).map { line in
            line.hasSuffix("\r") ? String(line.dropLast()) : String(line)
        }
        if lines.last == "" {
            lines.removeLast()
        }
        return lines
    }

    /// Each region's line range. An opening marker with no closing one runs to the end of the file.
    private static func conflictRegions(in lines: [String]) -> [Range<Int>] {
        var regions: [Range<Int>] = []
        var start: Int?
        for (index, line) in lines.enumerated() {
            if start == nil, line.hasPrefix(openMarker) {
                start = index
            } else if let open = start, line.hasPrefix(closeMarker) {
                regions.append(open ..< index + 1)
                start = nil
            }
        }
        if let start {
            regions.append(start ..< lines.count)
        }
        return regions
    }

    /// The regions widened by `context` and joined where they touch.
    private static func ranges(around regions: [Range<Int>], lineCount: Int, context: Int) -> [Range<Int>] {
        var result: [Range<Int>] = []
        for region in regions {
            let lower = max(0, region.lowerBound - context)
            let upper = min(lineCount, region.upperBound + context)
            if let last = result.last, last.upperBound >= lower {
                result[result.count - 1] = last.lowerBound ..< upper
            } else {
                result.append(lower ..< upper)
            }
        }
        return result
    }

    private static func hunk(lines: [String], range: Range<Int>, regions: [Range<Int>]) -> GitDiffHunk {
        var addedBefore = regions.filter { $0.upperBound <= range.lowerBound }.reduce(0) { $0 + $1.count }
        let oldStart = range.lowerBound - addedBefore + 1
        var result: [GitDiffLine] = []
        for index in range {
            let isAdded = regions.contains { $0.contains(index) }
            addedBefore += isAdded ? 1 : 0
            result.append(GitDiffLine(
                kind: isAdded ? .addition : .context,
                text: lines[index],
                oldLineNumber: isAdded ? nil : index - addedBefore + 1,
                newLineNumber: index + 1
            ))
        }
        let added = result.count(where: { $0.kind == .addition })
        return GitDiffHunk(
            oldStart: oldStart, oldCount: result.count - added,
            newStart: range.lowerBound + 1, newCount: result.count,
            heading: "", lines: result
        )
    }
}
