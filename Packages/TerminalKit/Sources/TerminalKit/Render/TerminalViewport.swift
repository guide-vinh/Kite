/// Which lines the view shows (brief T11 B, TE-IN-08): the live screen, or a window scrolled `scrollOffset` lines
/// up into the scrollback. Pure value type, updated from `TerminalLineNumbers` after every frame.
///
/// - At the bottom (`scrollOffset == 0`) the view follows output.
/// - Scrolled up, it keeps the same absolute top line while output arrives: the offset grows by the lines the screen
///   moved down the buffer. It is clamped to `0 … scrollbackCount`, so when the scrollback cap drops the shown lines
///   the view stops at the oldest line left.
/// - On the alternate screen the offset is always 0 (its scrollback is not shown).
struct TerminalViewport: Sendable, Equatable {
    /// Lines above the live bottom; 0 = live.
    private(set) var scrollOffset = 0
    /// The line numbers as last seen.
    private(set) var lines = TerminalLineNumbers()

    /// True when the live screen is shown.
    var isAtBottom: Bool {
        scrollOffset == 0
    }

    /// The absolute number of the line drawn in the view's first row.
    var topLine: Int {
        lines.screenFirstLine - scrollOffset
    }

    /// Takes the buffer's new line numbers: at the bottom the view follows; scrolled up it keeps its top line.
    mutating func update(_ newLines: TerminalLineNumbers) {
        if scrollOffset > 0 {
            scrollOffset += newLines.screenFirstLine - lines.screenFirstLine
        }
        lines = newLines
        clamp()
    }

    /// Scrolls `count` lines: positive toward older lines (up), negative toward the live bottom. Returns true when
    /// the offset changed.
    @discardableResult
    mutating func scroll(by count: Int) -> Bool {
        let old = scrollOffset
        scrollOffset += count
        clamp()
        return scrollOffset != old
    }

    /// Back to the live screen. Returns true when the offset changed.
    @discardableResult
    mutating func scrollToBottom() -> Bool {
        let old = scrollOffset
        scrollOffset = 0
        return old != 0
    }

    /// The view row that shows screen row `row` (shifted down by the offset), or nil when it is below the view.
    func viewRow(ofScreenRow row: Int) -> Int? {
        let shifted = row + scrollOffset
        return shifted < lines.rows ? shifted : nil
    }

    private mutating func clamp() {
        let maximum = lines.isAlternateScreen ? 0 : lines.scrollbackCount
        scrollOffset = min(max(scrollOffset, 0), maximum)
    }
}
