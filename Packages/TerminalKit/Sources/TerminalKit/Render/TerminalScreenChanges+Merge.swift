import Foundation
import TerminalCore

extension TerminalScreenChanges {
    /// True when nothing changed.
    var isEmpty: Bool {
        dirtyRows.isEmpty && scrolledUp == 0 && !needsFullRedraw && scrollbackLinesAdded == 0 && !scrollbackCleared
    }

    /// Folds `later` (taken after `self`) into `self`, so one set of changes describes both: rows dirty before a
    /// later scroll move up with it (rows pushed off the top are dropped), scrolls add up, and a later scrollback
    /// clear drops the lines added before it.
    mutating func merge(_ later: TerminalScreenChanges) {
        if later.scrolledUp > 0 {
            var shifted = IndexSet()
            for row in dirtyRows where row >= later.scrolledUp {
                shifted.insert(row - later.scrolledUp)
            }
            dirtyRows = shifted
        }
        dirtyRows.formUnion(later.dirtyRows)
        scrolledUp += later.scrolledUp
        needsFullRedraw = needsFullRedraw || later.needsFullRedraw
        if later.scrollbackCleared {
            scrollbackCleared = true
            scrollbackLinesAdded = later.scrollbackLinesAdded
        } else {
            scrollbackLinesAdded += later.scrollbackLinesAdded
        }
    }
}
