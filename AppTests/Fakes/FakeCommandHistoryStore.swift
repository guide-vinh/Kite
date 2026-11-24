import CoreKit
import Foundation

/// In-memory `CommandHistoryStore` (FR-TERM-20): keeps what it is told per project as the real store's list rules
/// would for these tests (newest first, one entry per text), records every call, and can fail on request.
actor FakeCommandHistoryStore: CommandHistoryStore {
    private(set) var histories: [URL: [CommandHistoryEntry]] = [:]
    /// Every recorded command with its project, in order.
    private(set) var recorded: [(text: String, project: URL)] = []
    private(set) var removed: [String] = []
    private(set) var clearCount = 0
    private(set) var flushCount = 0
    /// Thrown by `entries` when set.
    private var entriesError: CommandHistoryError?
    /// Thrown by `clear` and `remove` when set.
    private var changeError: CommandHistoryError?

    func setEntries(_ entries: [CommandHistoryEntry], for project: URL) {
        histories[project] = entries
    }

    func failEntries(with error: CommandHistoryError?) {
        entriesError = error
    }

    func failChanges(with error: CommandHistoryError?) {
        changeError = error
    }

    func entries(project: URL) async throws -> [CommandHistoryEntry] {
        if let entriesError {
            throw entriesError
        }
        return histories[project] ?? []
    }

    func record(_ command: ShellCommand, project: URL) async {
        recorded.append((command.text, project))
        var list = histories[project] ?? []
        let previous = list.first { $0.command == command.text }
        list.removeAll { $0.command == command.text }
        list.insert(CommandHistoryEntry(
            command: command.text,
            lastRunAt: command.finishedAt ?? command.startedAt,
            lastExitStatus: command.exitStatus,
            runCount: (previous?.runCount ?? 0) + 1
        ), at: 0)
        histories[project] = list
    }

    func remove(command: String, project: URL) async throws {
        if let changeError {
            throw changeError
        }
        removed.append(command)
        histories[project]?.removeAll { $0.command == command }
    }

    func clear(project: URL) async throws {
        if let changeError {
            throw changeError
        }
        clearCount += 1
        histories[project] = []
    }

    func flush() async {
        flushCount += 1
    }
}
