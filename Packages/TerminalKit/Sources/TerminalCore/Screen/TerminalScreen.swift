import Foundation

/// The screen model (ADR 0031 D4, spec §3 TE-SCR): a grid of cells driven by `TerminalAction`s from `VTParser`.
///
/// Pure value type: no I/O, no logging. Every cursor movement and count is clamped to the grid (TE-SCR-13). Rows
/// changed since the last `takeChanges()` are tracked for the renderer (TE-SCR-12).
public struct TerminalScreen: Sendable {
    public internal(set) var columns: Int
    public internal(set) var rows: Int
    /// The rows of the screen being shown (normal or alternate).
    var grid: ContiguousArray<TerminalRow>
    /// The rows of the screen not shown; swapped with `grid` on a screen switch (TE-SCR-08).
    var inactiveGrid: ContiguousArray<TerminalRow>
    /// DECSC slot of the screen being shown; `nil` when nothing was saved.
    var savedCursor: TerminalSavedCursor?
    /// DECSC slot of the screen not shown.
    var inactiveSavedCursor: TerminalSavedCursor?
    /// Style id of the characters printed next (SGR).
    var currentStyleID = TerminalCell.defaultStyleID
    /// The styles behind every `styleID` of both grids and the cursors (shared by both screens).
    var styles: TerminalStyleTable
    /// Lines that scrolled off the top of the normal screen (TE-SCR-09).
    var scrollback: TerminalScrollback
    /// The absolute number of the oldest scrollback line (brief T11 A1); see `TerminalScreen+Scrollback`.
    public internal(set) var firstLineNumber = 0
    /// The shell marks of the scrollback lines, kept as lines enter and leave it (brief 49 fix round 2, S1).
    var scrollbackMarks = TerminalScrollbackMarkIndex()
    /// The agent turn being placed (G7, `TerminalScreen+AgentTurns`); `nil` while none is armed.
    var agentTurnWindow: TerminalAgentTurnWindow?
    /// The OSC 8 links behind every `linkID` of both grids (shared by both screens).
    var hyperlinks: TerminalHyperlinkTable
    /// Link id of the characters printed next (OSC 8); `TerminalCell.noLinkID` outside a link.
    var currentLinkID = TerminalCell.noLinkID
    /// New links that did not fit in the full link table, even after compaction, and were printed without a link.
    public internal(set) var droppedHyperlinkCount = 0

    /// The cursor, 0-based, always inside the grid.
    public internal(set) var cursor = TerminalCursorPosition(row: 0, column: 0)
    /// Set after printing at the last column with DECAWM on: the next printable wraps first.
    public internal(set) var isWrapPending = false
    /// BEL controls received.
    public internal(set) var bellCount = 0
    /// `esc`, `csi`, `osc` and `dcs` actions this model does not recognise at all.
    public internal(set) var unhandledSequenceCount = 0
    /// Sequences recognised and deliberately left without effect (TE-SEQ-38, brief T7 "ignored-known").
    public internal(set) var ignoredSequenceCount = 0
    /// The cursor's shape and blink (DECSCUSR, mode 12); the configured default at power-on and after RIS.
    public internal(set) var cursorStyle: ScreenCursorStyle
    /// The host's configuration and the replies waiting for the PTY.
    var host: TerminalHostState
    /// New styles that did not fit in the full style table, even after compaction, and were drawn with the
    /// default style instead.
    public internal(set) var droppedStyleCount = 0
    /// Style table compactions run so far (tests and diagnostics).
    var styleCompactionCount = 0
    /// Cells written or blanked since the last style compaction; counting stops past the largest budget
    /// (`TerminalScreen.maxStyleCompactionWrites`).
    var cellWritesSinceStyleCompaction = 0
    public internal(set) var modes = TerminalModes()
    public internal(set) var charsets = TerminalCharsets()
    /// True while the alternate screen is shown.
    public internal(set) var isAlternateScreenActive = false
    /// Top margin of the scroll region (DECSTBM), 0-based inclusive.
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

