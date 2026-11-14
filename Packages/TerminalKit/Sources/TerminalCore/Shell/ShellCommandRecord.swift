import Foundation

/// A command `ShellCommandTracker` saw run (TerminalCore cannot use CoreKit; TerminalKit maps it to `ShellCommand`).
public struct ShellCommandRecord: Sendable, Equatable {
    /// The command line exactly as typed, never starting with a space.
    public let text: String
    public let startedAt: Date
    /// `nil` when the shell ended while the command was still running.
    public let finishedAt: Date?
    /// `nil` when the shell ended while the command was still running, or its `D` mark carried no status.
    public let exitStatus: Int32?

    public init(text: String, startedAt: Date, finishedAt: Date?, exitStatus: Int32?) {
        self.text = text
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.exitStatus = exitStatus
    }
}
