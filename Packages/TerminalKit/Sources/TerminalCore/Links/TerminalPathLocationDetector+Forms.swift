import Foundation

/// The step 50 X4b forms of `TerminalPathLocationDetector` (FR-TERM-55): agent tool lines and bare paths. Both read
/// only the run they are given, each cell a bounded number of times, and count their work in `steps`.
extension TerminalPathLocationDetector {
    private static let opener: Unicode.Scalar = "("
    private static let closer: Unicode.Scalar = ")"
    private static let underscore: Unicode.Scalar = "_"
    /// The line a location without a printed line opens at.
    static let unprintedLine = 1

    /// `Verb(path)` or `Verb(path:line[:col])` filling `run` up to `end` (its trimmed end, whose first dropped cell
    /// must be the closing `)`): the path inside the parentheses only.
    static func agentToolLocation(
        in run: Range<Int>,
        end: Int,
        of cells: [TerminalTextCell],
        steps: inout Int
    ) -> TerminalPathLocation? {
        guard end < run.upperBound, asciiScalar(cells[end]) == closer,
              let open = verbEnd(in: run.lowerBound ..< end, of: cells, steps: &steps)
        else {
            return nil
        }
        let bodyStart = open + 1
        guard bodyStart < end else {
            return nil
        }
        let numbers = lineAndColumn(endingAt: end, from: bodyStart, in: cells, steps: &steps)
        guard let path = validPath(cells[bodyStart ..< (numbers?.pathEnd ?? end)]) else {
            return nil
        }
        return TerminalPathLocation(
            path: path, line: numbers?.line ?? unprintedLine, column: numbers?.column,
            cellRanges: TerminalTextCell.ranges(of: cells[bodyStart ..< end]),
            form: .agentTool, printsLine: numbers != nil
        )
    }

    /// A bare path filling `range` (a run already trimmed at its end), after leading openers it does not close and
    /// after a `Verb(` whose `)` was cut off (`Update(App/Foo.swift` at the end of a narrow row's logical line).
    static func bareLocation(
        in range: Range<Int>,
        of cells: [TerminalTextCell],
        steps: inout Int
    ) -> TerminalPathLocation? {
        var start = pathStart(of: range, in: cells, steps: &steps)
        if let open = verbEnd(in: start ..< range.upperBound, of: cells, steps: &steps) {
            start = open + 1
        }
        guard start < range.upperBound, let path = validPath(cells[start ..< range.upperBound]),
              path.unicodeScalars.contains(separator), lastComponentHasFileExtension(path)
        else {
            return nil
        }
        return TerminalPathLocation(
            path: path, line: unprintedLine, column: nil,
            cellRanges: TerminalTextCell.ranges(of: cells[start ..< range.upperBound]),
            form: .bare, printsLine: false
        )
    }

    /// The index of the `(` that ends a verb at the start of `range` (an ASCII letter, then ASCII letters, digits or
    /// `_`); `nil` when `range` does not start that way.
    private static func verbEnd(in range: Range<Int>, of cells: [TerminalTextCell], steps: inout Int) -> Int? {
        guard let first = range.first, let scalar = asciiScalar(cells[first]), scalar.properties.isAlphabetic else {
            return nil
        }
        var index = first + 1
        while index < range.upperBound, let scalar = asciiScalar(cells[index]), isVerbScalar(scalar) {
            steps += 1
            index += 1
        }
        guard index < range.upperBound, asciiScalar(cells[index]) == opener else {
            return nil
        }
        return index
    }

    private static func isVerbScalar(_ scalar: Unicode.Scalar) -> Bool {
        scalar.properties.isAlphabetic || ("0" ... "9").contains(scalar) || scalar == underscore
    }

    /// True when the part after the last `/` has a `.` after its first character, followed by ASCII letters and
    /// digits with at least one letter (`b.swift`, `x.mp4`; not `.env`, `1.2`, `a.ts(3,5`, or an empty last part).
    static func lastComponentHasFileExtension(_ path: String) -> Bool {
        let scalars = Array(path.unicodeScalars)
        let componentStart = (scalars.lastIndex(of: separator) ?? -1) + 1
        guard let dotIndex = scalars.lastIndex(of: dot), dotIndex > componentStart, dotIndex + 1 < scalars.count else {
            return false
        }
        let fileExtension = scalars[(dotIndex + 1)...]
        let isAlphanumeric = fileExtension.allSatisfy { scalar in
            scalar.isASCII && (scalar.properties.isAlphabetic || ("0" ... "9").contains(scalar))
        }
        return isAlphanumeric && fileExtension.contains { $0.properties.isAlphabetic }
    }
}
