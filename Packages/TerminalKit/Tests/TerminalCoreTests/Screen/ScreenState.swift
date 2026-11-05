@testable import TerminalCore

/// Everything a screen holds that printing can change, for the fast-path differential tests (round B1 of brief T17).
/// Rows compare their cells raw and their cluster tables too, which is stricter than `TerminalRow ==`; the internal
/// print state and counters are included. The changes, replies and host changes are taken from a copy.
struct ScreenState: Equatable {
    struct Row: Equatable {
        let cells: [TerminalCell]
        let clusters: [[Unicode.Scalar]]
        let isSoftWrapped: Bool
        let hasWrapPadding: Bool

        init(_ row: TerminalRow) {
            cells = Array(row.cells)
            clusters = row.clusters
            isSoftWrapped = row.isSoftWrapped
            hasWrapPadding = row.hasWrapPadding
        }
    }

    let grid: [Row]
    let inactiveGrid: [Row]
    let scrollback: [TerminalScrollbackLine]
    let scrollbackBytes: Int
    let firstLineNumber: Int
    let cursor: TerminalCursorPosition
    let isWrapPending: Bool
    let lastPrintedScalar: Unicode.Scalar?
    let lastGraphicColumn: Int?
    let lastActionWasPrint: Bool
    let joinsNextScalar: Bool
    let currentIDs: [UInt32]
    let styles: [TerminalStyle]
    let hyperlinks: TerminalHyperlinkTable
    let counters: [Int]
    let modes: TerminalModes
    let charsets: TerminalCharsets
    let changes: TerminalScreenChanges
    let replies: [UInt8]
    let hostChanges: TerminalHostChanges

    init(of screen: TerminalScreen) {
        var copy = screen
        grid = screen.grid.map(Row.init)
        inactiveGrid = screen.inactiveGrid.map(Row.init)
        scrollback = (0 ..< screen.scrollbackCount).map { screen.scrollbackLine(at: $0) }
        scrollbackBytes = screen.scrollback.byteCount
        firstLineNumber = screen.firstLineNumber
        cursor = screen.cursor
        isWrapPending = screen.isWrapPending
        lastPrintedScalar = screen.lastPrintedScalar
        lastGraphicColumn = screen.lastGraphicColumn
        lastActionWasPrint = screen.lastActionWasPrint
        joinsNextScalar = screen.joinsNextScalar
        currentIDs = [screen.currentStyleID, UInt32(screen.currentLinkID)]
        styles = Array(screen.styles.styles)
        hyperlinks = screen.hyperlinks
        counters = [
            screen.droppedStyleCount, screen.styleCompactionCount, screen.cellWritesSinceStyleCompaction,
            screen.droppedHyperlinkCount, screen.bellCount, screen.ignoredSequenceCount, screen.unhandledSequenceCount,
        ]
        modes = screen.modes
        charsets = screen.charsets
        changes = copy.takeChanges()
        replies = copy.takeReplies()
        hostChanges = copy.takeHostChanges()
    }

    /// The names of the properties that differ from `other` (only built when a test fails).
    func diff(_ other: ScreenState) -> String {
        let mine = Mirror(reflecting: self).children
        let theirs = Mirror(reflecting: other).children
        let names = zip(mine, theirs).compactMap { left, right in
            String(describing: left.value) == String(describing: right.value) ? nil : left.label
        }
        return "differing: \(names)"
    }
}
