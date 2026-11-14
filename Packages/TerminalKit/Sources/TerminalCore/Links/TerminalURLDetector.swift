import Foundation

/// Finds `http://`, `https://` and `file://` URLs in the text of a logical line (brief T12 A2, ADR 0031 D9). Pure.
/// Detection only decides what is underlined and which URI goes to `HyperlinkOpenPolicy`; it never opens anything.
///
/// Rules [design choice]:
/// - The scheme matches in any case and must not follow an ASCII letter, digit, `+`, `-` or `.` (so `xhttp://` is
///   not a URL); any other scheme (`javascript:`, `ssh:` …) is never detected.
/// - A URL ends at whitespace, a control character, `<`, `>`, `"`, `` ` `` or the end of the logical line.
/// - Trailing `.`, `,`, `;`, `:`, `!`, `?`, `'` are dropped; a trailing `)`, `]` or `}` is kept only when the URL
///   holds more openers than closers of its kind before it (it balances one), else dropped; repeated until stable.
/// - A scheme with nothing left after `//` is not a URL; a URL longer than `TerminalLimits.maxHyperlinkURIBytes`
///   UTF-8 bytes is not reported.
/// - A wide character or cluster is one character and maps to all its cells.
/// - Around a hit, a logical line is read over at most `TerminalLimits.maxLinkDetectionRows` rows (half above at
///   most); a URL cut by that window is reported cut, or not at all when its scheme is outside it.
public enum TerminalURLDetector {
    private static let schemes: [[Unicode.Scalar]] = ["http://", "https://", "file://"].map { Array($0.unicodeScalars) }
    private static let schemeCharacters: Set<Unicode.Scalar> = ["+", "-", "."]
    private static let stoppers: Set<Unicode.Scalar> = ["<", ">", "\"", "`"]
    private static let trailingPunctuation: Set<Unicode.Scalar> = [".", ",", ";", ":", "!", "?", "'"]
    private static let openerOfCloser: [Unicode.Scalar: Unicode.Scalar] = [")": "(", "]": "[", "}": "{"]

    /// The URLs in the logical line holding line `number` of `reader`, read over the bounded window around it, in
    /// reading order. Empty outside `reader.lineRange`.
    public static func urls(around number: Int, in reader: TerminalBufferReader) -> [TerminalDetectedURL] {
        let window = reader.linkDetectionWindow(around: number, maxRows: TerminalLimits.maxLinkDetectionRows)
        return urls(in: window.flatMap { reader.textCells(ofLine: $0) })
    }

    /// The URLs in `cells` (the characters of one logical line, in reading order).
    static func urls(in cells: [TerminalTextCell]) -> [TerminalDetectedURL] {
        var steps = 0
        return urls(in: cells, steps: &steps)
    }

    /// `urls(in:)`, adding to `steps` the cells trimming looked at (tests: trimming is linear in the URL, SEC-01).
    static func urls(in cells: [TerminalTextCell], steps: inout Int) -> [TerminalDetectedURL] {
        matches(in: cells, steps: &steps).map(\.url)
    }

    /// The URLs in `cells` with the indices of `cells` each one covers (`TerminalPathLocationDetector` skips a path
    /// inside a URL).
    static func matches(
        in cells: [TerminalTextCell],
        steps: inout Int
    ) -> [(indices: Range<Int>, url: TerminalDetectedURL)] {
        var found: [(indices: Range<Int>, url: TerminalDetectedURL)] = []
        var index = 0
        while index < cells.count {
            guard let bodyStart = bodyStart(ofSchemeAt: index, in: cells) else {
                index += 1
                continue
            }
            let end = trimmedEnd(of: bodyStart ..< runEnd(from: bodyStart, in: cells), in: cells, steps: &steps)
            if end > bodyStart, let url = url(of: cells[index ..< end]) {
                found.append((index ..< end, url))
            }
            index = max(end, bodyStart)
        }
        return found
    }

    /// The index after `scheme://` when one of the schemes starts at `index` on a word boundary.
    private static func bodyStart(ofSchemeAt index: Int, in cells: [TerminalTextCell]) -> Int? {
        if index > 0, let previous = asciiScalar(cells[index - 1]),
           previous.properties.isAlphabetic || ("0" ... "9").contains(previous) || schemeCharacters.contains(previous)
        {
            return nil
        }
        for scheme in schemes where index + scheme.count <= cells.count {
            let matches = scheme.indices.allSatisfy { offset in
                asciiScalar(cells[index + offset])?.asciiLowercased == scheme[offset]
            }
            if matches {
                return index + scheme.count
            }
        }
        return nil
    }

    /// The index of the first character from `start` that ends a URL, or `cells.count`.
    private static func runEnd(from start: Int, in cells: [TerminalTextCell]) -> Int {
        var index = start
        while index < cells.count, !endsURL(cells[index]) {
            index += 1
        }
        return index
    }

    private static func endsURL(_ cell: TerminalTextCell) -> Bool {
        guard let first = cell.scalars.first else {
            return true
        }
        return first.properties.isWhitespace || first.properties.generalCategory == .control || stoppers.contains(first)
    }

    /// The end of `body` after dropping trailing punctuation and unbalanced closers. Linear (SEC-01): the brackets
    /// of the body are counted once, and each closer dropped from the end is taken off its count, so every step
    /// compares the counts of the URL that is left, as counting it again would.
    private static func trimmedEnd(of body: Range<Int>, in cells: [TerminalTextCell], steps: inout Int) -> Int {
        var counts: [Unicode.Scalar: Int] = [:]
        for cell in cells[body] {
            steps += 1
            if let scalar = asciiScalar(cell), isBracket(scalar) {
                counts[scalar, default: 0] += 1
            }
        }
        var end = body.upperBound
        while end > body.lowerBound, let last = asciiScalar(cells[end - 1]) {
            steps += 1
            let isUnbalancedCloser = openerOfCloser[last].map { opener in
                counts[last, default: 0] > counts[opener, default: 0]
            } ?? false
            guard trailingPunctuation.contains(last) || isUnbalancedCloser else {
                break
            }
            if isUnbalancedCloser {
                counts[last, default: 0] -= 1
            }
            end -= 1
        }
        return end
    }

    private static func isBracket(_ scalar: Unicode.Scalar) -> Bool {
        openerOfCloser[scalar] != nil || openerOfCloser.values.contains(scalar)
    }

    /// The URL of `cells`, or `nil` when it is longer than `TerminalLimits.maxHyperlinkURIBytes`.
    private static func url(of cells: ArraySlice<TerminalTextCell>) -> TerminalDetectedURL? {
        var scalars = String.UnicodeScalarView()
        for cell in cells {
            scalars.append(contentsOf: cell.scalars)
        }
        let uri = String(scalars)
        guard uri.utf8.count <= TerminalLimits.maxHyperlinkURIBytes else {
            return nil
        }
        return TerminalDetectedURL(uri: uri, cellRanges: TerminalTextCell.ranges(of: cells))
    }

    /// The cell's scalar when it is a single ASCII scalar.
    private static func asciiScalar(_ cell: TerminalTextCell) -> Unicode.Scalar? {
        guard cell.scalars.count == 1, let scalar = cell.scalars.first, scalar.isASCII else {
            return nil
        }
        return scalar
    }
}
