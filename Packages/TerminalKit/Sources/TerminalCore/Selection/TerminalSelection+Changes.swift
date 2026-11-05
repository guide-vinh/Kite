import Foundation

/// When output invalidates a selection (brief T11 A6, ADR 0031 D7: "selection survives output until the selected rows
/// change").
public extension TerminalSelection {
    /// True when the view must clear the selection after `changes` (from `TerminalScreen.takeChanges()`):
    /// - a full redraw (resize, screen switch, reset, reverse video);
    /// - a dirty screen row whose absolute number (`screenFirstLine` + row) is a selected line;
    /// - a scrollback clear while a selected line was in the scrollback;
    /// - a selected line below `firstLineNumber` (the caps dropped it, or ED 3 / RIS cleared it).
    ///
    /// `screenFirstLine` and `firstLineNumber` are the values after the changes (`TerminalBufferReader`). Scrolling
    /// alone does not affect a selection: lines keep their numbers. A row edited and then scrolled into the
    /// scrollback between two `takeChanges()` calls is not reported dirty and is not noticed.
    func isAffected(by changes: TerminalScreenChanges, screenFirstLine: Int, firstLineNumber: Int) -> Bool {
        if changes.needsFullRedraw || lineRange.lowerBound < firstLineNumber {
            return true
        }
        if changes.scrollbackCleared, lineRange.lowerBound < screenFirstLine {
            return true
        }
        return changes.dirtyRows.contains { lineRange.contains(screenFirstLine + $0) }
    }

    /// `isAffected(by:screenFirstLine:firstLineNumber:)` with the numbers read from `reader` (taken after the
    /// changes).
    func isAffected(by changes: TerminalScreenChanges, in reader: TerminalBufferReader) -> Bool {
        isAffected(by: changes, screenFirstLine: reader.screenFirstLine, firstLineNumber: reader.firstLineNumber)
    }
}
