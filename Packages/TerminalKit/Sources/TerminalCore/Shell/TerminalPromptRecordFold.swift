import Foundation

/// Folds the shell marks of rows, oldest first, into prompt records (`TerminalScreen.shellPromptRecords`).
///
/// - `A` starts a record; marks before the first `A` belong to no record.
/// - `C` is the record's command start (the first one counts).
/// - `D` finishes the record's command only after its `C` (brief 49 fix round 2, N1): a `D` at an idle prompt is
///   ignored, and the first `D` after the `C` counts.
/// - A row may carry `D` and `A` together (the command finished, then the next prompt started): `D` belongs to the
///   record before.
struct TerminalPromptRecordFold {
    private var records: [TerminalPromptRecord] = []
    private var current: TerminalPromptRecord?

    /// Adds the marks of the row at `line`. A prompt at or after `promptsBefore` only closes the last record: the
    /// result is false and the caller stops.
    mutating func add(_ marks: TerminalShellRowMarks, at line: Int, promptsBefore end: Int = Int.max) -> Bool {
        addCommandMarks(marks, at: line)
        guard marks.isPromptStart else {
            return true
        }
        guard line < end else {
            return false
        }
        if let finished = current {
            records.append(finished)
        }
        current = TerminalPromptRecord(promptLine: line)
        return true
    }

    /// The records, the last one (still open) included.
    func finished() -> [TerminalPromptRecord] {
        current.map { records + [$0] } ?? records
    }

    private mutating func addCommandMarks(_ marks: TerminalShellRowMarks, at line: Int) {
        guard var record = current else {
            return
        }
        if marks.isCommandStart, record.commandStartLine == nil {
            record.commandStartLine = line
        }
        if marks.isCommandFinished, record.commandStartLine != nil, record.commandFinishedLine == nil {
            record.commandFinishedLine = line
            record.exitStatus = marks.exitStatus
        }
        current = record
    }
}
