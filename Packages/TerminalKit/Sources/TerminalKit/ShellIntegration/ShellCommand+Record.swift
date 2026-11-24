import CoreKit
import TerminalCore

extension ShellCommand {
    /// The CoreKit form of a command `ShellCommandTracker` reported.
    init(_ record: ShellCommandRecord) {
        self.init(
            text: record.text, startedAt: record.startedAt, finishedAt: record.finishedAt,
            exitStatus: record.exitStatus
        )
    }
}
