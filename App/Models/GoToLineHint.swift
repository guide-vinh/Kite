/// The line under Go to Line's field (pure): the file's range, the hint after Return on text that is not a line
/// number, or, while the typed line is past the end, that Return goes to the last line (UX2-55: before, "Lines 1 to
/// 34" under "42" said nothing about what Return would do).
enum GoToLineHint: Equatable {
    /// "Lines 1 to N".
    case range
    /// Return was pressed on text that is not a line number.
    case invalid
    /// The typed line is past the file's last line; Return goes to the last line (the editor clamps).
    case pastEnd(line: Int)

    init(query: String, isInvalid: Bool, lineCount: Int) {
        if isInvalid {
            self = .invalid
        } else if let target = LineColumnQuery(query), target.line > lineCount {
            self = .pastEnd(line: target.line)
        } else {
            self = .range
        }
    }

    /// Whether the line warns (drawn in the warning text colour) rather than informs.
    var isWarning: Bool {
        self != .range
    }
}
