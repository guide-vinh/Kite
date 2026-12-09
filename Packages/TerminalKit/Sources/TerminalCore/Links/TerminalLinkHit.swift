import Foundation

/// The link under a cell (brief T12 A3, ADR 0031 D9). Pure; never opens anything.
///
/// - An OSC 8 link wins over a detected URL on the same cell.
/// - The OSC 8 range is the run of adjacent cells with an equal link (same URI and `id=`), continuing across soft
///   wraps, at most `TerminalLimits.maxLinkDetectionRows` rows each way from the hit. Cells elsewhere with the same
///   `id=` are not joined [design choice: only the run under the pointer is underlined].
/// - Otherwise the URL `TerminalURLDetector` finds over the cell, if any; then the `path:line[:col]`
///   `TerminalPathLocationDetector` finds (brief 49 P3), so OSC 8 and URLs win over a path on the same cells. An image
///   path `TerminalImagePathDetector` finds (G11) comes before the `path:line[:col]` forms.
/// - A wide tail hits its character; a column past the line's text (or wrap padding) has no detected URL.
public enum TerminalLinkHit {
    /// The link at `position` in `reader`; `nil` when there is none or the position is outside the buffer.
    public static func link(at position: TerminalTextPosition, in reader: TerminalBufferReader) -> TerminalLinkTarget? {
        guard let line = reader.line(position.line), position.column >= 0, position.column < line.columns else {
            return nil
        }
        if let link = line.hyperlink(at: position.column) {
            let ranges = osc8Ranges(of: link, at: position, in: reader)
            return TerminalLinkTarget(uri: link.uri, source: .osc8, cellRanges: ranges)
        }
        let urls = TerminalURLDetector.urls(around: position.line, in: reader)
        if let hit = urls.first(where: { covers($0.cellRanges, position) }) {
            return TerminalLinkTarget(uri: hit.uri, source: .detected, cellRanges: hit.cellRanges)
        }
        let window = reader.linkDetectionWindow(around: position.line, maxRows: TerminalLimits.maxLinkDetectionRows)
        let cells = window.flatMap { reader.textCells(ofLine: $0) }
        if let image = TerminalImagePathDetector.path(at: position, in: cells) {
            return TerminalLinkTarget(imagePath: image)
        }
        let locations = TerminalPathLocationDetector.locations(in: cells)
        return locations.first { covers($0.cellRanges, position) }.map(TerminalLinkTarget.init(pathLocation:))
    }

    /// The text at `position` read as a folder path (FOLDERLINK); `nil` when there is none, or on an OSC 8 link or a
    /// URL, which win. Not part of `link(at:in:)`: it is a link only once the folder was found.
    public static func folderPath(
        at position: TerminalTextPosition,
        in reader: TerminalBufferReader
    ) -> TerminalImagePath? {
        guard let line = reader.line(position.line), position.column >= 0, position.column < line.columns,
              line.hyperlink(at: position.column) == nil
        else {
            return nil
        }
        let window = reader.linkDetectionWindow(around: position.line, maxRows: TerminalLimits.maxLinkDetectionRows)
        return TerminalImagePathDetector.folderPath(at: position, in: window.flatMap { reader.textCells(ofLine: $0) })
    }

    /// True when `position` is on one of `ranges`.
    private static func covers(_ ranges: [Range<TerminalTextPosition>], _ position: TerminalTextPosition) -> Bool {
        ranges.contains { range in
            range.lowerBound.line == position.line &&
                (range.lowerBound.column ..< range.upperBound.column).contains(position.column)
        }
    }

    /// The ranges of the run of `link` through `position`, across soft wraps.
    private static func osc8Ranges(
        of link: TerminalHyperlink,
        at position: TerminalTextPosition,
        in reader: TerminalBufferReader
    ) -> [Range<TerminalTextPosition>] {
        guard let line = reader.line(position.line) else {
            return []
        }
        let hit = run(of: link, in: line, around: position.column)
        var above: [Range<TerminalTextPosition>] = []
        var number = position.line
        var columns = hit
        while above.count < TerminalLimits.maxLinkDetectionRows, columns.lowerBound == 0,
              let previous = reader.line(number - 1), previous.isSoftWrapped, previous.textEnd > 0,
              previous.hyperlink(at: previous.textEnd - 1) == link
        {
            number -= 1
            columns = run(of: link, in: previous, around: previous.textEnd - 1)
            above.append(range(line: number, columns: columns))
        }
        var below: [Range<TerminalTextPosition>] = []
        number = position.line
        var current = line
        columns = hit
        while below.count < TerminalLimits.maxLinkDetectionRows, columns.upperBound >= current.textEnd,
              current.isSoftWrapped, let next = reader.line(number + 1), next.hyperlink(at: 0) == link
        {
            number += 1
            current = next
            columns = run(of: link, in: next, around: 0)
            below.append(range(line: number, columns: columns))
        }
        return above.reversed() + [range(line: position.line, columns: hit)] + below
    }

    /// The columns of the run of `link` through `column` on `line`, within its text.
    private static func run(of link: TerminalHyperlink, in line: TerminalBufferLine, around column: Int) -> Range<Int> {
        var lower = line.headColumn(of: column)
        while lower > 0, line.hyperlink(at: lower - 1) == link {
            lower -= 1
        }
        var upper = line.endColumn(of: column)
        while upper < line.textEnd, line.hyperlink(at: upper) == link {
            upper += 1
        }
        return lower ..< upper
    }

    private static func range(line: Int, columns: Range<Int>) -> Range<TerminalTextPosition> {
        TerminalTextPosition(line: line, column: columns.lowerBound) ..< TerminalTextPosition(
            line: line,
            column: columns.upperBound
        )
    }
}
