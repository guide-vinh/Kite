import Foundation

/// The bounds of `TerminalImagePathDetector` (G11).
public enum TerminalImagePathLimits {
    /// Most space-separated words a path without quotes is joined back over to find its start (`/Users/me/My Big
    /// Renders/a.png` joins three). More would join prose before a relative path far more often than it finds a
    /// folder name with that many spaces.
    public static let maxJoinedWords = 4
}

/// The unquoted-spaces rule of `TerminalImagePathDetector` and its cell checks.
extension TerminalImagePathDetector {
    /// When the run starting at `runStart` does not start with `/` or `~`: the start of the nearest earlier word on the
    /// line (at most `maxJoinedWords` back, over single spaces only) that starts with `/` or `~/`, past openers it does
    /// not close. `nil` when the run already starts that way or no such word is near.
    static func joinedStart(before runStart: Int, in cells: [TerminalTextCell]) -> Int? {
        guard runStart < cells.count, !startsRooted(at: runStart, in: cells) else {
            return nil
        }
        var wordStart = runStart
        for _ in 0 ..< TerminalImagePathLimits.maxJoinedWords {
            guard wordStart > 1, asciiScalar(cells[wordStart - 1]) == space, !isStopper(cells[wordStart - 2]) else {
                return nil
            }
            let wordEnd = wordStart - 1
            let lowest = max(0, wordEnd - TerminalLimits.maxPathLocationBytes)
            wordStart = wordEnd
            while wordStart > lowest, !isStopper(cells[wordStart - 1]) {
                wordStart -= 1
            }
            var steps = 0
            let start = TerminalPathLocationDetector.pathStart(of: wordStart ..< wordEnd, in: cells, steps: &steps)
            if startsRooted(at: start, in: cells) {
                return start
            }
        }
        return nil
    }

    /// True when the cells at `index` start `/` or `~/`.
    private static func startsRooted(at index: Int, in cells: [TerminalTextCell]) -> Bool {
        guard index < cells.count, let first = asciiScalar(cells[index]) else {
            return false
        }
        if first == TerminalPathLocationDetector.separator {
            return true
        }
        return first == tilde && index + 1 < cells.count
            && asciiScalar(cells[index + 1]) == TerminalPathLocationDetector.separator
    }

    /// The text of `cells` when it may name a file: not empty, not over `maxPathLocationBytes`, no control character
    /// and no `://`, and not starting or ending with a space.
    static func validPath(_ cells: ArraySlice<TerminalTextCell>) -> String? {
        var scalars = String.UnicodeScalarView()
        for cell in cells {
            scalars.append(contentsOf: cell.scalars)
        }
        let path = String(scalars)
        guard !path.isEmpty, path.utf8.count <= TerminalLimits.maxPathLocationBytes, !path.contains(urlMark),
              path.unicodeScalars.first != space, path.unicodeScalars.last != space,
              !path.unicodeScalars.contains(where: { $0.properties.generalCategory == .control })
        else {
            return nil
        }
        return path
    }

    /// Whitespace, a control character, or `<`, `>`, `"`, `'`, `` ` ``.
    static func isStopper(_ cell: TerminalTextCell) -> Bool {
        guard let first = cell.scalars.first else {
            return true
        }
        return first.properties.isWhitespace || first.properties.generalCategory == .control || stoppers.contains(first)
    }

    /// The cell's scalar when it is a single ASCII scalar.
    static func asciiScalar(_ cell: TerminalTextCell) -> Unicode.Scalar? {
        TerminalPathLocationDetector.asciiScalar(cell)
    }
}
