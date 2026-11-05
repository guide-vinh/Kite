import TerminalCore

/// The style and drawn colours of the last style id looked up along one row (brief T17 round B2): neighbouring cells
/// mostly share a style id, so a row pass resolves each run of them once instead of hashing a `TerminalStyle` per
/// cell. Valid for one `TerminalRenderRow` only (its ids map to its own styles).
struct TerminalStyleMemo {
    private(set) var styleID: UInt32?
    private(set) var style = TerminalStyle.default
    private(set) var colors: TerminalCellColors?

    /// Remembers `style` and `colors` for `styleID`.
    mutating func store(_ styleID: UInt32, style: TerminalStyle, colors: TerminalCellColors) {
        self.styleID = styleID
        self.style = style
        self.colors = colors
    }
}
