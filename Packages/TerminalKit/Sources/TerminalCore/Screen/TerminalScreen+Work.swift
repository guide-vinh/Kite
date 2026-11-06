import Foundation

/// The work bound of a bounded feed (brief T18 fix round 1, item 1; ADR 0031 D2/D10). Some sequences make a few
/// bytes do a whole screen of work (REP, ED, SU/SD, IL/DL, DECALN, a line feed at the bottom …). Every operation
/// counts the cells it writes, blanks or shifts here; `TerminalEmulator.feed(_:workBudget:)` stops parsing once the
/// count reaches its budget, and the caller feeds the rest later (after releasing its lock). Nothing is cut: the
/// rest of the input is parsed exactly as it would have been in the same call.
extension TerminalScreen {
    /// Counts `count` units of work (saturating; `workDone` is reset by every feed).
    mutating func noteWork(_ count: Int) {
        let (sum, overflow) = workDone.addingReportingOverflow(count)
        workDone = overflow ? Int.max : sum
    }

    /// True once the bounded feed in progress has done its budget of work.
    var isWorkBudgetSpent: Bool {
        workDone >= workBudget
    }

    /// The most work one sequence (any action but a print run, whose work is bounded by its bytes) does on a screen
    /// of `columns` × `rows`, in cells: a REP, which stops once it did `TerminalLimits.maxRepeatWorkScreens`
    /// screens, plus its last character (a wide character inserted, shifting the row, then a scroll). Every other
    /// sequence does at most two screens (RIS replaces both grids). A bounded feed's lock hold does at most its
    /// budget plus this.
    static func maxSequenceWork(columns: Int, rows: Int) -> Int {
        TerminalLimits.maxRepeatWorkScreens * columns * rows + 2 * columns + UnicodeWidth.wide
    }
}
