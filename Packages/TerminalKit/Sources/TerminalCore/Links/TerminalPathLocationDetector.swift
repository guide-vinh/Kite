import Foundation

/// Finds `path:line` and `path:line:col` in the text of a logical line (brief 49 P3, FR-TERM-26). Pure: nothing is
/// resolved or opened here; a hit only decides what is underlined and what a ⌘-click resolves.
///
/// Rules [design choice where the brief leaves room]:
/// - The text is split into runs at whitespace, control characters and `<`, `>`, `"`, `'`, `` ` ``. Each run is read
///   on its own; a run that overlaps a URL `TerminalURLDetector` finds is never a path (so `http://x/a.c:3` stays a
///   URL and `scheme://` is never a path).
/// - From the end of a run: trailing `.`, `,`, `;`, `!`, `?` and closers `)`, `]`, `}` are dropped, and at most one
///   `:` among them (compiler style `a.c:3:5:`). The run must then end in `:line` or `:line:col`: positive ASCII
///   decimals that fit an `Int` (a zero or too large number → nothing).
/// - A leading `(`, `[` or `{` the path does not close is dropped (`(src/a.js:3:5)` → `src/a.js`).
/// - The path is not empty, holds no `:` and no `\` (so `C:\x` and `host:port` forms are not paths), is at most
///   `TerminalLimits.maxPathLocationBytes` UTF-8 bytes, and has a `/` or an extension: a `.` inside its last
///   component followed by a part with an ASCII letter (`a.c`, not `1.2` or `.env`).
/// - Step 50 X4b (FR-TERM-55, `+Forms`), tried first and last around the rule above:
///   - an agent tool line `Verb(path)` or `Verb(path:line[:col])` (`Update(App/Foo.swift)`): an ASCII letter, then
///     ASCII letters, digits or `_`, then `(`, the path and the closing `)` (trailing punctuation after it as above);
///     the location is the path and its numbers only. The path follows the rules above (a `/` or an extension).
///   - a bare path, with no line: after the trimming above it has a `/`, no `:` and no `\`, and its last component
///     has an extension of ASCII letters and digits with at least one letter (`a/b.swift`, `./x.ts`, `/abs/x.c`;
///     not `1.2.3`, `.env` or `a.ts(3,5`). It opens at line 1.
///   Both forms open only inside the project (`TerminalPathLocationForm.requiresProjectFile`).
/// - Not handled: `path(line,col)`, paths with spaces, `~/`.
/// - Linear in the cells: each cell is looked at a bounded number of times (`steps`, as SEC-01 for URLs).
public enum TerminalPathLocationDetector {
    private static let stoppers: Set<Unicode.Scalar> = ["<", ">", "\"", "'", "`"]
    private static let trailingPunctuation: Set<Unicode.Scalar> = [".", ",", ";", "!", "?", ")", "]", "}"]
    private static let closerOfOpener: [Unicode.Scalar: Unicode.Scalar] = ["(": ")", "[": "]", "{": "}"]
    static let colon: Unicode.Scalar = ":"
    static let separator: Unicode.Scalar = "/"
    private static let backslash: Unicode.Scalar = "\\"
    static let dot: Unicode.Scalar = "."

    /// The locations in the logical line holding line `number` of `reader`, over the same bounded window as
    /// `TerminalURLDetector`, in reading order.
    public static func locations(around number: Int, in reader: TerminalBufferReader) -> [TerminalPathLocation] {
        let window = reader.linkDetectionWindow(around: number, maxRows: TerminalLimits.maxLinkDetectionRows)
        return locations(in: window.flatMap { reader.textCells(ofLine: $0) })
    }

    /// The location covering `position` in `cells` (one logical line in reading order), if any.
    public static func location(
        at position: TerminalTextPosition,
        in cells: [TerminalTextCell]
    ) -> TerminalPathLocation? {
        locations(in: cells).first { location in
            location.cellRanges.contains { range in
                range.lowerBound.line == position.line &&
                    (range.lowerBound.column ..< range.upperBound.column).contains(position.column)
            }
        }
    }

    /// The locations in `cells` (the characters of one logical line, in reading order).
    public static func locations(in cells: [TerminalTextCell]) -> [TerminalPathLocation] {
        var steps = 0
        return locations(in: cells, steps: &steps)
    }

    /// `locations(in:)`, adding to `steps` the cells looked at (tests: the work is linear, SEC-01).
    static func locations(in cells: [TerminalTextCell], steps: inout Int) -> [TerminalPathLocation] {
        let urls = TerminalURLDetector.matches(in: cells, steps: &steps).map(\.indices)
        var found: [TerminalPathLocation] = []
        var nextURL = 0
        var index = 0
        while index < cells.count {
            steps += 1
            guard !isStopper(cells[index]) else {
                index += 1
                continue
            }
            let start = index
            while index < cells.count, !isStopper(cells[index]) {
                steps += 1
                index += 1
            }
            while nextURL < urls.count, urls[nextURL].upperBound <= start {
                nextURL += 1
            }
            let overlapsURL = nextURL < urls.count && urls[nextURL].lowerBound < index
            if !overlapsURL, let location = location(in: start ..< index, of: cells, steps: &steps) {
                found.append(location)
            }
        }
        return found
    }

