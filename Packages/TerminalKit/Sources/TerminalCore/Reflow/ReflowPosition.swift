import Foundation

/// Where a cursor lands after its logical line is wrapped again (brief T13 item 7): the row of the wrapped line and
/// the column. `column` equals the new width when the cursor stands just past a full last column; that becomes a
/// pending wrap on the last column (the rule `TerminalScreen.clamped` applies to every resize).
struct ReflowPosition: Sendable, Equatable {
    var row: Int
    var column: Int
}
