import Foundation

/// A cell of the reflowed normal grid whose style or link gets its id only after the grid is installed (brief T13
/// item 9): interning may compact the style or link table, which renumbers or frees ids of the installed grids only.
struct ReflowCellFix: Sendable {
    var row: Int
    var column: Int
    var isWide: Bool
    /// The style to intern, when the table did not hold it and was full; `nil` when the cell's style id is final.
    var style: TerminalStyle?
    /// A scrollback link run key (< 0) whose link is stored now, or `ReflowLinkKeys.none` when the link id is final.
    var linkKey: Int
}
