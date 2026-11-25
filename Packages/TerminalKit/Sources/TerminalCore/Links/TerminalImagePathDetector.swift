import Foundation

/// Finds paths to image files in the text of a logical line (G11, FR-TERM-100), as agents print the renders and
/// screenshots they made: `Saved /tmp/out/shot.png`, `` `~/Desktop/a b.png` ``, `Wrote renders/x.png.` Pure: nothing
/// is resolved or opened here.
///
/// Rules [design choice where the brief leaves room]:
/// - A path ends in `.` and an image extension (`imageExtensions`, any case) after at least one other character of
///   its last component, followed by the end of the line, whitespace, a quote, or trailing punctuation (`.`, `,`,
///   `;`, `:`, `!`, `?`, `)`, `]`, `}`) and then one of those (`a.png.bak` and `a.png:12` are not image paths).
/// - The run as printed: back from the extension to whitespace, a control character or `<`, `>`, `"`, `'`, `` ` ``;
///   leading openers it does not close and a tool verb (`Read(`) are dropped. It is always the last candidate.
/// - In quotes: when the extension is followed by `'`, `"` or `` ` ``, the text back to the same quote on the line,
///   spaces included, is tried first.
/// - Spaces without quotes: when the run does not start with `/` or `~`, the text joined back over at most
///   `TerminalImagePathLimits.maxJoinedWords` space-separated words to the nearest word that starts with `/` or `~/`
///   is tried first (`/Users/me/My Renders/shot.png`).
/// - A candidate is at most `TerminalLimits.maxPathLocationBytes` UTF-8 bytes, holds no control character and no
///   `://`; a run that overlaps a URL `TerminalURLDetector` finds is not an image path.
/// - Each walk back is bounded (`maxPathLocationBytes` cells, `maxJoinedWords` words), so the work stays linear.
public enum TerminalImagePathDetector {
    /// The extensions the App's image viewer decodes (`ImagePreviewFormat`, ImageIO), lower-cased. SVG is text.
    public static let imageExtensions: Set<String> = [
        "png", "jpg", "jpeg", "gif", "heic", "tif", "tiff", "bmp", "webp", "ico",
    ]
    static let stoppers: Set<Unicode.Scalar> = ["<", ">", "\"", "'", "`"]
    static let quotes: Set<Unicode.Scalar> = ["\"", "'", "`"]
    static let trailingPunctuation: Set<Unicode.Scalar> = [".", ",", ";", ":", "!", "?", ")", "]", "}"]
    static let longestExtension = imageExtensions.map(\.count).max() ?? 0
    static let space: Unicode.Scalar = " "
    static let tilde: Unicode.Scalar = "~"
    static let urlMark = "://"

    /// The image paths in the logical line holding line `number` of `reader`, over the same bounded window as the
    /// other link detectors, in reading order.
    public static func paths(around number: Int, in reader: TerminalBufferReader) -> [TerminalImagePath] {
        let window = reader.linkDetectionWindow(around: number, maxRows: TerminalLimits.maxLinkDetectionRows)
        return paths(in: window.flatMap { reader.textCells(ofLine: $0) })
    }

    /// The image path covering `position` in `cells` (one logical line in reading order), keeping only the candidates
    /// that cover it; `nil` when there is none.
    public static func path(at position: TerminalTextPosition, in cells: [TerminalTextCell]) -> TerminalImagePath? {
        paths(in: cells).lazy.compactMap { $0.covering(position) }.first
    }

    /// The image paths in `cells` (the characters of one logical line), in reading order.
    public static func paths(in cells: [TerminalTextCell]) -> [TerminalImagePath] {
        var steps = 0
        let urls = TerminalURLDetector.matches(in: cells, steps: &steps).map(\.indices)
        var found: [TerminalImagePath] = []
        var index = 0
        while index < cells.count {
            guard let end = extensionEnd(at: index, in: cells) else {
                index += 1
                continue
            }
            if let path = imagePath(dot: index, end: end, in: cells, urls: urls) {
                found.append(path)
            }
            index = end
        }
        return found
    }

