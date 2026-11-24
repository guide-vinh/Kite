import Foundation

/// One command the user ran at an integrated shell's prompt (FR-TERM-19): the exact text as typed, when it started
/// and ended, and how it ended.
public struct ShellCommand: Sendable, Equatable {
    /// The command line exactly as typed (several lines for a multi-line command), never starting with a space.
    public let text: String
    public let startedAt: Date
    /// `nil` when the shell ended while the command was still running.
    public let finishedAt: Date?
    /// The command's exit status (`$?`); `nil` when the shell ended while the command was still running.
    public let exitStatus: Int32?

    public init(text: String, startedAt: Date, finishedAt: Date?, exitStatus: Int32?) {
        self.text = text
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.exitStatus = exitStatus
    }
}
