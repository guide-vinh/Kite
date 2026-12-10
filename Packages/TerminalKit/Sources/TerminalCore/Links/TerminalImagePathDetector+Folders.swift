import Foundation

/// Paths that may name a folder (FOLDERLINK, FR-TERM-107), read with the image paths' rules for runs, quotes and
/// spaces. A folder has no extension to look for, so only the text under one cell is read, and only when it starts
/// with `/` or `~/` (`and/or` and `src/app` are never folders here). Pure: the first reading that names an existing
/// folder wins later (`TerminalFolderPathResolver`).
///
/// - In quotes: the text between two equal quotes around the cell, spaces included, is tried first.
/// - Without quotes: the word starting with `/` or `~/` at or before the cell (at most
///   `TerminalImagePathLimits.maxJoinedWords` words back, over single spaces), joined over up to as many following
///   words, longest first. Openers and a tool verb (`List(`) before it are dropped.
/// - Trailing `.`, `,`, `;`, `:`, `!`, `?` and closers the path does not open are dropped
///   (`/x/copy (1)` keeps its `)`).
/// - At least one name follows the start: `/`, `//` and `~/` alone are not folders to open.
public extension TerminalImagePathDetector {
    private static let openerOfCloser: [Unicode.Scalar: Unicode.Scalar] = [")": "(", "]": "[", "}": "{"]

    /// The readings of the text at `position` in `cells` (one logical line) as a folder path, longest first, each
    /// covering `position`; `nil` when there is none or the text overlaps a URL.
    static func folderPath(at position: TerminalTextPosition, in cells: [TerminalTextCell]) -> TerminalImagePath? {
        guard let index = cells.firstIndex(where: {
            $0.line == position.line && ($0.column ..< $0.end).contains(position.column)
        }) else {
            return nil
        }
        var steps = 0
        let urls = TerminalURLDetector.matches(in: cells, steps: &steps).map(\.indices)
        var candidates: [TerminalImagePath.Candidate] = []
        for (range, kind) in folderReadings(around: index, in: cells) {
            guard range.contains(index), !urls.contains(where: { $0.overlaps(range) }),
                  let path = validPath(cells[range]), namesSomething(path),
                  !candidates.contains(where: { $0.path == path })
            else {
                continue
            }
            let ranges = TerminalTextCell.ranges(of: cells[range])
            candidates.append(.init(path: path, cellRanges: ranges, kind: kind))
        }
        return candidates.isEmpty ? nil : TerminalImagePath(candidates: candidates)
    }

    /// The ranges to read, in order: inside quotes, then the rooted word with following words, longest first.
    private static func folderReadings(
        around index: Int,
        in cells: [TerminalTextCell]
    ) -> [(Range<Int>, TerminalImagePath.Kind)] {
        var readings: [(Range<Int>, TerminalImagePath.Kind)] = []
        if let quoted = quotedRange(around: index, in: cells), startsRooted(at: quoted.lowerBound, in: cells) {
            readings.append((quoted, .quoted))
        }
        guard !isStopper(cells[index]) || asciiScalar(cells[index]) == space,
              let start = rootedStart(around: index, in: cells)
        else {
            return readings
        }
        let ends = wordEnds(from: start, in: cells)
        for (words, end) in ends.enumerated().reversed() {
            let trimmed = trimmedFolderEnd(of: start ..< end, in: cells)
            readings.append((start ..< trimmed, words == 0 ? .plain : .joined))
        }
        return readings
    }

    /// The start of the path the cell at `index` may belong to: its own word's, else the nearest rooted word before.
    private static func rootedStart(around index: Int, in cells: [TerminalTextCell]) -> Int? {
        // On a space inside a name the word after it is looked at: the join goes back from there.
        let inside = isStopper(cells[index]) ? index + 1 : index
        guard inside < cells.count, !isStopper(cells[inside]) else {
            return nil
        }
        let lowest = max(0, inside - TerminalLimits.maxPathLocationBytes)
        var runStart = inside
        while runStart > lowest, !isStopper(cells[runStart - 1]) {
            runStart -= 1
        }
        let run = runStart ..< min(cells.count, wordEnd(from: inside, in: cells))
        var steps = 0
        var start = runStart
        if let open = TerminalPathLocationDetector.verbEnd(in: run, of: cells, steps: &steps) {
            start = open + 1
        }
        while start < run.upperBound, let scalar = asciiScalar(cells[start]), openerOfCloser.values.contains(scalar) {
            start += 1
        }
        return startsRooted(at: start, in: cells) ? start : joinedStart(before: runStart, in: cells)
    }

    /// The ends of the word at `start` and of at most `maxJoinedWords` words after it, over single spaces.
    private static func wordEnds(from start: Int, in cells: [TerminalTextCell]) -> [Int] {
        var ends = [wordEnd(from: start, in: cells)]
        while ends.count <= TerminalImagePathLimits.maxJoinedWords, let end = ends.last, end + 1 < cells.count,
              asciiScalar(cells[end]) == space, !isStopper(cells[end + 1])
        {
            ends.append(wordEnd(from: end + 1, in: cells))
        }
        return ends
    }

    /// The index after the word holding `start` (bounded).
    private static func wordEnd(from start: Int, in cells: [TerminalTextCell]) -> Int {
        let highest = min(cells.count, start + TerminalLimits.maxPathLocationBytes)
        var end = start
        while end < highest, !isStopper(cells[end]) {
            end += 1
        }
        return end
    }

    /// The end of `range` without trailing punctuation and without closers the path does not open.
    private static func trimmedFolderEnd(of range: Range<Int>, in cells: [TerminalTextCell]) -> Int {
        var counts: [Unicode.Scalar: Int] = [:]
        for cell in cells[range] {
            if let scalar = asciiScalar(cell) {
                counts[scalar, default: 0] += 1
            }
        }
        var end = range.upperBound
        while end > range.lowerBound, let last = asciiScalar(cells[end - 1]), trailingPunctuation.contains(last) {
            if let opener = openerOfCloser[last], counts[last, default: 0] <= counts[opener, default: 0] {
                break
            }
            counts[last, default: 0] -= 1
            end -= 1
        }
        return end
    }

    /// The text between the nearest quote before `index` and the same quote after it (both bounded).
    private static func quotedRange(around index: Int, in cells: [TerminalTextCell]) -> Range<Int>? {
        let isQuote = { (cell: TerminalTextCell) in asciiScalar(cell).map(quotes.contains) ?? false }
        let lowest = max(0, index - TerminalLimits.maxPathLocationBytes)
        let highest = min(cells.count, index + TerminalLimits.maxPathLocationBytes)
        guard !isQuote(cells[index]), let open = cells[lowest ..< index].lastIndex(where: isQuote),
              let close = cells[index ..< highest].firstIndex(where: { $0.scalars == cells[open].scalars })
        else {
            return nil
        }
        return open + 1 ..< close
    }

    /// True when a name follows the leading `/` or `~/`; `//x` (a comment, a network name) is not a path.
    private static func namesSomething(_ path: String) -> Bool {
        let rest = path.unicodeScalars.drop { $0 == tilde }.dropFirst()
        return rest.first.map { $0 != TerminalPathLocationDetector.separator } ?? false
    }
}
