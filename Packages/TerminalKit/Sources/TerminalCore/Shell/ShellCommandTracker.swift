import Foundation

/// Turns a session's shell integration marks into commands (FR-TERM-19, brief 49 Peer 1). Pure state machine:
///
/// - `E` (the command line) makes it the pending command; a second `E` before `D` replaces it. A text that starts
///   with a space (zsh's `HIST_IGNORE_SPACE` convention; the script never sends one) is never kept: it clears the
///   pending command instead (defence in depth).
/// - `C` starts the pending command (its start time); without a pending command it does nothing.
/// - `D` finishes the pending command and returns it with its exit status, but only once its `C` came (brief 49 fix
///   round 2, N1): a `D` before that is ignored and the command stays pending. Without a pending command it does
///   nothing (a command that sent no `E`, such as one starting with a space, is never reported). The decoder only
///   passes `C` and `D` signed with the session's nonce, so a program's own marks never finish a running command.
/// - `A` changes nothing.
/// - When the shell ends with a command pending, that command is returned once, without end time or status.
public struct ShellCommandTracker: Sendable {
    private struct Pending: Sendable {
        let text: String
        let markedAt: Date
        var startedAt: Date?
    }

    private static let ignoredLeadingCharacter: Character = " "

    private var pending: Pending?

    public init() {}

    /// Feeds one mark received at `date`; returns the command it finished, if any.
    public mutating func handle(_ mark: ShellIntegrationMark, at date: Date) -> ShellCommandRecord? {
        switch mark {
        case let .commandLine(text):
            pending = text.isEmpty || text.first == Self.ignoredLeadingCharacter
                ? nil : Pending(text: text, markedAt: date)
            return nil
        case .commandStart:
            if pending?.startedAt == nil {
                pending?.startedAt = date
            }
            return nil
        case let .commandFinished(exit):
            guard let started = pending, started.startedAt != nil else {
                return nil
            }
            pending = nil
            return record(of: started, finishedAt: date, exitStatus: exit)
        case .promptStart:
            return nil
        }
    }

    /// The shell ended: the pending command, if any, without end time or status. Clears it.
    public mutating func shellEnded() -> ShellCommandRecord? {
        defer { pending = nil }
        return pending.map { record(of: $0, finishedAt: nil, exitStatus: nil) }
    }

    private func record(of pending: Pending, finishedAt: Date?, exitStatus: Int32?) -> ShellCommandRecord {
        ShellCommandRecord(
            text: pending.text,
            startedAt: pending.startedAt ?? pending.markedAt,
            finishedAt: finishedAt,
            exitStatus: exitStatus
        )
    }
}
