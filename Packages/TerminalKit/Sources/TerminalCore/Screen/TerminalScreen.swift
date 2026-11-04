import Foundation

/// The screen model (ADR 0031 D4, spec §3 TE-SCR): a grid of cells driven by `TerminalAction`s from `VTParser`.
///
/// Pure value type: no I/O, no logging. Every cursor movement and count is clamped to the grid (TE-SCR-13). Rows
/// changed since the last `takeChanges()` are tracked for the renderer (TE-SCR-12).
public struct TerminalScreen: Sendable {
    public private(set) var columns: Int
    public private(set) var rows: Int
    var grid: ContiguousArray<TerminalRow>

    /// The cursor, 0-based, always inside the grid.
    public internal(set) var cursor = TerminalCursorPosition(row: 0, column: 0)
    /// Set after printing at the last column with DECAWM on: the next printable wraps first.
    public internal(set) var isWrapPending = false
    /// BEL controls received.
    public internal(set) var bellCount = 0
    /// `esc`, `csi`, `osc` and `dcs` actions this model does not implement.
    public internal(set) var unhandledSequenceCount = 0
    public internal(set) var modes = TerminalModes()
    public internal(set) var charsets = TerminalCharsets()
    /// True while the alternate screen is shown (round B; always false in round A).
    public internal(set) var isAlternateScreenActive = false
    /// Top margin of the scroll region, 0-based inclusive (the full screen in round A).
    public internal(set) var scrollTop = 0
    /// Bottom margin of the scroll region, 0-based inclusive.
    public internal(set) var scrollBottom: Int
    /// `true` at the columns that are tab stops.
    var tabStops: ContiguousArray<Bool>

    /// The graphic character last printed (its base scalar), for REP.
    var lastPrintedScalar: Unicode.Scalar?
    /// The column where the last graphic character (its head) went while print runs follow each other.
    var lastGraphicColumn: Int?
    /// True when the previous action was a print run (REP and mark joining depend on it).
    var lastActionWasPrint = false
    /// True right after a ZWJ was printed: the next scalar joins the same cell.
    var joinsNextScalar = false

    /// Per row: changed since the last `takeChanges()`.
    var dirtyFlags: ContiguousArray<Bool>
    var scrolledUpLines = 0
    var needsFullRedraw = true

    /// A blank screen of `columns` × `rows`, each clamped to `1 … TerminalLimits.maxColumns` / `maxRows`.
    public init(columns: Int, rows: Int) {
        let columns = min(max(columns, 1), TerminalLimits.maxColumns)
        let rows = min(max(rows, 1), TerminalLimits.maxRows)
        self.columns = columns
        self.rows = rows
        grid = ContiguousArray(repeating: TerminalRow(columns: columns), count: rows)
        scrollBottom = rows - 1
        tabStops = ContiguousArray((0 ..< columns).map { $0 > 0 && $0 % TerminalDefaults.tabStopInterval == 0 })
        dirtyFlags = ContiguousArray(repeating: false, count: rows)
    }

    /// The row at `index` (0-based, must be inside the grid).
    public func row(at index: Int) -> TerminalRow {
        grid[index]
    }

    /// The scalars of one cell: its cluster or its single scalar (a wide tail gives a space).
    public func characters(atRow row: Int, column: Int) -> [Unicode.Scalar] {
        grid[row].characters(at: column)
    }

    /// Applies one parser action.
    public mutating func apply(_ action: TerminalAction) {
        switch action {
        case let .printRun(scalars):
            printRun(scalars)
            return
        case let .execute(byte):
            execute(byte)
        case let .csi(sequence):
            dispatchCSI(sequence)
        case .esc, .osc, .dcs:
            unhandledSequenceCount += 1
        }
        endPrintSequence()
    }

    /// Returns what changed since the last call and clears it.
    public mutating func takeChanges() -> TerminalScreenChanges {
        var dirtyRows = IndexSet()
        for (index, isDirty) in dirtyFlags.enumerated() where isDirty {
            dirtyRows.insert(index)
        }
        let changes = TerminalScreenChanges(
            dirtyRows: dirtyRows,
            scrolledUp: scrolledUpLines,
            needsFullRedraw: needsFullRedraw
        )
        dirtyFlags = ContiguousArray(repeating: false, count: rows)
        scrolledUpLines = 0
        needsFullRedraw = false
        return changes
    }

    // MARK: Shared helpers

    /// Forgets the print state that only lasts while print runs follow each other.
    mutating func endPrintSequence() {
        lastActionWasPrint = false
        lastGraphicColumn = nil
        joinsNextScalar = false
    }

    mutating func markDirty(_ row: Int) {
        dirtyFlags[row] = true
    }

    mutating func markDirty(_ rows: ClosedRange<Int>) {
        for row in rows {
            dirtyFlags[row] = true
        }
    }

    /// True when the scroll region is the whole screen.
    var isFullScreenRegion: Bool {
        scrollTop == 0 && scrollBottom == rows - 1
    }
}