    /// The location a run ends with, if any: an agent tool line, else `path:line[:col]`, else a bare path.
    private static func location(
        in run: Range<Int>,
        of cells: [TerminalTextCell],
        steps: inout Int
    ) -> TerminalPathLocation? {
        let end = trimmedEnd(of: run, in: cells, steps: &steps)
        if let agent = agentToolLocation(in: run, end: end, of: cells, steps: &steps) {
            return agent
        }
        guard let numbers = lineAndColumn(endingAt: end, from: run.lowerBound, in: cells, steps: &steps) else {
            return bareLocation(in: run.lowerBound ..< end, of: cells, steps: &steps)
        }
        let start = pathStart(of: run.lowerBound ..< numbers.pathEnd, in: cells, steps: &steps)
        guard let path = validPath(cells[start ..< numbers.pathEnd]) else {
            return nil
        }
        return TerminalPathLocation(
            path: path, line: numbers.line, column: numbers.column,
            cellRanges: TerminalTextCell.ranges(of: cells[start ..< end])
        )
    }

    /// The end of `run` after dropping trailing punctuation and closers, and at most one `:` among them.
    static func trimmedEnd(of run: Range<Int>, in cells: [TerminalTextCell], steps: inout Int) -> Int {
        var end = run.upperBound
        var droppedColon = false
        while end > run.lowerBound, let last = asciiScalar(cells[end - 1]) {
            if last == colon, !droppedColon {
                droppedColon = true
            } else if !trailingPunctuation.contains(last) {
                break
            }
            steps += 1
            end -= 1
        }
        return end
    }

    /// `:line` or `:line:col` just before `end`: the numbers and where the path ends (its `:`).
    static func lineAndColumn(
        endingAt end: Int,
        from lower: Int,
        in cells: [TerminalTextCell],
        steps: inout Int
    ) -> (line: Int, column: Int?, pathEnd: Int)? {
        guard let last = number(endingAt: end, from: lower, in: cells, steps: &steps) else {
            return nil
        }
        if let first = number(endingAt: last.colon, from: lower, in: cells, steps: &steps) {
            return (first.value, last.value, first.colon)
        }
        return (last.value, nil, last.colon)
    }

    /// The positive decimal ending at `end` and preceded by `:` (after `lower`): its value and the `:`'s index.
    /// `nil` without digits or `:`, for 0, or when it does not fit an `Int`.
    private static func number(
        endingAt end: Int,
        from lower: Int,
        in cells: [TerminalTextCell],
        steps: inout Int
    ) -> (value: Int, colon: Int)? {
        var start = end
        while start > lower, let scalar = asciiScalar(cells[start - 1]), ("0" ... "9").contains(scalar) {
            steps += 1
            start -= 1
        }
        guard start < end, start > lower, asciiScalar(cells[start - 1]) == colon else {
            return nil
        }
        var digits = String.UnicodeScalarView()
        for cell in cells[start ..< end] {
            digits.append(contentsOf: cell.scalars)
        }
        guard let value = Int(String(digits)), value > 0 else {
            return nil
        }
        return (value, start - 1)
    }

    /// `range.lowerBound`, moved past leading openers the path does not close.
    static func pathStart(of range: Range<Int>, in cells: [TerminalTextCell], steps: inout Int) -> Int {
        var counts: [Unicode.Scalar: Int] = [:]
        for cell in cells[range] {
            steps += 1
            if let scalar = asciiScalar(cell) {
                counts[scalar, default: 0] += 1
            }
        }
        var start = range.lowerBound
        while start < range.upperBound, let first = asciiScalar(cells[start]), let closer = closerOfOpener[first],
              counts[first, default: 0] > counts[closer, default: 0]
        {
            steps += 1
            counts[first, default: 0] -= 1
            start += 1
        }
        return start
    }

    /// The path of `cells` when it follows the rules above.
    static func validPath(_ cells: ArraySlice<TerminalTextCell>) -> String? {
        var scalars = String.UnicodeScalarView()
        for cell in cells {
            scalars.append(contentsOf: cell.scalars)
        }
        let path = String(scalars)
        guard !path.isEmpty, path.utf8.count <= TerminalLimits.maxPathLocationBytes,
              !path.unicodeScalars.contains(colon), !path.unicodeScalars.contains(backslash),
              path.unicodeScalars.contains(separator) || hasExtension(path)
        else {
            return nil
        }
        return path
    }

    /// True when the path (without `/`) has a `.` after its first character followed by a part with an ASCII letter.
    private static func hasExtension(_ name: String) -> Bool {
        let scalars = Array(name.unicodeScalars)
        guard let dotIndex = scalars.lastIndex(of: dot), dotIndex > 0 else {
            return false
        }
        return scalars[(dotIndex + 1)...].contains { $0.isASCII && $0.properties.isAlphabetic }
    }

    private static func isStopper(_ cell: TerminalTextCell) -> Bool {
        guard let first = cell.scalars.first else {
            return true
        }
        return first.properties.isWhitespace || first.properties.generalCategory == .control || stoppers.contains(first)
    }

    /// The cell's scalar when it is a single ASCII scalar.
    static func asciiScalar(_ cell: TerminalTextCell) -> Unicode.Scalar? {
        guard cell.scalars.count == 1, let scalar = cell.scalars.first, scalar.isASCII else {
            return nil
        }
        return scalar
    }
}
