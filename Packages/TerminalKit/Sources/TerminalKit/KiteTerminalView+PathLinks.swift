import AppKit
import SwiftTerm
import TerminalCore

/// ⌘-click on `path:line[:col]` in the SwiftTerm view (brief 49 P3, FR-TERM-26). SwiftTerm's own link click stays
/// for OSC 8 links and URLs (they win: an OSC 8 cell or a run overlapping a URL is not a path). On a ⌘-press over a
/// path the view takes the gesture (no selection, no mouse report); the release over the same cell reports it to
/// `onPathLocationClick`. The logical line is read from SwiftTerm's public buffer API (`bufferLine(atRow:)`,
/// `isWrapped`, `getCharacter(for:)`), over the same window as the Kite engine, and run through
/// `TerminalPathLocationDetector`. The ⌘-hover underline is Kite's own (`KiteTerminalPathHover`, step 50 X4b):
/// SwiftTerm's highlight range is not public (no patch).
extension KiteTerminalView {
    /// Takes a ⌘-press over a path location; false otherwise.
    func beginPathLinkClick(with event: NSEvent) -> Bool {
        pathLinkPress = nil
        guard event.modifierFlags.contains(.command), let cell = bufferCell(of: event) else {
            return false
        }
        if let image = imagePath(column: cell.column, row: cell.row) {
            pathLinkPress = KiteTerminalPathPress(column: cell.column, row: cell.row, image: image)
            return true
        }
        guard let location = pathLocation(column: cell.column, row: cell.row) else {
            return false
        }
        pathLinkPress = KiteTerminalPathPress(column: cell.column, row: cell.row, location: location)
        return true
    }

    /// Ends a taken press: reports the location when released over the pressed cell. False when no press was taken.
    func finishPathLinkClick(with event: NSEvent) -> Bool {
        guard let press = pathLinkPress else {
            return false
        }
        pathLinkPress = nil
        if let cell = bufferCell(of: event), cell.column == press.column, cell.row == press.row {
            if let image = press.image {
                onImagePathClick?(image, .view)
            } else if let location = press.location {
                onPathLocationClick?(location)
            }
        }
        return true
    }

    /// The path location covering the cell at `column` of absolute buffer `row`; `nil` on an OSC 8 cell.
    func pathLocation(column: Int, row: Int) -> TerminalPathLocation? {
        let terminal = getTerminal()
        guard terminal.link(at: .buffer(Position(col: column, row: row)), mode: .explicitOnly) == nil else {
            return nil
        }
        let cells = logicalLineCells(around: row, in: terminal)
        return TerminalPathLocationDetector.location(at: TerminalTextPosition(line: row, column: column), in: cells)
    }

    /// The image path covering the cell at `column` of absolute buffer `row` (G11); `nil` on an OSC 8 cell or a URL.
    func imagePath(column: Int, row: Int) -> TerminalImagePath? {
        let terminal = getTerminal()
        guard terminal.link(at: .buffer(Position(col: column, row: row)), mode: .explicitOnly) == nil else {
            return nil
        }
        let cells = logicalLineCells(around: row, in: terminal)
        return TerminalImagePathDetector.path(at: TerminalTextPosition(line: row, column: column), in: cells)
    }

    /// The cell under `event`: its column and absolute buffer row (SwiftTerm's own hit rule, without BiDi
    /// reordering); `nil` outside the grid or before the cells are measured.
    func bufferCell(of event: NSEvent) -> (column: Int, row: Int)? {
        bufferCell(at: convert(event.locationInWindow, from: nil))
    }

    /// The cell at `point` (view coordinates), as `bufferCell(of:)`.
    func bufferCell(at point: CGPoint) -> (column: Int, row: Int)? {
        let terminal = getTerminal()
        guard let (cellWidth, cellHeight) = cellSize else {
            return nil
        }
        let row = Int((frame.height - point.y) / cellHeight)
        guard point.x >= 0, row >= 0, row < terminal.rows else {
            return nil
        }
        let column = min(Int(point.x / cellWidth), terminal.cols - 1)
        return (column, row + terminal.getTopVisibleRow())
    }

    /// SwiftTerm's cell width and height; `nil` before the cells are measured.
    var cellSize: (width: CGFloat, height: CGFloat)? {
        let terminal = getTerminal()
        let size = getOptimalFrameSize().size
        guard terminal.cols > 0, terminal.rows > 0, size.width > 0, size.height > 0 else {
            return nil
        }
        return (size.width / CGFloat(terminal.cols), size.height / CGFloat(terminal.rows))
    }

    /// The characters of the logical line holding `row`, cut to `TerminalLimits.maxLinkDetectionRows` rows (half
    /// above at most), in reading order. A wide character is one cell over two columns; empty cells read as blanks.
    func logicalLineCells(around row: Int, in terminal: Terminal) -> [TerminalTextCell] {
        let maxRows = TerminalLimits.maxLinkDetectionRows
        guard terminal.bufferLine(atRow: row) != nil else {
            return []
        }
        var top = row
        while row - top < maxRows / 2, terminal.bufferLine(atRow: top)?.isWrapped == true,
              terminal.bufferLine(atRow: top - 1) != nil
        {
            top -= 1
        }
        var bottom = row
        while bottom - top + 1 < maxRows, terminal.bufferLine(atRow: bottom + 1)?.isWrapped == true {
            bottom += 1
        }
        return (top ... bottom).flatMap { cells(ofRow: $0, in: terminal) }
    }

    private func cells(ofRow row: Int, in terminal: Terminal) -> [TerminalTextCell] {
        guard let line = terminal.bufferLine(atRow: row) else {
            return []
        }
        var cells: [TerminalTextCell] = []
        for column in 0 ..< min(terminal.cols, line.count) {
            let width = line.getWidth(index: column)
            guard width > 0 else {
                continue // The tail of a wide character.
            }
            let scalars = Array(terminal.getCharacter(for: line[column]).unicodeScalars)
            let isEmpty = scalars.isEmpty || scalars == [Self.nullScalar]
            cells.append(TerminalTextCell(
                line: row, column: column, end: column + width, scalars: isEmpty ? [Self.blankScalar] : scalars
            ))
        }
        return cells
    }

    private static let nullScalar = Unicode.Scalar(UInt8(0))
    private static let blankScalar: Unicode.Scalar = " "
}
