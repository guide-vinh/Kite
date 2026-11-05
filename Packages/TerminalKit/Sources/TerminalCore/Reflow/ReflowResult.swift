import Foundation

/// What `TerminalReflow.run` computes for the normal screen (brief T13 item 5).
struct ReflowResult: Sendable {
    /// The new normal grid, exactly `rows` rows.
    var gridRows: [ReflowRow]
    /// The new scrollback, oldest first, already within its line and byte caps.
    var scrollbackLines: [TerminalScrollbackLine]
    /// Where the anchor cursor (the cursor, or the normal screen's saved cursor while the alternate screen is shown)
    /// lands, in grid coordinates; always inside the grid, `column` equal to the width for a pending wrap.
    var anchor: ReflowPosition
    /// Where the saved cursor lands, in grid coordinates; its row may be outside the grid when its line left it.
    var saved: ReflowPosition?
}