    /// Work done since the bounded feed began, in cells written, blanked or shifted (`TerminalScreen+Work`).
    var workDone = 0
    /// The work after which a bounded feed stops parsing; unbounded (`Int.max`) outside one.
    var workBudget = Int.max

    /// Per row: changed since the last `takeChanges()`.
    var dirtyFlags: ContiguousArray<Bool>
    var scrolledUpLines = 0
    var needsFullRedraw = true
    var scrollbackLinesAdded = 0
    var scrollbackCleared = false

    /// A blank screen of `columns` × `rows`, each clamped to `1 … TerminalLimits.maxColumns` / `maxRows`, keeping up
    /// to `scrollbackLines` lines of scrollback (clamped to `TerminalDefaults.minScrollbackLines …
    /// maxScrollbackLines`) and at most `TerminalLimits.maxScrollbackBytes` bytes of it.
    public init(
        columns: Int,
        rows: Int,
        scrollbackLines: Int = TerminalDefaults.scrollbackLines,
        configuration: TerminalEmulatorConfiguration = TerminalEmulatorConfiguration()
    ) {
        let lineCap = min(
            max(scrollbackLines, TerminalDefaults.minScrollbackLines),
            TerminalDefaults.maxScrollbackLines
        )
        self.init(columns: columns, rows: rows, scrollbackLineCap: lineCap, configuration: configuration)
    }

    /// A blank screen with the scrollback, style table, reply buffer and link table caps given as is (tests use
    /// small caps).
    init(
        columns: Int,
        rows: Int,
        scrollbackLineCap: Int,
        maxScrollbackBytes: Int = TerminalLimits.maxScrollbackBytes,
        maxStyles: Int = TerminalLimits.maxStyles,
        configuration: TerminalEmulatorConfiguration = TerminalEmulatorConfiguration(),
        maxPendingReplyBytes: Int = TerminalLimits.maxPendingReplyBytes,
        maxHyperlinks: Int = TerminalLimits.maxHyperlinks
    ) {
        host = TerminalHostState(configuration: configuration, replyCapacity: maxPendingReplyBytes)
        cursorStyle = configuration.defaultCursorStyle
        styles = TerminalStyleTable(maxCount: maxStyles)
        hyperlinks = TerminalHyperlinkTable(maxCount: maxHyperlinks)
        scrollback = TerminalScrollback(lineCap: scrollbackLineCap, byteCap: maxScrollbackBytes)
        let columns = min(max(columns, 1), TerminalLimits.maxColumns)
        let rows = min(max(rows, 1), TerminalLimits.maxRows)
        self.columns = columns
        self.rows = rows
        grid = ContiguousArray(repeating: TerminalRow(columns: columns), count: rows)
        inactiveGrid = grid
        scrollBottom = rows - 1
        tabStops = Self.defaultTabStops(columns: 0 ..< columns)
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
        case let .esc(sequence):
            dispatchESC(sequence)
        case let .dcs(string):
            record(dispatchDCS(string))
        case let .osc(string):
            record(dispatchOSC(string))
        }
        endPrintSequence()
    }

    /// Counts `outcome`: ignored and unhandled sequences each have their counter.
    mutating func record(_ outcome: SequenceOutcome) {
        switch outcome {
        case .handled: break
        case .ignored: ignoredSequenceCount += 1
        case .unhandled: unhandledSequenceCount += 1
        }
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
            needsFullRedraw: needsFullRedraw,
            scrollbackLinesAdded: scrollbackLinesAdded,
            scrollbackCleared: scrollbackCleared
        )
        dirtyFlags = ContiguousArray(repeating: false, count: rows)
        scrolledUpLines = 0
        needsFullRedraw = false
        scrollbackLinesAdded = 0
        scrollbackCleared = false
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
