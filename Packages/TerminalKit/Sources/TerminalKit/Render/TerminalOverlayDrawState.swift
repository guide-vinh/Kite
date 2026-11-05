import TerminalCore

/// What the renderer draws over the cells besides the selection (brief T12 B1/B3): find highlights after the
/// backgrounds and before the glyphs, and the ⌘-hover link underline after the decorations. Ranges use absolute line
/// numbers, one half-open range per line (T12 A convention); drawn row `index` is line `firstLine + index`. Only the
/// ranges near the visible rows are passed.
struct TerminalOverlayDrawState: Sendable, Equatable {
    /// The absolute line of the view's first row.
    let firstLine: Int
    /// The cells of every find match but the current one.
    var findMatches: [Range<TerminalTextPosition>] = []
    /// The cells of the current find match.
    var currentMatch: [Range<TerminalTextPosition>] = []
    /// The find highlight colour (`NSColor.findHighlightColor` for the view's appearance).
    var findColor = TerminalRGB(red: 0, green: 0, blue: 0)
    /// The cells of the ⌘-hovered link.
    var link: [Range<TerminalTextPosition>] = []
}
