import Foundation

/// One remembered command of a project's terminals (FR-TERM-20): the exact text, when it last ran, how it last ended
/// and how often it ran. The same text run again is the same entry (moved to the top, `runCount` + 1).
public struct CommandHistoryEntry: Sendable, Equatable, Codable {
    /// The command line exactly as typed (several lines for a multi-line command).
    public let command: String
    /// When the command last finished (or started, when the shell ended while it ran).
    public var lastRunAt: Date
    /// The exit status of its last run; `nil` when the shell ended while it ran.
    public var lastExitStatus: Int32?
    /// How many times it ran (at least 1).
    public var runCount: Int

    public init(command: String, lastRunAt: Date, lastExitStatus: Int32?, runCount: Int) {
        self.command = command
        self.lastRunAt = lastRunAt
        self.lastExitStatus = lastExitStatus
        self.runCount = runCount
    }
}
