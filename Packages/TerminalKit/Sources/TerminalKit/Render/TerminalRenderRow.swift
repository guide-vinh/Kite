import TerminalCore

/// One screen row as the renderer needs it: a copy of the core row plus the styles its cells use, looked up while
/// the engine held its lock, so drawing never touches the emulator.
struct TerminalRenderRow: Sendable, Equatable {
    /// The row's index on the screen (0 = top).
    let index: Int
    let row: TerminalRow
    /// The style of every style id used by a cell of `row`.
    let styles: [UInt32: TerminalStyle]

    /// The style of `cell`, a cell of `row` (the default style if the id is somehow missing).
    func style(of cell: TerminalCell) -> TerminalStyle {
        styles[cell.styleID] ?? .default
    }
}