    /// The image path whose extension's `.` is at `dot` and ends before `end`; `nil` when no candidate is valid.
    private static func imagePath(
        dot: Int,
        end: Int,
        in cells: [TerminalTextCell],
        urls: [Range<Int>]
    ) -> TerminalImagePath? {
        let runStart = plainStart(dot: dot, in: cells)
        guard !urls.contains(where: { $0.overlaps(runStart ..< end) }) else {
            return nil
        }
        var starts: [(Int, TerminalImagePath.Kind)] = []
        if let quoted = quotedStart(dot: dot, end: end, in: cells) {
            starts.append((quoted, .quoted))
        } else if let joined = joinedStart(before: runStart, in: cells) {
            starts.append((joined, .joined))
        }
        starts.append((runStart, .plain))
        var candidates: [TerminalImagePath.Candidate] = []
        for (start, kind) in starts {
            guard let path = validPath(cells[start ..< end]), !candidates.contains(where: { $0.path == path }) else {
                continue
            }
            let ranges = TerminalTextCell.ranges(of: cells[start ..< end])
            candidates.append(.init(path: path, cellRanges: ranges, kind: kind))
        }
        return candidates.isEmpty ? nil : TerminalImagePath(candidates: candidates)
    }

    /// When `dot` starts an image extension that ends a path: the index after the extension.
    static func extensionEnd(at dot: Int, in cells: [TerminalTextCell]) -> Int? {
        guard asciiScalar(cells[dot]) == TerminalPathLocationDetector.dot, dot > 0, !isStopper(cells[dot - 1]),
              asciiScalar(cells[dot - 1]) != TerminalPathLocationDetector.separator
        else {
            return nil
        }
        var letters = ""
        var index = dot + 1
        while index < cells.count, letters.count < longestExtension, let scalar = asciiScalar(cells[index]),
              scalar.properties.isAlphabetic
        {
            letters.unicodeScalars.append(scalar)
            index += 1
        }
        guard imageExtensions.contains(letters.lowercased()), endsPath(at: index, in: cells) else {
            return nil
        }
        return index
    }

    /// True when the path may end before `index`: the end, whitespace or a quote next, maybe after punctuation.
    private static func endsPath(at index: Int, in cells: [TerminalTextCell]) -> Bool {
        var next = index
        while next < cells.count, let scalar = asciiScalar(cells[next]), trailingPunctuation.contains(scalar) {
            next += 1
        }
        guard next < cells.count else {
            return true
        }
        return isStopper(cells[next])
    }

    /// The start of the run holding `dot`: back to a stopper (bounded), past openers it does not close and a verb.
    private static func plainStart(dot: Int, in cells: [TerminalTextCell]) -> Int {
        let lowest = max(0, dot - TerminalLimits.maxPathLocationBytes)
        var start = dot
        while start > lowest, !isStopper(cells[start - 1]) {
            start -= 1
        }
        var steps = 0
        start = TerminalPathLocationDetector.pathStart(of: start ..< dot, in: cells, steps: &steps)
        if let open = TerminalPathLocationDetector.verbEnd(in: start ..< dot, of: cells, steps: &steps) {
            start = open + 1
        }
        return start
    }

    /// After a closing quote at `end`: the index after the same quote earlier on the line (bounded); `nil` otherwise.
    private static func quotedStart(dot: Int, end: Int, in cells: [TerminalTextCell]) -> Int? {
        guard end < cells.count, let quote = asciiScalar(cells[end]), quotes.contains(quote) else {
            return nil
        }
        let lowest = max(0, dot - TerminalLimits.maxPathLocationBytes)
        var index = dot - 1
        while index >= lowest {
            if asciiScalar(cells[index]) == quote {
                return index + 1
            }
            index -= 1
        }
        return nil
    }
}
