import Foundation

/// What the Kite terminal's view shows, read from its AX value (the drawn rows, one line per row, FR-TERM-39 / -87):
/// for numbered output lines `<prefix><digits>` (printed by `seq -f '<prefix>%04g'`), the number on each row (nil for
/// a row that is not such a line: the prompt, the typed command, blank rows). The checks judge scrollback moves by the
/// top row's number: a page is `rows − Limits.l2PageOverlapLines` lines (KX-03).
public struct L2ScrollView: Sendable, Equatable {
    public let numbers: [Int?]

    public init(text: String, prefix: String) {
        numbers = text.components(separatedBy: "\n").map { Self.number(in: $0, prefix: prefix) }
    }

    public var rows: Int {
        numbers.count
    }

    /// The number on the top row (nil when the top row is not a numbered line).
    public var topNumber: Int? {
        numbers.first ?? nil
    }

    public var shownNumbers: [Int] {
        numbers.compactMap(\.self)
    }

    public func shows(_ number: Int) -> Bool {
        shownNumbers.contains(number)
    }

    /// Lines one page moves (one screen less the overlap, at least one line).
    public var pageLines: Int {
        max(rows - Limits.l2PageOverlapLines, 1)
    }

    /// `after` is one page above `self`: same rows, top row number lower by exactly one page.
    public func isOnePage(below after: L2ScrollView) -> Bool {
        guard let top = topNumber, let newTop = after.topNumber, after.rows == rows else { return false }
        return newTop == top - pageLines
    }

    /// At the top of the scrollback: the first numbered line is in view and something older (not numbered: the
    /// prompt and the typed command) is above it, so nothing numbered lies above the view.
    public func isAtTop(first: Int) -> Bool {
        guard let firstRow = numbers.firstIndex(where: { $0 != nil }) else { return false }
        return numbers[firstRow] == first && firstRow > 0
    }

    /// A short readout: "rows 24, top 377, shown 377…399".
    public var summary: String {
        let shown = shownNumbers
        let range = shown.first.map { first in "\(first)…\(shown.last ?? first)" } ?? "none"
        return "rows \(rows), top \(topNumber.map(String.init) ?? "-"), shown \(range)"
    }

    static func number(in line: String, prefix: String) -> Int? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasPrefix(prefix) else { return nil }
        let digits = trimmed.dropFirst(prefix.count)
        guard !digits.isEmpty, digits.allSatisfy(\.isASCII), digits.allSatisfy(\.isNumber) else { return nil }
        return Int(digits)
    }
}
