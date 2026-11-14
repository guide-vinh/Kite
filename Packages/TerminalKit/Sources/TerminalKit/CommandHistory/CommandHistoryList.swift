import CoreKit
import Foundation

/// The rules of one project's history list (FR-TERM-20), pure: which command text is kept, and how a run updates the
/// list (newest first, one entry per exact text, at most `maxEntries`).
enum CommandHistoryList {
    /// Whether `text` may be kept: not empty or blank, not starting with a space (the shell's "keep it out of history"
    /// habit), at most `maxBytes` UTF-8 bytes.
    static func accepts(_ text: String, maxBytes: Int) -> Bool {
        guard !text.hasPrefix(" "), !text.allSatisfy(\.isWhitespace) else {
            return false
        }
        return text.utf8.count <= maxBytes
    }

    /// `entries` after `command` ran: the entry with its exact text moves to the top with one more run and the new
    /// time and status, or a new entry goes on top; the oldest go past `maxEntries`.
    static func recording(
        _ command: ShellCommand,
        into entries: [CommandHistoryEntry],
        maxEntries: Int
    ) -> [CommandHistoryEntry] {
        var list = entries
        let runAt = command.finishedAt ?? command.startedAt
        var entry = CommandHistoryEntry(
            command: command.text, lastRunAt: runAt, lastExitStatus: command.exitStatus, runCount: 1
        )
        if let index = list.firstIndex(where: { $0.command == command.text }) {
            entry.runCount = list[index].runCount + 1
            list.remove(at: index)
        }
        list.insert(entry, at: 0)
        if list.count > maxEntries {
            list.removeLast(list.count - maxEntries)
        }
        return list
    }
}
