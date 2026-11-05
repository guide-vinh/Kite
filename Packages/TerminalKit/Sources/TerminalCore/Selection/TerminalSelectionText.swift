import Foundation

/// The text a selection copies (brief T11 A7, TE-IN-10, ADR 0031 D7). Pure.
///
/// - Stream: the selected cells line after line. A soft-wrapped line whose selection reaches its end continues on the
///   next line without a newline (its blanks are kept); every other line break is `\n`, and trailing blanks are
///   trimmed where the selection reaches a line's end at a hard break or at the selection's end.
/// - Rectangle: per line the column range (half-covered wide characters whole), trailing blanks trimmed, lines
///   joined by `\n`.
/// - Wrap padding is never copied; a wide character or cluster is copied once (wide tails are skipped).
public enum TerminalSelectionText {
    private static let blank = TerminalCell.blankScalar
    private static let newline: Unicode.Scalar = "\n"

    /// The text of `selection` in `reader`; `""` when it is empty. Lines outside `reader.lineRange` are skipped, and
    /// so are lines outside `lines` when it is given (the part of the selection a scrolled view shows, T15): the
    /// clipped part is joined by the same rules, as if the selection began and ended at the clip.
    public static func text(
        of selection: TerminalSelection,
        in reader: TerminalBufferReader,
        lines: Range<Int>? = nil
    ) -> String {
        guard !selection.isEmpty else {
            return ""
        }
        let available = lines.map { reader.lineRange.clamped(to: $0) } ?? reader.lineRange
        let numbers = selection.lineRange.clamped(to: available)
        var text = String.UnicodeScalarView()
        for number in numbers {
            guard let line = reader.line(number) else {
                continue
            }
            let isLast = number == numbers.upperBound - 1
            let range = selection.columns(onLine: number, in: reader) ?? 0 ..< 0
            let reachesEnd = range.upperBound >= line.textEnd
            let continues = !selection.isRectangular && !isLast && line.isSoftWrapped && reachesEnd
            var segment = cellText(of: line, in: range)
            if selection.isRectangular || (reachesEnd && !continues) {
                trimTrailingBlanks(&segment)
            }
            text.append(contentsOf: segment)
            if !isLast, !continues {
                text.append(newline)
            }
        }
        return String(text)
    }

    /// The characters of the cells in `range` before the line's text end, wide tails skipped.
    private static func cellText(of line: TerminalBufferLine, in range: Range<Int>) -> [Unicode.Scalar] {
        var scalars: [Unicode.Scalar] = []
        for column in range where column < line.textEnd {
            if case .wideTail = line.width(at: column) {
                continue
            }
            scalars.append(contentsOf: line.characters(at: column))
        }
        return scalars
    }

    private static func trimTrailingBlanks(_ scalars: inout [Unicode.Scalar]) {
        while scalars.last == blank {
            scalars.removeLast()
        }
    }
}
